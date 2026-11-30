function fitDBPsychCurve(mouseID, cond, saveData, numSessions)
% cond = hilo or lohi
% numSessions = only analyze the most recent n good sessions (over 50
% trials, opto working properly, correct contrast switch condition, etc)
% if numSessions isn't specified, use em all

if nargin < 4 || isempty(numSessions)
    numSessions = 1000;
end

if nargin < 3 || isempty(saveData)
    saveData = false;
end

%% load data and clean up for analysis
addpath(fullfile(pwd,'_analysis'));

sessionTables = extractSessionsOfType(fullfile(pwd,'_data',mouseID),...
    'testing_opto_dbpsych');
% get rid of sessions with <50 trials
sessionTables(cellfun(@(X) size(X,1) < 50, sessionTables)) = [];

% sort sessions by time
[~,idx] = sort(cellfun(@(X) X.Date(1), sessionTables));
sessionTables = sessionTables(idx);

% determine which sessions are going to be used to calculate opto threshold:
% contrast switch condition:
sessionTables(~cellfun(@(X) strcmpi(cond,X.ContrastSwitch(1)), sessionTables)) = [];

% get last n sessions:
if numSessions > size(sessionTables,1)
    warning(['< ' num2str(numSessions) ' good sessions exist, using ' ...
        num2str(size(sessionTables,1)) ' sessions instead.']);
    numSessions = size(sessionTables,1);
end
%sessionTables = sessionTables(end - numSessions + 1:end);
sessionTables = vertcat(sessionTables{end - numSessions + 1:end});

% remove opto sessions
sessionTables(sessionTables.Opto > 0,:) = [];

%% calculate performance at each target level
dbLevels = unique(sessionTables.TargetDB);
dbLickRate = zeros(size(dbLevels));
dbWeights = zeros(size(dbLevels));

for i = 1:length(dbLevels)
    dbTrials = sessionTables.TargetDB == dbLevels(i);
    dbLickRate(i) = hitRate(ones(sum(dbTrials),1), ...
        sessionTables.Response(dbTrials));
    dbWeights(i) = sum(dbTrials);
end

%% fit psych curve to hit rate
[curveParams,mdl,threshold,sensitivity,fmcon,minfun,halfPerformanceDB] = ...
    fitLogGrid(dbLevels,dbLickRate,[6;20;1;1],dbWeights,[],max(dbLickRate)/2);

curveFunction = @(x) mdl(curveParams,x);

xs = linspace(min(dbLevels),max(dbLevels),1000);

figure(2);
hold on;
scatter(dbLevels,dbLickRate);
plot(xs, mdl(curveParams,xs));
hold off;

%% save the data
if saveData
    save(fullfile(pwd,'_db_thresholds',...
        [mouseID '_' datestr(now,'yymmdd') '_' cond '_volumePsychCurve.mat']),...
        'curveFunction','curveParams','halfPerformanceDB');
end


end