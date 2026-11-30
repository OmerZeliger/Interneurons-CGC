%% useful functions
% calculate percent correct within a trial
percentCorrect = @(resp,tt,abort) ...
    sum(((resp&tt(:,1)) | (~resp&~tt(:,1))) & ~abort)/(length(resp) - sum(abort));

% calculate hit/false alarm rate of the given trials
% resp is a logical vector with mouse responses
% tt is a logical vector with whether the target is present
% lick is a scalar logical for if the mouse licks
% target is a scalar logical for whether the target is present
% (eg lick = 1 target = 1 looks for hits)
% (while lick = 1 target = 0 looks for false alarms)
calculateRates = @(resp,tt,lick,target) ...
    sum(resp(tt==target) == lick)/sum(tt == target);

%% filepaths
saveData = false;
mouseData = '_data\OZ015';
filePath = pwd; %'D:\GitHub\CGC-gonogo';
ledCalibDir = 'led_calibration';
thorlabsCalib = '220323_led-calibration_thorlabs-blue-470nm-led_prizmatix-500um-50cm-cable.mat';
%prizmatixCalib = '220323_led-calibration_prizmatix-dual-blue-460nm-led_prizmatix-500um-50cm-cable.mat';
 

% get all the trial .mat files
files = dir(fullfile(filePath,mouseData,'*training_opto_psych.mat'));
files = string({files.name})';
% matFiles = false(size(files));
% for i = 1:length(files)
%     [~,~,extension] = fileparts(char(files(i)));
%     matFiles(i) = strcmp(extension,'.mat');
% end
% 
% matFiles = files(matFiles);

% sort the files by date
trialInfo = split(files,{'_','.'});
trialDate = datetime(trialInfo(:,2),'InputFormat','yyMMddHHmm');
[~,idx] = sort(trialDate);
matFiles = files(idx);

%%
figureNum = 1;

trialTimes = zeros(size(matFiles));
percentsCorrect = zeros(size(matFiles));
optoTrials = false(size(matFiles));
longSessions = false(size(matFiles));
ledIntensities = cell(size(matFiles));
controlSessions = false(size(matFiles));
hitRate = zeros(size(matFiles));
faRate = zeros(size(matFiles));
psychTrials = [];
for i = 1:length(matFiles)
    % extract date info from file name
    trialInfo = split(matFiles(i),{'_','.'});
    trialDate = datetime(trialInfo(2),'InputFormat','yyMMddHHmm');
    trialTimes(i) = datenum(trialDate);
    
    % load the trial results
    abort = [];
    load(fullfile(char(filePath),char(mouseData),char(matFiles(i))));
    resp = resp';
    numTrials = min(size(resp,1),size(tt,1));
    resp = resp(1:numTrials,:);
    tt = tt(1:numTrials,:);
    if isempty(abort)
        abort = false(1,numTrials);
    end
    abort = abort';
    if size(abort,1) < numTrials
        abort(numTrials) = false;
    end
    
    if numTrials > 0 && strcmp(trialInfo(3),'training')
        % find the point where the mouse gave up
        % adapted from Chris's code
        % TODO: actually use this somewhere
        goodTrials = false(size(resp));
        goodTrials(1:(length(resp) - find(cumsum(flipud(resp)) == 7,1,'first'))) = true;
        
        % label control sessions
        controlSessions(i) = any(strfind(params.note,'control'));
        
        % label long sessions (50 trials or more)
        longSessions(i) = numTrials>=50;
        
        % determine the led intensities
        try
            params.laserIntensities(params.laserIntensities < 0) = 0;
        catch
            if any(strcmp('opto',trialInfo))
                if any(strcmp('psych',trialInfo))
                    % if it's an opto psych curve from before laserIntensities
                    params.laserIntensities = [0 0.105 0.2 0.3 0.4 0.5];
                else
                    % if it's a constant strength opto trial from before laserIntensities
                    params.laserIntensities = 0:1;
                end
            else
                % if there were no opto trials
                params.laserIntensities = 0;
            end
        end
        
        if any(strcmp('opto',trialInfo))
            optoTrials(i) = 1;
        end
        
        % is the thorlabs led used? 1 if thorlabs, 0 if prizmatix
        %thorlabs = any(strfind(params.note,'thorlabs'));
        
        % load the correct led calibration curve
        try
            load(fullfile(pwd,ledCalibDir,params.ledCalibration));
        catch
            %if thorlabs
            load(fullfile(filePath,ledCalibDir,thorlabsCalib));
        end
        %else
        %    load(fullfile(filePath,ledCalibDir,prizmatixCalib));
        %end
        
        ledVals = polyval(ledCalibrationResults.curve,params.laserIntensities);
        ledVals(params.laserIntensities == 0) = 0;
        ledIntensities{i} = ledVals;
        
        % calculate percent correct
        percentsCorrect(i) = percentCorrect(resp,tt,abort);
        
        % calculate hit and fa rates
        hitRate(i) = calculateRates(resp,tt(:,1),1,1);
        faRate(i) = calculateRates(resp,tt(:,1),1,0);
        
        % calculate psychometric curves with HR and FA
        if length(params.laserIntensities) > 2 && ~controlSessions(i) && longSessions(i)...
                && length(matFiles)-i < 5 % only save most recent five files
            hits = zeros(1,length(params.laserIntensities));
            falseAlarms = zeros(1,length(params.laserIntensities));
            for j = 1:length(params.laserIntensities)
                optos = tt(:,4) == j-1;
                hits(j) = calculateRates(resp(optos),tt(optos,1),1,1);
                falseAlarms(j) = calculateRates(resp(optos),tt(optos,1),1,0);
            end
            
