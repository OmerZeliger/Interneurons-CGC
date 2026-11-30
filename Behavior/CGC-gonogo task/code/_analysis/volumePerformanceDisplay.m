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
mouseData = '_data\OZ021';
filePath = pwd;
ledCalibDir = 'led_calibration';
thorlabsCalib = '220323_led-calibration_thorlabs-blue-470nm-led_prizmatix-500um-50cm-cable.mat';
%prizmatixCalib = '220323_led-calibration_prizmatix-dual-blue-460nm-led_prizmatix-500um-50cm-cable.mat';
 

% get all the trial .mat files
files = dir(fullfile(filePath,mouseData));
files = string({files.name})';
matFiles = false(size(files));
for i = 1:length(files)
    [~,~,extension] = fileparts(char(files(i)));
    matFiles(i) = strcmp(extension,'.mat');
end

matFiles = files(matFiles);

%%
figureNum = 1;

trialTimes = zeros(size(matFiles));
percentsCorrect = zeros(size(matFiles));
optoTrials = false(size(matFiles));
longSessions = false(size(matFiles));
ledIntensities = cell(size(matFiles));
testingSessions = false(size(matFiles));
controlSessions = false(size(matFiles));
dbPsychSessions = false(size(matFiles));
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
    
    if numTrials > 0 && (any(strfind(trialInfo(3),'testing')) || any(strfind(trialInfo(3),'Testing')))
        testingSessions(i) = true;
        
        % find the point where the mouse gave up
        % adapted from Chris's code
        % TODO: actually use this somewhere
        goodTrials = false(size(resp));
        goodTrials(1:(length(resp) - find(cumsum(flipud(resp)) == 7,1,'first'))) = true;
        
        % label control sessions
        controlSessions(i) = any(strfind(params.note,'control'));
        try
            controlSessions(i) = controlSessions(i) || params.optoThresh > 0.8;
        catch
        end
        
        dbPsychSessions(i) = any(strfind(matFiles(i),'dbpsych'));
        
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
                tt(:,4) = 0;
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
%         if thorlabs
%             load(fullfile(filePath,ledCalibDir,thorlabsCalib));
%         else
%             load(fullfile(filePath,ledCalibDir,prizmatixCalib));
%         end
        
        ledVals = polyval(ledCalibrationResults.curve,params.laserIntensities);
        ledVals(params.laserIntensities == 0) = 0;
        ledIntensities{i} = ledVals;
        
        % determine target volumes used
        dbVals = [0 params.targetDBShift];
        
        % calculate percent correct
        percentsCorrect(i) = percentCorrect(resp,tt,abort);
        
        % calculate hit and fa rates
        hitRate(i) = calculateRates(resp,tt(:,1),1,1);
        faRate(i) = calculateRates(resp,tt(:,1),1,0);
        
        try
            %%TODO: fix this try-catch workaround (designed for mouse OZ019)
            params.ledCalibration; % only add sessions that have calibration.
            % extract all target volume psych trials across sessions
            if length(dbVals) > 2 && ~controlSessions(i) && longSessions(i) % && dbPsychSessions(i)
                psychTrials = vertcat(psychTrials,horzcat(...
                    dbVals(tt(goodTrials,1)+1)',... % target volume
                    resp(goodTrials),... % did the mouse lick
                    reshape(ledVals(tt(goodTrials,4)+1),[],1),... % light intensity in mW
                    tt(goodTrials,2))... % offset timing
                    ); %#ok<AGROW>
            end
        catch
        end
    end
end

% %% opto adaptation curve
% halfOptoStrength = psychTrials(psychTrials(:,3) > getLatestOptoThreshold(params.IDstr,0.75) ...
%     & psychTrials(:,3) < getLatestOptoThreshold(params.IDstr,0.25),:);
% 
% offsets = unique(psychTrials(:,4));
% hits = zeros(1,length(offsets));
% falseAlarms = zeros(1,length(offsets));
% for i = 1:length(offsets)
%     optos = halfOptoStrength(:,4) == offsets(i);
%     hits(i) = calculateRates(halfOptoStrength(optos,2),halfOptoStrength(optos,1),1,1);
%     falseAlarms(i) = calculateRates(halfOptoStrength(optos,2),halfOptoStrength(optos,1),1,0);
% end
% figure(figureNum);
% figureNum = figureNum + 1;
% subplot(2,1,1);
% plot(hits);
% ylim([0 1]);
% title('Hit rate at subsequent timepoints');
% subplot(2,1,2);
% plot(falseAlarms);
% ylim([0 1]);
% title('False alarm rate at subsequent timepoints');

%% psych curve for performance across different target volume levels
for optoCond = [1 0]
    optos = (psychTrials(:,3)>0) == optoCond;
    dbVals = unique(psychTrials(:,1));
    
    respRate = zeros(1,length(dbVals));
    weights = zeros(1,length(dbVals));
    for i = 1:length(dbVals)
        vols = (psychTrials(:,1) == dbVals(i)) & optos;
        weights(i) = sum(vols);
        respRate(i) = calculateRates(psychTrials(vols,2),psychTrials(vols,1)>0,1,dbVals(i) > 0);
    end
    
    xVals = dbVals;
    
    figure(figureNum);
    figureNum = figureNum + 1;
    scatter(xVals,respRate);
    ylim([0 1]);
    xlim([0 25]);
    % set(gca,'xscale','log');
    title(['hit rate ' num2str(optoCond) ' opto']);
    xlabel('target volume (db)');
end

%%
[curveParams,mdl,threshold,sensitivity,fmcon,minfun,halfPerformanceDB] = ...
    fitLogGrid(xVals,respRate,[8;.5;respRate(1);1-respRate(end)],weights,[],max(respRate)/2);

%%
figure(figureNum);
figureNum = figureNum + 1;
hold on;

xes = linspace(0,max(xVals),1000);
plot(xes,mdl(curveParams,xes));
scatter(xVals,respRate);
ylim([0 1]);
xlim([0 25]);
hold off;
title([params.IDstr ' hit rate']);
xlabel('Target volume (db)');
ylabel('Average hit rate');

curveFunction = @(x) mdl(curveParams,x);

if saveData
    save(fullfile(filePath,'_db_thresholds',...
        [params.IDstr '_' datestr(now,'yymmdd') '_volumePsychCurve.mat']),...
        'curveFunction','curveParams','halfPerformanceDB');
end