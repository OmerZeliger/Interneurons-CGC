function offsets_opto(s,params)
KbName('UnifyKeyNames');
delete(instrfindall);

% load the arduino sketch
if params.inverted
    hexPath = [params.hex filesep 'go-nogo_licks_inv.ino.hex'];
else
    hexPath = [params.hex filesep 'go-nogo_licks.ino.hex'];
end
loadArduinoSketch(params.com,hexPath);

% open the serial port
p = setupSerialPort(params.com,9600);

%params.noiseD = params.baseNoiseD + [.05 .1 .25 .5 1];
rng(params.seed); % (to make the same stimulus each time)

% pick threshold based on mouse
thresh = getLatestVolumeThreshold(params.IDstr,params.contrastCondition,.5);

% use 25 as loud sounds
% if params.sd(2) - params.sd(1) > 0
    params.targetDBShift = 25;
% else
%     params.targetDBShift = 20;
% end
params.targetDBShift = [thresh params.targetDBShift];
disp(['Threshold = ' num2str(thresh)]);

% make stimuli
params.stim = fullfile('D:\stimuli\gainBehavior',...
    sprintf('%s_offsets%sChord-%s-thresh%s-dual.mat',...
    params.stimVersion,...
    params.contrastCondition,...
    params.boothID,...
    num2str(thresh)));
[stim, events, params.target, params.targetF] = constructStimChords(params);

% decide amount that opto should reduce hit rate

desiredPerformanceThreshold = .5;
noStimProb = 0.5;

params.optoThresh = desiredPerformanceThreshold;
% probability of any given trial not being an opto trial
params.optoP = 1-noStimProb;

% get the calibration file name to calculate opto level from booth number and volts
params.ledCalibration = getLatestLEDCalibration(params.boothID);

% load the right led calibration curve
load(fullfile(pwd,'led_calibration',params.ledCalibration));

% construct the laser stimulus
laserStim = constructRampedLaserStimulus(max(params.noiseD) + params.postTargetTime,...
    params.fs,40,0.1,0.1);
optoMW = getLatestOptoThreshold(params.IDstr,desiredPerformanceThreshold);
optoVolts = fzero(@(x) polyval(ledCalibrationResults.curve,x) - optoMW,0.5);
laserStim = laserStim * optoVolts;

params.laserIntensities = [0 optoVolts];

% shuffle the seed to make the trials random each time, but save the state
% to ensure we can reconstruct trial order if all else fails
params.rngState = rng('shuffle');

% presentation probabilities
%params.offsetP = [1/6 1/6 1/6 1/6 1/6 1/6];
%params.offsetP = [.2 .2 .2 .2 .2];
params.dbP = [.3 .3 .4];

% open data file
dt = datestr(now,'yymmddHHMM');
params.IDsess   = [params.IDstr '_' dt];
params.fn       = [params.data filesep params.IDsess];
fn = [params.fn '_offsetTesting_opto.txt'];
mat = [params.fn '_offsetTesting_opto.mat'];

% graph title
tstr = sprintf('%s - %s (%s)\nOffset Performance (thresh = %s)',...
    params.IDstr, ...
    dt, ...
    params.boothID, ...
    num2str(thresh));

% check for open file
if exist(fn,'file')
    warning(sprintf('File %s already exists!',fn));
    keyboard
end
fid = fopen(fn,'w');

fprintf('PRESS ANY KEY TO START...\n');
KbWait;

% send params to arduino
params.timeoutD = 10;
fprintf(p,'%f %f %f %f %d ',[params.holdD params.respD ...
    params.rewardDuration params.timeoutD params.debounceTime]);