%             figure(figureNum);
%             figureNum = figureNum + 1;
%             plot(params.laserIntensities,hits);
%             
%             figure(figureNum);
%             figureNum = figureNum + 1;
%             plot(params.laserIntensities,falseAlarms);
            
            try
                %%TODO: fix this try-catch workaround (designed for mouse OZ015)
                params.ledCalibration; % only add sessions that have calibration.
                psychTrials = vertcat(psychTrials,horzcat(...
                    tt(goodTrials,1),... % was there a target
                    resp(goodTrials),... % did the mouse lick
                    ledVals(tt(goodTrials,4)+1)',... % light intensity in mW
                    tt(goodTrials,2))... % offset timing
                    ); %#ok<AGROW>
            catch
            end
        end
    end
end
%%

figure(figureNum);
figureNum = figureNum + 1;
hold on;
scatter(trialTimes(optoTrials & longSessions & ~controlSessions),...
    percentsCorrect(optoTrials & longSessions & ~controlSessions),...
    100,[.8 .8 1],'o','filled');

scatter(trialTimes(optoTrials & longSessions & controlSessions),...
    percentsCorrect(optoTrials & longSessions & controlSessions),...
    100,[1 .8 .8],'o','filled');

scatter(trialTimes(longSessions),percentsCorrect(longSessions));
datetick('x');
ylim([0 1]);

scatter(trialTimes(~longSessions),percentsCorrect(~longSessions),...
    10,[1 0 0],'o','filled');

title('performance over time');
legend('opto sessions','control opto sessions','non-opto sessions',...
    'short sessions (<50 trials)','Location','southoutside');
hold off;

%% opto adaptation curve
halfOptoStrength = psychTrials(psychTrials(:,3) > getLatestOptoThreshold(params.IDstr,0.75) ...
    & psychTrials(:,3) < getLatestOptoThreshold(params.IDstr,0.25),:);

offsets = unique(psychTrials(:,4));
hits = zeros(1,length(offsets));
falseAlarms = zeros(1,length(offsets));
for i = 1:length(offsets)
    optos = halfOptoStrength(:,4) == offsets(i);
    hits(i) = calculateRates(halfOptoStrength(optos,2),halfOptoStrength(optos,1),1,1);
    falseAlarms(i) = calculateRates(halfOptoStrength(optos,2),halfOptoStrength(optos,1),1,0);
