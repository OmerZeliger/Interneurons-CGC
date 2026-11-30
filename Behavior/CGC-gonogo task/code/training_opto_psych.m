function training_opto_psych(s,params)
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

% construct the stimuli
%params.noiseD = params.baseNoiseD + [.25 .5 .75 1];
params.stim = fullfile('D:\stimuli\gainBehavior',...
    sprintf('%s_%s%sChord-%s-dual.mat',...
    params.stimVersion,...
    params.stimLabel,...
    params.contrastCondition,...
    params.boothID));
[stim, events, params.target, params.targetF] = constructStimChords(params);

% construct the laser stimulus
laserStim = constructRampedLaserStimulus(max(params.noiseD) + params.postTargetTime,...
    params.fs,40,0.1,0.1);

% the number of levels of optogenetic stimulation
% numOptoLevels = 3; % mouse 5
numOptoLevels = length(params.laserIntensities) - 1;

% probability of no led stimulation
%noStimProb = 0.75; % mouse 5
noStimProb = 0.5;
% noStimProb = 0.5; % all other mice
params.optoP = 1-noStimProb;

% get the calibration file name to calculate opto level from booth number and volts
params.ledCalibration = getLatestLEDCalibration(params.boothID);

% the different laser intensities
% ramped from 20% to 100%:
% laserIntensities = (0:numOptoLevels)/numOptoLevels
% logspace from 10% to 100%:
% laserIntensities = [0 logspace(log10(.1),log10(1.5),numOptoLevels)]; % mouse 2,3 initial psych curve
% laserIntensities = [0 logspace(log10(1.1),log10(1.5),numOptoLevels)]; % mouse 5 initial psych curve
% ramped from 0.1 by 0.1 increments
% laserIntensities = 0.1 * (0:numOptoLevels);
% laserIntensities = 0:numOptoLevels; % mouse 6 initial psych curve

% laserIntensities(laserIntensities == 0.1) = 0.105;

% shuffle the seed to make the trials random each time, but save the state
% to ensure we can reconstruct trial order if all else fails
params.rngState = rng('shuffle');

% open data file
dt = datestr(now,'yymmddHHMM');
params.IDsess   = [params.IDstr '_' dt];
params.fn       = [params.data filesep params.IDsess];
fn = [params.fn '_training_opto_psych.txt'];
mat = [params.fn '_training_opto_psych.mat'];

% graph title
tstr = sprintf('%s - %s (%s)\n %s Training-Opto Performance',...
    params.IDstr, ...
    dt, ...
    params.boothID, ...
    params.contrastCondition);

% check for open file
if exist(fn,'file')
    warning(sprintf('File %s already exists!',fn));
    keyboard
end
fid = fopen(fn,'w');

fprintf('PRESS ANY KEY TO START...\n');
KbWait;

% send params to arduino
fprintf(p,'%f %f %f %f %d ',[params.holdD params.respD ...
    params.rewardDuration params.timeoutD params.debounceTime]);

tt = [];
cnt = 1;
runningAverage = 20;
while cnt < 2000
    out = serialRead(p,params.boothID);
    
    % write to file and to command window
    fprintf(fid,'\n%s',out);
    fprintf('%s\n',strtrim(out));
    
    if contains(out,'TRIAL')
        % determine trial type
        tt(cnt,1) = rand > .5;
        
        % make sure there aren't too many repeats
        if cnt > 3 && range(tt(end-3:end-1,1)) == 0
            tt(cnt,1) = ~tt(cnt-1,1);
        end
        
        % send trial type to arduino
        fprintf(p,'%d',tt(cnt,1));
        
        % determine offset
        %tt(cnt,2) = randi(size(stim,2),1);
        intd = [0 cumsum(params.offsetP)];
        d = discretize(rand,intd,'IncludedEdge','right');
        tt(cnt,2) = d;
        
        % determine noise pattern
        tt(cnt,3) = randi(size(stim,3),1);
        
        % determine LED on/off status
        tt(cnt,4) = rand > noStimProb;
        
        % prevent two opto trials in a row
        if cnt > 1 && tt(end-1,4) > 0
            tt(cnt,4) = 0;
        end
        
        % determine led strength
        tt(cnt,4) = tt(cnt,4) * randi(numOptoLevels);
                
        % queue stimulus
        sound = [stim{tt(cnt,1)+1,tt(cnt,2),tt(cnt,3)} * params.ampF; ...
            events{tt(cnt,2)} * params.ampF; ...
            laserStim * params.ampF * params.laserIntensities(tt(cnt,4)+1); ...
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
            if s.ScansQueued > 0
                stop(s);
            end
        end
        % plot the stuff
        abort(cnt) = 0;
        plotOnline(tt,resp,abort,runningAverage,tstr);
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
save(mat,'params','tt','resp');

delete(instrfindall)
if strcmp(params.device,'NIDAQ') || contains(params.device,'Lynx E44')
    stop(s);
end
fclose('all');
delete(p)
% load the arduino sketch
hexPath = [params.hex filesep 'blank.ino.hex'];
loadArduinoSketch(params.com,hexPath);

% save figure
f1 = figure(1);[~,tt,resp,~] = parseLog(fn);
% plotOnline(tt(:,1),resp,abort,runningAverage,tstr);
plotOnline(tt,resp,abort,runningAverage,tstr);
print(f1,sprintf('%s_training_opto_psych_performance.png',params.fn),'-dpng','-r300');

% compute percent correct
if length(resp)==length(tt)
    pc = sum(resp' == tt(:,1)) / length(resp);
else
   pc = sum(resp' == tt(1:length(resp),1)) / length(resp); 
end
rews = sum(resp'==1 & (tt(:,1)>0));
fprintf('\n\nPERCENT CORRECT: %02.2f\n\n',pc);
fprintf('\nReceived %03d rewards: %0.4f nL per reward (if  received 1 mL total)\n\n', ...
    rews,1/rews*1000);