tt = [];
cnt = 1;
runningAverage = 20;
while cnt < 1e6
    out = serialRead(p,params.boothID);
    
    % write to file and to command window
    fprintf(fid,'\n%s',out);
    fprintf('%s\n',strtrim(out));
    
    if contains(out,'TRIAL')
        % random number to determine trial type
        num = rand;
        
        % choose offset
        intd = [0 cumsum(params.offsetP)];
        d = discretize(num,intd,'IncludedEdge','right');
        
        % choose target intensity
        %%TODO: reduce likelihood of easy target? (that would be in params.dbP?)
        intl = [intd(d) intd(d) + (params.offsetP(d).*cumsum(params.dbP))];
        l = discretize(num,intl,'IncludedEdge','right');
                
        % signal or noise
        tt(cnt,1) = l - 1;
        
        % make sure there aren't too many repeats of signal or noise
        if cnt > 3 
            if all(tt(end-3:end-1,1) == 0)
                % if they're all noise, make next trial a signal trial
                % according to the signal probabilities
                intl = [0 cumsum(params.dbP(2:end)) / sum(params.dbP(2:end))];
                l = discretize(rand,intl,'IncludedEdge','right');
                tt(cnt,1) = l;
            end
            if all(tt(end-3:end-1,1) > 0)
                % if they're all signal trials, make the next trial noise
                tt(cnt,1) = 0;
            end
        end
        
        % determine offset
        tt(cnt,2) = d;
        
        % determine noise pattern
        tt(cnt,3) = randi(size(stim,3),1);
        
        % determine LED on/off status
        tt(cnt,4) = rand > noStimProb;
        
        % prevent two opto trials in a row
        if cnt > 1 && tt(end-1,4) > 0
            tt(cnt,4) = 0;
        end
        
        % send trial type to arduino
        fprintf(p,'%d',double(tt(cnt,1)>0));
                
        % queue stimulus
        if tt(cnt,1) == 0
            lvl = randi(size(stim,1));
        else
            lvl = tt(cnt,1);
        end
        level(cnt) = lvl;
        sound = [stim{(tt(cnt,1)>0)+1,tt(cnt,2),tt(cnt,3),lvl} * params.ampF; ...
            events{tt(cnt,2)} * params.ampF; ...
            laserStim * params.ampF * tt(cnt,4); ...
            zeros(size(laserStim))]';
        queueOutput(s,sound,params.device);
        cnd = sprintf('COND%d%d%d%d',tt(cnt,:));
        fprintf(fid,'%04d %s\r',cnt,['00000000 ' cnd]);
        fprintf('%04d %s\n',cnt,['00000000 ' cnd]);
    elseif contains(out,'TON')
        % play stimulus
        startOutput(s,params.device);
    elseif contains (out, 'RESEND')
        % send the stimulus again
        stop(s);
        queueOutput(s,sound,params.device);
        startOutput(s,params.device);
    elseif contains(out,'TOFF')
        % make sure we're ready for the next trial
        if strcmp(params.device,'NIDAQ') || contains(params.device,'Lynx E44')
            if s.IsRunning
                stop(s);
            end
        end
        % plot the stuff
        plotOnline(tt,resp,zeros(size(resp)),runningAverage,tstr);
        cnt = cnt + 1;
    elseif contains(out,'REWARDON') || contains(out,'TOSTART')
        % some response logic
        resp(cnt) = 1;
        
        % stop the stimulus if it is a timeout
        if contains(out,'TOSTART')
            if strcmp(params.device,'NIDAQ') || contains(params.device,'Lynx E44')
                stop(s);
            end
        end
    elseif contains(out,'MISS') || contains(out,'CORRECTREJECT')
        resp(cnt) = 0;
    elseif contains(out,'USEREXIT')
        break;
    end
end

% save matfile
if ~exist('resp','var')
    resp = [];
elseif ~exist('level','var')
    level = [];
end
save(mat,'params','tt','resp','level');

% close everything
delete(instrfindall)
if strcmp(params.device,'NIDAQ') || contains(params.device,'Lynx E44')
    stop(s);
end
fclose('all');
delete(p);

% load the arduino sketch
hexPath = [params.hex filesep 'blank.ino.hex'];
loadArduinoSketch(params.com,hexPath);

% plot performance over time and save
f1 = figure(1);
[~,trialType,response,~] = parseLog(fn);.9
plotOnline(trialType,response,zeros(size(response)),runningAverage,tstr);
print(f1,sprintf('%s_offsetTesting_opto_performance.png',params.fn),'-dpng','-r300');

%%TODO: find out what this is supposed to do and fix it
% % and psychometric performance
% f2 = figure(2);
% l = params.targetDBShift;
% plotOffsetSession(trialType(trialType(:,4)==1,:),response(trialType(:,4)==1)');
% title(sprintf('%s Opto Offset Curve',params.IDsess));
% print(f2,sprintf('%s_offsetTesting_opto_curve_opto.png',params.fn),'-dpng','-r300');
% 
% f3 = figure(3);
% l = params.targetDBShift;
% plotOffsetSession(trialType(trialType(:,4)==0,:),response(trialType(:,4)==0'));
% title(sprintf('%s No Opto Offset Curve',params.IDsess));
% print(f3,sprintf('%s_offsetTesting_opto_curve_no_opto.png',params.fn),'-dpng','-r300');

% compute percent correct and reward count
if length(resp)==length(tt)
    pc = mean(resp' == (tt(:,1)>0));
    rews = sum(resp'==1 & (tt(:,1)>0));
else
    pc = mean(resp' == (tt(1:length(resp),1)>0));
    rews = sum(resp'==1 & (tt(1:length(resp),1)>0));
end

fprintf('\n\nPERCENT CORRECT: %02.2f\n\n',pc);
fprintf('\nReceived %03d rewards: %0.4f nL per reward (if  received 1 mL total)\n\n', ...
    rews,1/rews*1000);