end
figure(figureNum);
figureNum = figureNum + 1;
subplot(2,1,1);
plot(hits);
ylim([0 1]);
title('Hit rate at subsequent timepoints');
subplot(2,1,2);
plot(falseAlarms);
ylim([0 1]);
title('False alarm rate at subsequent timepoints');

%%
ledVals = unique(psychTrials(:,3));

hits = zeros(1,length(ledVals));
falseAlarms = zeros(1,length(ledVals));
percentsCorrect = zeros(1,length(ledVals));
weights = zeros(1,length(ledVals));
for i = 1:length(ledVals)
    optos = psychTrials(:,3) == ledVals(i);
    weights(i) = sum(optos);
    hits(i) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,1);
    falseAlarms(i) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,0);
    percentsCorrect(i) = percentCorrect(psychTrials(optos,2),psychTrials(optos,1),false(sum(optos),1));
end

xVals = ledVals;

figure(figureNum);
figureNum = figureNum + 1;
subplot(2,1,1);
scatter(xVals,hits);
ylim([0 1]);
% set(gca,'xscale','log');
title('hit rate');
xlabel('led intensity (mW)');

subplot(2,1,2);
scatter(xVals,falseAlarms);
ylim([0 1]);
% set(gca,'xscale','log');
title('false alarm rate');
xlabel('led intensity (mW)');

%%
[curveParams,mdl,threshold,sensitivity,fmcon,minfun,halfPerformanceMW] = ...
    fitLogGrid(xVals,hits,[6;10;1;1],weights,[],max(hits)/2);

% [curveParams,mdl,threshold,sensitivity,fmcon,minfun,halfPerformanceMW] = ...
%     fitLogGrid(xVals,hits,[6;10;1;1],weights,[],max(hits)/2);

%%
figure(figureNum);
figureNum = figureNum + 1;
hold on;

xes = linspace(0,max(xVals),1000);
plot(xes,mdl(curveParams,xes));
scatter(xVals,hits);
% scatter(xVals,percentsCorrect);
hold off;

curveFunction = @(x) mdl(curveParams,x);

if saveData
    save(fullfile(filePath,'_opto_thresholds',...
        [params.IDstr '_' datestr(now,'yymmdd') '_optoPsychCurve.mat']),...
        'curveFunction','curveParams','halfPerformanceMW');
    %halfPerformanceLED is saved in mW
end

%%
logLedVals = log(ledVals);
bins = linspace(min(logLedVals(isfinite(logLedVals))),max(logLedVals),10);

hits = zeros(1,length(bins));
falseAlarms = zeros(1,length(bins));

optos = psychTrials(:,3) == 0;
hits(1) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,1);
falseAlarms(1) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,0);

for i = 2:length(bins)
    optos = bins(i-1) <= log(psychTrials(:,3)) & log(psychTrials(:,3)) <= bins(i);
    hits(i) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,1);
    falseAlarms(i) = calculateRates(psychTrials(optos,2),psychTrials(optos,1),1,0);
end

xVals = [0 exp((bins(1:end-1) + bins(2:end))/2)];

figure(figureNum);
figureNum = figureNum + 1;
subplot(2,1,1);
scatter(xVals,hits);
ylim([0 1]);
% set(gca,'xscale','log');
title('binned hit rate');
xlabel('led intensity (mW)');

subplot(2,1,2);
scatter(xVals,falseAlarms);
ylim([0 1]);
% set(gca,'xscale','log');
title('binned false alarm rate');
xlabel('led intensity (mW)');

% % not enough false alarms
% figure(figureNum);
% figureNum = figureNum + 1;
% scatter(xVals,norminv(hits) - norminv(falseAlarms));
% title('binned discriminability index');
% %set(gca,'xscale','log');