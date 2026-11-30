%% statistics table
statTable = struct([]);

%% plot training performance over time
clearvars -except statTable

homebase = fileparts(which('generate_behavior_figures'));

dataDir = fullfile(fileparts(homebase),'data');
addpath(fullfile(homebase,'Convenience Functions'));

listing = dir(dataDir);
mouseID = {listing.name};

mouseID = mouseID(cellfun(@(x) isequal(x,1),regexp(mouseID,'[A-Z][A-Z][0-9][0-9]')));


mouseTables = cell(length(mouseID),1);
for i = 1:length(mouseID)
    mouseTables{i} = extractSessionsOfType(fullfile(dataDir,mouseID{i}),'training');
end

% get rid of sessions with less than 20 trials
for i = 1:length(mouseTables)
    temp = mouseTables{i};
    temp(cellfun(@(X) size(X,1) < 20, temp)) = [];
    mouseTables{i} = temp;
end

% get rid of sessions without any trials
mouseTables = mouseTables(~cellfun(@isempty, mouseTables));
for i = 1:length(mouseTables)
    mouseTables{i} = mouseTables{i}(~cellfun(@isempty, mouseTables{i}));
end

% separate mice by hilo vs lohi first
hiloTables = mouseTables(cellfun(@(X) strcmpi('hilo',X{1}.ContrastSwitch(1)),mouseTables));
lohiTables = mouseTables(cellfun(@(X) strcmpi('lohi',X{1}.ContrastSwitch(1)),mouseTables));

% get rid of lohi sessions for hilo mice
for i = 1:length(hiloTables)
    temp = hiloTables{i};
    temp(cellfun(@(X) strcmpi('lohi',X.ContrastSwitch(1)),temp)) = [];
    hiloTables{i} = temp;
end

% get rid of hilo sessions for lohi mice
for i = 1:length(lohiTables)
    temp = lohiTables{i};
    temp(cellfun(@(X) strcmpi('hilo',X.ContrastSwitch(1)),temp)) = [];
    lohiTables{i} = temp;
end

% get rid of mice that have no sessions
hiloTables = hiloTables(~cellfun(@isempty, hiloTables));
lohiTables = lohiTables(~cellfun(@isempty, lohiTables));

maxSizeHilo = max(cellfun(@length,hiloTables));
pcHilo = nan(maxSizeHilo,length(hiloTables));
for i = 1:length(hiloTables)
    for j = 1:length(hiloTables{i})
        currentSession = hiloTables{i}{j};
        pcHilo(j,i) = percentCorrect(currentSession.TargetLevel,currentSession.Response);
        
    end
end

maxSizeLohi = max(cellfun(@length,lohiTables));
pcLohi = nan(maxSizeLohi,length(lohiTables));
for i = 1:length(lohiTables)
    for j = 1:length(lohiTables{i})
        currentSession = lohiTables{i}{j};
        pcLohi(j,i) = percentCorrect(currentSession.TargetLevel,currentSession.Response);
        
    end
end

% plot the stuff
subplot(1,2,1);
hold on;
plot([1 maxSizeHilo],[.5 .5],'Color',[0 0 0],'LineStyle','--');
plot([1 maxSizeHilo],[.8 .8],'Color',[0 0 0],'LineStyle','--');
plot(pcHilo,'Color',[0 0 1 .5],'LineWidth',1);
patchErrorbar((1:size(pcHilo,1))',mean(pcHilo,2,"omitnan"),...
    std(pcHilo,0,2,"omitnan")/sqrt(length(hiloTables)),[0 0 1],.2,'LineWidth',2);
hold off;
ylim([.4 1]);
title('Hilo training performance by session');
ylabel('Percent correct'); xlabel('Session number');

subplot(1,2,2);
hold on;
plot([1 maxSizeLohi],[.5 .5],'Color',[0 0 0],'LineStyle','--');
plot([1 maxSizeLohi],[.8 .8],'Color',[0 0 0],'LineStyle','--');
plot(pcLohi,'Color',[1 0 0 .5],'LineWidth',1);
patchErrorbar((1:size(pcLohi,1))',mean(pcLohi,2,"omitnan"),...
    std(pcLohi,0,2,"omitnan")/sqrt(length(lohiTables)),[1 0 0],.2,'LineWidth',2);
hold off;
ylim([.4 1]);
title('Lohi training performance by session');
ylabel('Percent correct'); xlabel('Session number');


% how many sessions to threshold for each mouse
performanceThreshold = .8;

temp = conv2(pcHilo >= performanceThreshold,[0;0;1;1;1],'same')==3;
hiloSessToThresh = nan(1,size(temp,2));
for i = 1:length(hiloSessToThresh)
    try
        hiloSessToThresh(i) = find(temp(:,i),1,'first');
    catch
    end
end
hiloSessToThresh(isnan(hiloSessToThresh)) = [];

temp = conv2(pcLohi >= performanceThreshold,[0;0;1;1;1],'same')==3;
lohiSessToThresh = nan(1,size(temp,2));
for i = 1:length(lohiSessToThresh)
    try
        lohiSessToThresh(i) = find(temp(:,i),1,'first');
    catch
    end
end
lohiSessToThresh(isnan(lohiSessToThresh)) = [];

statTable(end+1).Comparison = 'Number of sessions to reach performance threshold';
statTable(end).Figure = 'S7d';
statTable(end).Center = sprintf('Hilo: %f\nLohi: %f\n(Median)',...
    median(hiloSessToThresh), median(lohiSessToThresh));
statTable(end).Spread = sprintf('Hilo: %f\nLohi: %f\n(IQR)',...
    iqr(hiloSessToThresh), iqr(lohiSessToThresh));
statTable(end).N = sprintf('%d hilo, %d lohi',...
    length(hiloSessToThresh),length(lohiSessToThresh));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test';

[p,~,stats] = ranksum(hiloSessToThresh,lohiSessToThresh);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(length(hiloSessToThresh)+length(lohiSessToThresh)));
statTable(end).P = p;

% bar plot of number of sessions
figure; hold on;
scatter(ones(size(hiloSessToThresh)),hiloSessToThresh,[],[0 0 1],'filled');
scatter(2*ones(size(lohiSessToThresh)),lohiSessToThresh,[],[1 0 0],'filled');
boxplot([hiloSessToThresh lohiSessToThresh],[ones(size(hiloSessToThresh)) 2*ones(size(lohiSessToThresh))]);
title('Number of training sessions to criterion')
ylabel('# sessions');



%% plot psych curves for each mouse pooled across target offsets
clearvars -except statTable dataDir

% various constants
performanceThreshold = .5; % good sessions must have >50% correct
minSessionLength = 50; % good sessions must be 50 trials or longer
hiloFAthreshold = 0.5; % good hilo sessions must have <50% false alarms
lohiFAthreshold = 0.6; % good lohi sessions must have <60% false alarms
logisticEq = @(a1,a2,a3,a4,x) (a3 + (1-a3-a4) .* (1 ./ (1 + exp(-(a2.*(x-a1))))));
logisticFT = fittype(logisticEq,'dependent','y','independent','x',...
            'coefficients',{'a1','a2','a3','a4'});

% load data and clean up for analysis
% mouse excel file with mouse id, genetic line, and virus
mouseList = readcell(fullfile(dataDir,"_mouse_list.xlsx"));
mouseID = mouseList(2:end,1);

mouse2Line = dictionary(mouseList(2:end,1),mouseList(2:end,2));
mouse2Virus = dictionary(mouseList(2:end,1),mouseList(2:end,3));
mouse2ViralExpression = dictionary(mouseList(2:end,1),mouseList(2:end,4));
mouse2HiloOrder = dictionary(mouseList(2:end,1),mouseList(2:end,5));

% get session data for each mouse
sessionTables = [];
for i = 1:length(mouseID)
    sessionTables = vertcat(sessionTables, ...
        extractSessionsOfType(fullfile(dataDir,mouseID{i}),...
        'testing_opto_dbpsych'));
end

badSessions = false(size(sessionTables));
for i = 1:length(sessionTables)
    % get rid of sessions with <50 trials
    if size(sessionTables{i},1) < minSessionLength
        badSessions(i) = true;
    % get rid of sessions with high FA rates (above threshold)
    elseif strcmp(sessionTables{i}.ContrastSwitch{1},'hilo') && falseAlarmRate(sessionTables{i}.TargetDB,sessionTables{i}.Response) > hiloFAthreshold
        badSessions(i) = true;
    elseif strcmp(sessionTables{i}.ContrastSwitch{1},'lohi') && falseAlarmRate(sessionTables{i}.TargetDB,sessionTables{i}.Response) > lohiFAthreshold
        badSessions(i) = true;
    % get rid of sessions with too low percent correct
    elseif percentCorrect(sessionTables{i}.TargetDB,sessionTables{i}.Response) < performanceThreshold
        badSessions(i) = true;
    end
end
sessionTables(badSessions) = [];

% sort sessions by time
[~,idx] = sort(cellfun(@(X) X.Date(1), sessionTables));
sessionTables = sessionTables(idx);

% add additional info about each mouse
trialTable = vertcat(sessionTables{:});
trialTable.MouseLine(:) = mouse2Line(cellstr(trialTable.MouseID(:)));
trialTable.Virus(:) = mouse2Virus(cellstr(trialTable.MouseID(:)));
trialTable.HiloOrder(:) = mouse2HiloOrder(cellstr(trialTable.MouseID(:)));

hiloTrials = strcmp(trialTable.ContrastSwitch(:),'hilo');
optoTrials = trialTable.Opto==1;

% initial parameters for fit
paramStart = [10;.5;0;0];

% run different conditions
figure;
hold on;
for cond = 1:2
    if cond==1
        currentCond = hiloTrials & ~optoTrials;
        col = [0 0 1];
        condName = 'hilo';
    else
        currentCond = ~hiloTrials & ~optoTrials;
        col = [1 0 0];
        condName = 'lohi';
    end

    % prepare data
    condTable = trialTable(currentCond,:);

    mice{cond} = unique(condTable.MouseID);
    dbLevels = unique(condTable.TargetDB);
    dbLickRate = nan(length(mice{cond}),length(dbLevels));
    dbWeights = nan(size(dbLickRate));
    thresholds = nan(length(mice{cond}),1);
    for mouse=1:length(mice{cond})
        mouseTable = condTable(strcmp(condTable.MouseID,mice{cond}(mouse)),:);

        % calculate psych curves:
        % calculate performance at each target level
        for i = 1:length(dbLevels)
            dbTrials = mouseTable.TargetDB == dbLevels(i);
            if sum(dbTrials) > 0
                dbLickRate(mouse,i) = hitRate(ones(sum(dbTrials),1), ...
                    mouseTable.Response(dbTrials));
                dbWeights(mouse,i) = sum(dbTrials);
            else
                dbLickRate(mouse,i) = 0;
                dbWeights(mouse,i) = 0;
            end
        end

        % fit psych curve to hit rate
        mdl = fit(dbLevels,dbLickRate(mouse,:)',logisticFT,...
            'Weights',dbWeights(mouse,:)','StartPoint',paramStart,...
            'Lower',[0,0,min(dbLickRate(mouse,:)),1-max(dbLickRate(mouse,:))],'Upper',[max(dbLevels),1.5,1,1]);

        thresholds(mouse) = mdl.a1;%/mdl.a2;

        xs = linspace(min(dbLevels),max(dbLevels),1000);
        plot(xs, logisticEq(mdl.a1,mdl.a2,mdl.a3,mdl.a4,xs),'Color',[col 0.5]);
    end
    contrastCondThreshold{cond} = thresholds;

    pooledDbLickRate = nan(1,length(dbLevels));
    pooledDbWeights = nan(size(pooledDbLickRate));
    for i = 1:length(dbLevels)
        dbTrials = condTable.TargetDB == dbLevels(i);
        if sum(dbTrials) > 0
            pooledDbLickRate(i) = hitRate(ones(sum(dbTrials),1), ...
                condTable.Response(dbTrials));
            pooledDbWeights(i) = sum(dbTrials);
        else
            pooledDbLickRate(i) = 0;
            pooledDbWeights(i) = 0;
        end
    end

    % fit psych curve to hit rate
    mdl = fit(dbLevels,pooledDbLickRate',logisticFT,...
        'Weights',pooledDbWeights','StartPoint',paramStart,...
        'Lower',[0,0,min(pooledDbLickRate),1-max(pooledDbLickRate)],'Upper',[max(dbLevels),1.5,1,1]);
    
    % plot pooled psych curves
    xs = linspace(min(dbLevels),max(dbLevels),1000);
    temp = pooledDbWeights > 0;
    scatter(dbLevels(temp),pooledDbLickRate(temp)',[],col,'filled');
    ax(cond) = plot(xs, logisticEq(mdl.a1,mdl.a2,mdl.a3,mdl.a4,xs),'Color',col,'LineWidth',2);

    threshold = mdl.a1;%/mdl.a2;
    plot([threshold threshold],[0 logisticEq(mdl.a1,mdl.a2,mdl.a3,mdl.a4,threshold)],...
        'Color',col,'LineStyle','--','LineWidth',2);
end
legend(ax,{'Hilo','Lohi'},'Location','southeast');
title('Response rate by target level');
ylabel('Response rate');
xlabel('Target level (dB SPL)');
xlim([0,35]);
ylim([0 1]);

% run stats
statTable(end+1).Comparison = 'No opto behavior hilo vs lohi threshold';
statTable(end).Figure = 'S7e';
statTable(end).Center = sprintf('Hilo: %f\nLohi: %f\n(Median)',...
    median(contrastCondThreshold{1}), median(contrastCondThreshold{2}));
statTable(end).Spread = sprintf('Hilo: %f\nLohi: %f\n(IQR)',...
    iqr(contrastCondThreshold{1}), iqr(contrastCondThreshold{2}));
statTable(end).N = sprintf('%d mice\n(%d hilo, %d lohi)',...
    length(unique(vertcat(mice{1},mice{2}))),length(mice{1}),length(mice{2}));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test';

[p,~,stats] = ranksum(contrastCondThreshold{1},contrastCondThreshold{2});
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(length(mice{1})+length(mice{2})));
statTable(end).P = p;


%% Retrieve offset testing trials
clearvars -except statTable dataDir

% various constants
performanceThreshold = .5; % good sessions must have >50% correct
minSessionLength = 50; % good sessions must be 50 trials or longer
hiloFAthreshold = 0.5; % good hilo sessions must have <50% false alarms
lohiFAthreshold = 0.6; % good lohi sessions must have <60% false alarms

expft = fittype('a1+exp(a2*(x-a3))','coefficients',{'a1','a2','a3'});

% load data and clean up for analysis
% mouse excel file with mouse id, genetic line, and virus
mouseList = readcell(fullfile(dataDir,"_mouse_list.xlsx"));
mouseID = mouseList(2:end,1);

mouse2Line = dictionary(mouseList(2:end,1),mouseList(2:end,2));
mouse2Virus = dictionary(mouseList(2:end,1),mouseList(2:end,3));
mouse2ViralExpression = dictionary(mouseList(2:end,1),mouseList(2:end,4));
mouse2HiloOrder = dictionary(mouseList(2:end,1),mouseList(2:end,5));

% get session data for each mouse
sessionTables = [];
for i = 1:length(mouseID)
    sessionTables = vertcat(sessionTables, ...
        extractSessionsOfType(fullfile(dataDir,mouseID{i}),...
        'offsetTesting_opto'));
end

badSessions = false(size(sessionTables));
for i = 1:length(sessionTables)
    % get rid of sessions with <50 trials
    if size(sessionTables{i},1) < minSessionLength
        badSessions(i) = true;
    % get rid of sessions with high FA rates (above threshold)
    elseif strcmp(sessionTables{i}.ContrastSwitch{1},'hilo') && falseAlarmRate(sessionTables{i}.TargetDB,sessionTables{i}.Response) > hiloFAthreshold
        badSessions(i) = true;
    elseif strcmp(sessionTables{i}.ContrastSwitch{1},'lohi') && falseAlarmRate(sessionTables{i}.TargetDB,sessionTables{i}.Response) > lohiFAthreshold
        badSessions(i) = true;
    % get rid of sessions where the mouse is missing a cannula
    elseif ~isempty(sessionTables{i}.Note{1})
        badSessions(i) = true;
    % get rid of sessions with poor performance
    elseif percentCorrect(sessionTables{i}.TargetDB,sessionTables{i}.Response) < performanceThreshold
        badSessions(i) = true;
    else
        % get rid of sessions where viral expression is bad
        temp = mouse2ViralExpression({char(sessionTables{i}.MouseID(1))}); temp = temp{1};
        if ~strcmp(temp,'bilateral')
            badSessions(i) = true;
        end
    end
end
sessionTables(badSessions) = [];

% sort sessions by time
[~,idx] = sort(cellfun(@(X) X.Date(1), sessionTables));
sessionTables = sessionTables(idx);

% add additional info about each mouse
trialTable = vertcat(sessionTables{:});
trialTable.MouseLine(:) = mouse2Line(cellstr(trialTable.MouseID(:)));
trialTable.Virus(:) = mouse2Virus(cellstr(trialTable.MouseID(:)));
trialTable.HiloOrder(:) = mouse2HiloOrder(cellstr(trialTable.MouseID(:)));

%% do the non-opsin controls differ across mouse line (hilo)?
clearvars -except statTable trialTable

sstTrials = strcmp(trialTable.MouseLine(:),'SOM');
pvTrials = strcmp(trialTable.MouseLine(:),'PV');
hiloTrials = strcmp(trialTable.ContrastSwitch(:),'hilo');
controlTrials = strcmp(trialTable.Virus(:),'control');
offsets = unique(trialTable.Offset)';

figure;
mousedPrime = {[] [];[] []};
for mouseLine = 1:2
    if mouseLine==1
        currentCond = hiloTrials & sstTrials & controlTrials;
        col = [1 0 1];
        condName = 'SST';
    else
        currentCond = hiloTrials & pvTrials & controlTrials;
        col = [0 1 0];
        condName = 'PV';
    end

    % prepare data
    condTable = trialTable(currentCond,:);
    optoTrials = condTable.Opto==1;

    % divide data by offset
    dbLevels = unique(condTable.TargetLevel)';

    % fit psych curves
    optoCond = {'No opto','Opto'};

    % calculate d prime and plot
    for optoLevel = 0:1
        if optoLevel==0
            currentTable = condTable(~optoTrials,:);
        else
            currentTable = condTable(optoTrials,:);
        end

        % fit by mouse, save d prime
        mice = unique(condTable.MouseID);
        mousedPrime{optoLevel+1,mouseLine} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mousedbLickRate = nan(length(offsets),length(dbLevels),length(mice));
        mousedbWeights = nan(size(mousedbLickRate));
        for mouse = 1:length(mice)
            mouseTrials = strcmp(currentTable.MouseID,mice(mouse));
            for i = 1:length(offsets)
                offsetTrials = currentTable.Offset == offsets(i) & mouseTrials;

                % calculate performance at each target level
                for j = 1:length(dbLevels)
                    dbTrials = (currentTable.TargetLevel == dbLevels(j)) & offsetTrials;
                    mousedbLickRate(i,j,mouse) = hitRate(ones(sum(dbTrials),1), ...
                        currentTable.Response(dbTrials));
                    mousedbWeights(i,j,mouse) = sum(dbTrials);

                    % calculate d-prime of threshold/ceiling trials
                    if j>1
                        hits = mousedbLickRate(i,j,mouse)*mousedbWeights(i,j,mouse);
                        targetTrials = mousedbWeights(i,j,mouse);
                        falseAlarms = mousedbLickRate(i,1,mouse)*mousedbWeights(i,1,mouse);
                        noTargetTrials = mousedbWeights(i,1,mouse);
                        mousedPrime{optoLevel+1,mouseLine}(mouse,i,j-1) = ...
                            dPrime(hits,targetTrials,falseAlarms,noTargetTrials);
                    end
                end
            end
        end
        for dbLevel = 1:2
            dPrimeAxis((3*(dbLevel-1))+mouseLine) = subplot(2,3,(3*(dbLevel-1))+mouseLine);
            if optoLevel==0
                plotColor = [0 0 0];
            else
                plotColor = col;
            end
            mouseWeights = squeeze(sum(mousedbWeights,[1 2]));
            hold on;
            scatter(offsets,mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Performance by target time (%s)',condName));
            ylabel('D-Prime');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                dPrimeAxis(3*dbLevel) = subplot(2,3,3*dbLevel);
                optoChange = mousedPrime{2,mouseLine}(:,:,dbLevel) - mousedPrime{1,mouseLine}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in performance during opto');
                ylabel('Δ D-Prime');
                xlabel('Target time (s)');
                xlim([0 1]);
            end
        end
    end
end

subplot(2,3,3);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,3,6);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(dPrimeAxis([3 6]),'y');
linkaxes(dPrimeAxis([1:2 4:5]),'y');




% rank-sum test comparing how opto affects total adaptation in pv-cre and sst-cre control virus injected mice
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);

figure; hold on;
plot([ones(size(dPrimeAdaptation{1,1})) 2*ones(size(dPrimeAdaptation{1,1}))]',[dPrimeAdaptation{1,1} dPrimeAdaptation{2,1}]','Marker','o','Color','magenta','MarkerFaceColor','magenta');
plot([ones(size(dPrimeAdaptation{1,2})) 2*ones(size(dPrimeAdaptation{1,2}))]',[dPrimeAdaptation{1,2} dPrimeAdaptation{2,2}]','Marker','o','Color','green','MarkerFaceColor','green');
hold off;
legend({'SST','PV'});
xticks([1 2]); xticklabels({'LED off','LED on'});
ylabel('delta d prime');

dPrimeAdaptationChange = cellfun(@(off,on) on-off,...
    dPrimeAdaptation(1,:),dPrimeAdaptation(2,:),'UniformOutput',false);

% SST vs PV opto effect:
statTable(end+1).Comparison = 'Control PV vs control SST delta hilo d-prime adaptation (LED on - off)';
statTable(end).Figure = 'S8c';
statTable(end).Center = sprintf('SST: %f\nPV: %f\n(Median)',...
    median(dPrimeAdaptationChange{1}), median(dPrimeAdaptationChange{2}));
statTable(end).Spread = sprintf('SST: %f\nPV: %f\n(IQR)',...
    iqr(dPrimeAdaptationChange{1}), iqr(dPrimeAdaptationChange{2}));
statTable(end).N = sprintf('%d SST mice, %d PV mice',...
    numel(dPrimeAdaptationChange{1}),numel(dPrimeAdaptationChange{2}));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test (FDR corrected for multiple comparisons)';

[p,~,stats] = ranksum(dPrimeAdaptationChange{1},dPrimeAdaptationChange{2},'method','approximate');

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2})));
statTable(end).P = 2*p; % corrected for multiple comparisons


% does opto have an effect at all?
statTable(end+1).Comparison = 'Pooled PV & SST control mice delta hilo adaptation (LED on - off)';
statTable(end).Figure = 'S8c';
statTable(end).Center = sprintf('%f (Median)',...
    median([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}]));
statTable(end).Spread = sprintf('%f (IQR)',...
    iqr([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}]));
statTable(end).N = sprintf('%d mice',...
    numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2}));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}],0,'method','approximate');

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2})));
statTable(end).P = 2*p; % corrected for multiple comparisons

% results: opto has no effect on d-prime of control mice,
% and there's no difference in opto effects on pv vs sst control mice

% for future analysis, pool all control lines

%% do the non-opsin controls differ across mouse line (lohi)?
clearvars -except statTable trialTable

sstTrials = strcmp(trialTable.MouseLine(:),'SOM');
pvTrials = strcmp(trialTable.MouseLine(:),'PV');
lohiTrials = strcmp(trialTable.ContrastSwitch(:),'lohi');
controlTrials = strcmp(trialTable.Virus(:),'control');
offsets = unique(trialTable.Offset)';

figure;
mousedPrime = {[] [];[] []};
for mouseLine = 1:2
    if mouseLine==1
        currentCond = lohiTrials & sstTrials & controlTrials;
        col = [1 0 1];
        condName = 'SST';
    else
        currentCond = lohiTrials & pvTrials & controlTrials;
        col = [0 1 0];
        condName = 'PV';
    end

    % prepare data
    condTable = trialTable(currentCond,:);
    optoTrials = condTable.Opto==1;

    % divide data by offset
    dbLevels = unique(condTable.TargetLevel)';

    % fit psych curves
    optoCond = {'No opto','Opto'};

    % calculate d prime and plot
    for optoLevel = 0:1
        if optoLevel==0
            currentTable = condTable(~optoTrials,:);
        else
            currentTable = condTable(optoTrials,:);
        end

        % fit by mouse, save d prime
        mice = unique(condTable.MouseID);
        mousedPrime{optoLevel+1,mouseLine} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mousedbLickRate = nan(length(offsets),length(dbLevels),length(mice));
        mousedbWeights = nan(size(mousedbLickRate));
        for mouse = 1:length(mice)
            mouseTrials = strcmp(currentTable.MouseID,mice(mouse));
            for i = 1:length(offsets)
                offsetTrials = currentTable.Offset == offsets(i) & mouseTrials;

                % calculate performance at each target level
                for j = 1:length(dbLevels)
                    dbTrials = (currentTable.TargetLevel == dbLevels(j)) & offsetTrials;
                    mousedbLickRate(i,j,mouse) = hitRate(ones(sum(dbTrials),1), ...
                        currentTable.Response(dbTrials));
                    mousedbWeights(i,j,mouse) = sum(dbTrials);

                    % calculate d-prime of threshold/ceiling trials
                    if j>1
                        hits = mousedbLickRate(i,j,mouse)*mousedbWeights(i,j,mouse);
                        targetTrials = mousedbWeights(i,j,mouse);
                        falseAlarms = mousedbLickRate(i,1,mouse)*mousedbWeights(i,1,mouse);
                        noTargetTrials = mousedbWeights(i,1,mouse);
                        mousedPrime{optoLevel+1,mouseLine}(mouse,i,j-1) = ...
                            dPrime(hits,targetTrials,falseAlarms,noTargetTrials);
                    end
                end
            end
        end
        for dbLevel = 1:2
            dPrimeAxis((3*(dbLevel-1))+mouseLine) = subplot(2,3,(3*(dbLevel-1))+mouseLine);
            if optoLevel==0
                plotColor = [0 0 0];
            else
                plotColor = col;
            end
            mouseWeights = squeeze(sum(mousedbWeights,[1 2]));
            hold on;
            scatter(offsets,mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mousedPrime{optoLevel+1,mouseLine}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Performance by target time (%s)',condName));
            ylabel('D-Prime');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                dPrimeAxis(3*dbLevel) = subplot(2,3,3*dbLevel);
                optoChange = mousedPrime{2,mouseLine}(:,:,dbLevel) - mousedPrime{1,mouseLine}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in performance during opto');
                ylabel('Δ D-Prime');
                xlabel('Target time (s)');
                xlim([0 1]);
            end
        end
    end
end

subplot(2,3,3);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,3,6);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(dPrimeAxis([3 6]),'y');
linkaxes(dPrimeAxis([1:2 4:5]),'y');




% rank-sum test comparing how opto affects total adaptation in pv-cre and sst-cre control virus injected mice
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);

figure; hold on;
plot([ones(size(dPrimeAdaptation{1,1})) 2*ones(size(dPrimeAdaptation{1,1}))]',[dPrimeAdaptation{1,1} dPrimeAdaptation{2,1}]','Marker','o','Color','magenta','MarkerFaceColor','magenta');
plot([ones(size(dPrimeAdaptation{1,2})) 2*ones(size(dPrimeAdaptation{1,2}))]',[dPrimeAdaptation{1,2} dPrimeAdaptation{2,2}]','Marker','o','Color','green','MarkerFaceColor','green');
hold off;
legend({'SST','PV'});
xticks([1 2]); xticklabels({'LED off','LED on'});
ylabel('delta d prime');

dPrimeAdaptationChange = cellfun(@(off,on) on-off,...
    dPrimeAdaptation(1,:),dPrimeAdaptation(2,:),'UniformOutput',false);

% SST vs PV opto effect:
statTable(end+1).Comparison = 'Control PV vs control SST delta lohi d-prime adaptation (LED on - off)';
statTable(end).Figure = 'S8f';
statTable(end).Center = sprintf('SST: %f\nPV: %f\n(Median)',...
    median(dPrimeAdaptationChange{1}), median(dPrimeAdaptationChange{2}));
statTable(end).Spread = sprintf('SST: %f\nPV: %f\n(IQR)',...
    iqr(dPrimeAdaptationChange{1}), iqr(dPrimeAdaptationChange{2}));
statTable(end).N = sprintf('%d SST mice, %d PV mice',...
    numel(dPrimeAdaptationChange{1}),numel(dPrimeAdaptationChange{2}));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test (FDR corrected for multiple comparisons)';

[p,~,stats] = ranksum(dPrimeAdaptationChange{1},dPrimeAdaptationChange{2},'method','approximate');

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2})));
statTable(end).P = 2*p; % corrected for multiple comparisons


% does opto have an effect at all?
statTable(end+1).Comparison = 'Pooled PV & SST control mice delta lohi adaptation (LED on - off)';
statTable(end).Figure = 'S8f';
statTable(end).Center = sprintf('%f (Median)',...
    median([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}]));
statTable(end).Spread = sprintf('%f (IQR)',...
    iqr([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}]));
statTable(end).N = sprintf('%d mice',...
    numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2}));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank([dPrimeAdaptationChange{1};dPrimeAdaptationChange{2}],0,'method','approximate');

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dPrimeAdaptationChange{1})+numel(dPrimeAdaptationChange{2})));
statTable(end).P = 2*p; % corrected for multiple comparisons

% results: opto has no effect on d-prime of control mice,
% and there's no difference in opto effects on pv vs sst control mice

% for future analysis, pool all control lines




%% Analyze offset testing (threshold trials hilo)
sstTrials = strcmp(trialTable.MouseLine(:),'SOM');
pvTrials = strcmp(trialTable.MouseLine(:),'PV');
hiloTrials = strcmp(trialTable.ContrastSwitch(:),'hilo');
experimentalTrials = strcmp(trialTable.Virus(:),'GtACR1');
offsets = unique(trialTable.Offset)';

% use big GLM to look at target timing
temp = trialTable(1,:); temp(1,:) = [];
for condition = 1:3
    if condition==1
        currentCond = hiloTrials & sstTrials & experimentalTrials;
        col = [1 0 1];
        condName = 'SST';
    elseif condition==2
        currentCond = hiloTrials & pvTrials & experimentalTrials;
        col = [0 1 0];
        condName = 'PV';
    else
        currentCond = hiloTrials & (sstTrials | pvTrials) & ~experimentalTrials;
        col = [0 1 1];
        condName = 'Control';
    end

    % prepare data
    temp = vertcat(temp,trialTable(currentCond,:));
end

glmTable = temp(:,["Response" "TargetLevel" "Opto" "Offset" "MouseLine" "Virus"]);
glmTable{:,"Offset"} = log(temp{:,"Offset"});

mdl = fitglm(glmTable,'Response ~ TargetLevel + Opto + Offset + Opto:MouseLine:Virus + Opto:Offset:MouseLine:Virus','Distribution','binomial');
% Opto:Offset:MouseLine:Virus is significant,
% meaning that opto affects perceptual sensitivity differently at different timepoints
% and differently based on mouse line

statTable(end+1).Comparison = ['Binomial generalized linear model for LED effects on hilo response rate: ' ...
    'Response ~ TargetLevel + Opto + Offset + Opto:MouseLine:Virus + Opto:Offset:MouseLine:Virus'];
statTable(end).Figure = '4g';
intercept = [mdl.Coefficients{"(Intercept)","Estimate"},mdl.Coefficients{"(Intercept)","SE"},...
    mdl.DFE,mdl.Coefficients{"(Intercept)","tStat"},mdl.Coefficients{"(Intercept)","pValue"}];
targetLevel = [mdl.Coefficients{"TargetLevel","Estimate"},mdl.Coefficients{"TargetLevel","SE"},mdl.DFE,...
    mdl.Coefficients{"TargetLevel","tStat"},mdl.Coefficients{"TargetLevel","pValue"}];
opto = [mdl.Coefficients{"Opto","Estimate"},mdl.Coefficients{"Opto","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto","tStat"},mdl.Coefficients{"Opto","pValue"}];
offset = [mdl.Coefficients{"Offset","Estimate"},mdl.Coefficients{"Offset","SE"},mdl.DFE,...
    mdl.Coefficients{"Offset","tStat"},mdl.Coefficients{"Offset","pValue"}];
optoPVcontrol = [mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","Estimate"},...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","tStat"},...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","pValue"}];
optoOffsetPVcontrol = [mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","Estimate"},...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","tStat"},...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","pValue"}];

statTable(end).Center = sprintf(['Model Coefficients\nEstimate ± standard error\ntstat(df), p-value]\n\n' ...
    'Intercept: %f±%f\nt(%d) = %f, p = %f\n\nTarget level: %f±%f\nt(%d) = %f, p = %f\n\nLED on: %f±%f\nt(%d) = %f, p = %f\n\n' ...
    'Target time: %f±%f\nt(%d) = %f, p = %f\n\nLED:Mouse line:Virus: %f±%f\nt(%d) = %f, p = %f\n\n' ...
    'LED:Target time:Mouse line:Virus: %f±%f\nt(%d) = %f, p = %f'], ...
    intercept(:),targetLevel(:),opto(:),offset(:),optoPVcontrol(:),optoOffsetPVcontrol(:));

statTable(end).N = sprintf('%d trials', size(glmTable,1));
statTable(end).Test = 'Likelihood ratio test against constant model';

[p,F] = coefTest(mdl);

statTable(end).Statistic = sprintf('F = %f',F);
statTable(end).EffectSize = '';
statTable(end).P = p;



% plot performance metrics for each condition
figure;
n = gcf().Number;
mousedPrime = {[] [] [];[] [] []};
mouseCriterion = mousedPrime;
mouseLickRate = mousedPrime;

for condition = 1:3
    if condition==1
        currentCond = hiloTrials & sstTrials & experimentalTrials;
        col = [1 0 1];
        condName = 'SST';
    elseif condition==2
        currentCond = hiloTrials & pvTrials & experimentalTrials;
        col = [0 1 0];
        condName = 'PV';
    else
        currentCond = hiloTrials & (sstTrials | pvTrials) & ~experimentalTrials;
        col = [0 1 1];
        condName = 'Control';
    end

    % prepare data
    condTable = trialTable(currentCond,:);

    % divide data by condition
    dbLevels = unique(condTable.TargetLevel)';
    optoTrials = condTable.Opto==1;

    % calculate d-prime and plot
    for optoLevel = 0:1
        if optoLevel==0
            currentTable = condTable(~optoTrials,:);
        else
            currentTable = condTable(optoTrials,:);
        end

        % fit by mouse, save d-prime
        mice = unique(condTable.MouseID);
        mousedPrime{optoLevel+1,condition} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mouseCriterion{optoLevel+1,condition} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mousedbLickRate = nan(length(offsets),length(dbLevels),length(mice));
        mousedbWeights = nan(size(mousedbLickRate));
        for mouse = 1:length(mice)
            mouseTrials = strcmp(currentTable.MouseID,mice(mouse));
            for i = 1:length(offsets)
                offsetTrials = currentTable.Offset == offsets(i) & mouseTrials;

                % calculate performance at each target level
                for j = 1:length(dbLevels)
                    dbTrials = (currentTable.TargetLevel == dbLevels(j)) & offsetTrials;
                    mousedbLickRate(i,j,mouse) = hitRate(ones(sum(dbTrials),1), ...
                        currentTable.Response(dbTrials));
                    mousedbWeights(i,j,mouse) = sum(dbTrials);

                    % calculate d-prime of threshold/ceiling trials
                    if j>1
                        hits = mousedbLickRate(i,j,mouse)*mousedbWeights(i,j,mouse);
                        targetTrials = mousedbWeights(i,j,mouse);
                        falseAlarms = mousedbLickRate(i,1,mouse)*mousedbWeights(i,1,mouse);
                        noTargetTrials = mousedbWeights(i,1,mouse);
                        [mousedPrime{optoLevel+1,condition}(mouse,i,j-1) mouseCriterion{optoLevel+1,condition}(mouse,i,j-1)] = ...
                            dPrime(hits,targetTrials,falseAlarms,noTargetTrials);
                    end
                end
            end
        end
        mouseLickRate{optoLevel+1,condition} = mousedbLickRate;

        for dbLevel = 1:2
            % plot d prime
            figure(n);
            dPrimeAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            if optoLevel==0
                plotColor = [0 0 0];
            else
                plotColor = col;
            end
            mouseWeights = squeeze(sum(mousedbWeights,[1 2]));
            hold on;
            scatter(offsets,mousedPrime{optoLevel+1,condition}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mousedPrime{optoLevel+1,condition}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mousedPrime{optoLevel+1,condition}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Performance by target time (%s)',condName));
            ylabel('D-Prime');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                dPrimeAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = mousedPrime{2,condition}(:,:,dbLevel) - mousedPrime{1,condition}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in performance during opto');
                ylabel('Δ D-Prime');
                xlabel('Target time (s)');
                xlim([0 1]);
            end

            % plot criterion
            figure(n+1);
            criterionAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            hold on;
            scatter(offsets,mouseCriterion{optoLevel+1,condition}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mouseCriterion{optoLevel+1,condition}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mouseCriterion{optoLevel+1,condition}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Criterion by target time (%s)',condName));
            ylabel('Criterion');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                criterionAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = mouseCriterion{2,condition}(:,:,dbLevel) - mouseCriterion{1,condition}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in criterion during opto');
                ylabel('Δ Criterion');
                xlabel('Target time (s)');
                xlim([0 1]);
            end

            % plot hit rate
            figure(n+2);
            hrAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            hold on;
            dbLR = squeeze(mouseLickRate{optoLevel+1,condition}(:,dbLevel+1,:))';
            scatter(offsets,dbLR',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(dbLR,1,Weights=mouseWeights),...
                std(dbLR,mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Hit rate by target time (%s)',condName));
            ylabel('Hit rate');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                hrAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = squeeze(mouseLickRate{2,condition}(:,dbLevel+1,:))' - squeeze(mouseLickRate{1,condition}(:,dbLevel+1,:))';
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in hit rate during opto');
                ylabel('Δ Hit rate');
                xlabel('Target time (s)');
                xlim([0 1]);
            end
        end
        % plot false alarm rate
        figure(n+3);
        faAxis(condition) = subplot(1,4,condition);
        hold on;
        dbLR = squeeze(mouseLickRate{optoLevel+1,condition}(:,1,:))';
        scatter(offsets,dbLR',10,plotColor,'Filled')
        % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
        patchErrorbar(offsets,mean(dbLR,1,Weights=mouseWeights),...
            std(dbLR,mouseWeights,1),plotColor,0.2,'LineWidth',2);
        hold off;
        title(sprintf('FA rate by target time (%s)',condName));
        ylabel('FA rate');
        xlabel('Target time (s)');
        xlim([0 1]);
        ylim([0 1]);

        if optoLevel==1
            subplot(1,4,4);
            optoChange = squeeze(mouseLickRate{2,condition}(:,1,:))' - squeeze(mouseLickRate{1,condition}(:,1,:))';
            hold on;
            scatter(offsets,optoChange',10,col,'Filled')
            patchErrorbar(offsets,mean(optoChange,1),...
                std(optoChange,[],1),col,0.2,'LineWidth',2);
            hold off;
            title('Change in FA rate during opto');
            ylabel('Δ FA rate');
            xlabel('Target time (s)');
            xlim([0 1]);
        end
    end
end
figure(n);
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(dPrimeAxis([4 8]),'y');
linkaxes(dPrimeAxis([1:3 5:7]),'y');

figure(n+1)
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(criterionAxis([4 8]),'y');
linkaxes(criterionAxis([1:3 5:7]),'y');

figure(n+2)
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(hrAxis([4 8]),'y');
linkaxes(hrAxis([1:3 5:7]),'y');

figure(n+3)
subplot(1,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(faAxis(1:3),'y');






% one way anova comparing total d-prime change in opto/no opto across mouse lines
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);
dPrimeAdaptationChange = cellfun(@(off,on) on-off,...
    dPrimeAdaptation(1,:),dPrimeAdaptation(2,:),'UniformOutput',false);
experimentalCondition = cellfun(@(X,cond) repmat(cond,size(X)),...
    dPrimeAdaptationChange,{"SST" "PV" "Control"},'UniformOutput',false);


% first, is there significant adaptation between first & last target in LED off?
statTable(end+1).Comparison = 'Change in performance between first and last targets in LED off (hilo)';
statTable(end).Figure = '4h';
statTable(end).Center = sprintf('%f (Median)',...
    median(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Spread = sprintf('%f (IQR)',...
    iqr(vertcat(dPrimeAdaptation{1,:})));
statTable(end).N = sprintf('%d mice',...
    numel(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test';

[p,~,stats] = signrank(vertcat(dPrimeAdaptation{1,:}));

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(vertcat(dPrimeAdaptation{1,:}))));
statTable(end).P = p;
% yes, there is
hiloTotalAdaptation = vertcat(dPrimeAdaptation{1,:});

% does opto affect total adaptation in some mouse lines but not others?
dPrimeAdaptationChange = vertcat(dPrimeAdaptationChange{:});
experimentalCondition = vertcat(experimentalCondition{:});
aov = anova(experimentalCondition(:),dPrimeAdaptationChange(:));

statTable(end+1).Comparison = 'One-way ANOVA comparing how LED changes total hilo d-prime adaptation in different mouse lines (FDR corrected for multiple comparisons)';
statTable(end).Figure = '4h';
statTable(end).Center = sprintf('N/A');
statTable(end).Spread = sprintf('N/A');
statTable(end).N = sprintf('%d SST mice\n%d PV mice\n%d Control mice',...
    sum(strcmp(experimentalCondition(:),"SST")),...
    sum(strcmp(experimentalCondition(:),"PV")),...
    sum(strcmp(experimentalCondition(:),"Control")));
statTable(end).Test = 'One-way ANOVA';
statTable(end).Statistic = sprintf('F(2) = %f',aov.stats{1,'F'});
statTable(end).EffectSize = sprintf('r2 = %f',aov.Metrics.AdjustedRSquared);
statTable(end).P = 3*aov.stats{1,'pValue'};

% for posthoc tests:
c = multcompare(aov);

statTable(end+1).Comparison = 'Multiple comparison test for hilo ANOVA';
statTable(end).Figure = '4h';
statTable(end).Center = sprintf('SST vs PV: %f\nSST vs Control: %f\nPV vs Control: %f\n(Mean difference)',c{1,3},c{2,3},c{3,3});
statTable(end).Spread = sprintf('SST vs PV: %f\nSST vs Control: %f\nPV vs Control: %f\n(Lower bound, upper bound)',...
    c{1,4},c{1,5},c{2,4},c{2,5},c{3,4},c{3,5});
statTable(end).N = sprintf('%d SST mice\n%d PV mice\n%d Control mice',...
    sum(strcmp(experimentalCondition(:),"SST")),...
    sum(strcmp(experimentalCondition(:),"PV")),...
    sum(strcmp(experimentalCondition(:),"Control")));
statTable(end).Test = 'Multiple comparison test';
statTable(end).Statistic = sprintf('N/A');
statTable(end).EffectSize = sprintf('N/A');
statTable(end).P = c{1:3,6};


% what are the specific changes in total adaptation?
statTable(end+1).Comparison = 'LED effects on total behavioral adaptation in hilo';
statTable(end).Figure = '4h';
statTable(end).Center = sprintf(['SST LED off: %f\nSST LED on: %f\nSST difference: %f\n' ...
    'PV LED off: %f\nPV LED on: %f\nPV difference: %f\n' ...
    'Control LED off: %f\nControl LED on: %f\nControl difference: %f\n(Median)'],...
    median(dPrimeAdaptation{1,1}),median(dPrimeAdaptation{2,1}),median(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1}),...
    median(dPrimeAdaptation{1,2}),median(dPrimeAdaptation{2,2}),median(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2}),...
    median(dPrimeAdaptation{1,3}),median(dPrimeAdaptation{2,3}),median(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3}));
statTable(end).Spread = sprintf(['SST LED off: %f\nSST LED on: %f\nSST difference: %f\n' ...
    'PV LED off: %f\nPV LED on: %f\nPV difference: %f\n' ...
    'Control LED off: %f\nControl LED on: %f\nControl difference: %f\n(IQR)'],...
    iqr(dPrimeAdaptation{1,1}),iqr(dPrimeAdaptation{2,1}),iqr(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1}),...
    iqr(dPrimeAdaptation{1,2}),iqr(dPrimeAdaptation{2,2}),iqr(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2}),...
    iqr(dPrimeAdaptation{1,3}),iqr(dPrimeAdaptation{2,3}),iqr(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3}));
statTable(end).N = sprintf('SST: %d mice\nPV: %d mice\nControl: %d mice',...
    numel(dPrimeAdaptation{1,1}),numel(dPrimeAdaptation{1,2}),numel(dPrimeAdaptation{1,3}));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p1,~,stats1] = signrank(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1});
[p2,~,stats2] = signrank(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2});
[p3,~,stats3] = signrank(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3});

statTable(end).Statistic = sprintf('SST: rank = %f\nPV: rank = %f\nControl: rank = %f',...
    stats1.signedrank,stats2.signedrank,stats3.signedrank);
statTable(end).EffectSize = 'N/A';
statTable(end).P = 3*[p1 p2 p3]; % corrected for multiple comparisons




% what drives decrease in total change during SST suppression?
% first target:
offsetDP1 = cellfun(@(X) X(:,1,1),mousedPrime(:,1),'UniformOutput',false);
offsetDPChange = offsetDP1{2}-offsetDP1{1};
[p1,~,stats1] = signrank(offsetDPChange);

% last target:
offsetDP2 = cellfun(@(X) X(:,5,1),mousedPrime(:,1),'UniformOutput',false);
offsetDPChange = offsetDP2{2}-offsetDP2{1};
[p2,~,stats2] = signrank(offsetDPChange);


% what are the specific changes in total adaptation?
statTable(end+1).Comparison = 'SST inhibition effects on performance on first and last targets';
statTable(end).Figure = '4g';
statTable(end).Center = sprintf(['Target 1 LED off: %f\nTarget 1 LED on: %f\nTarget 1 difference: %f\n' ...
    'Target 5 LED off: %f\nTarget 5 LED on: %f\nTarget 5 difference: %f\n(Median)'],...
    median(offsetDP1{1}),median(offsetDP1{2}),median(offsetDP1{2}-offsetDP1{1}),...
    median(offsetDP2{1}),median(offsetDP2{2}),median(offsetDP2{2}-offsetDP2{1}));
statTable(end).Spread = sprintf(['Target 1 LED off: %f\nTarget 1 LED on: %f\nTarget 1 difference: %f\n' ...
    'Target 5 LED off: %f\nTarget 5 LED on: %f\nTarget 5 difference: %f\n(IQR)'],...
    iqr(offsetDP1{1}),iqr(offsetDP1{2}),iqr(offsetDP1{2}-offsetDP1{1}),...
    iqr(offsetDP2{1}),iqr(offsetDP2{2}),iqr(offsetDP2{2}-offsetDP2{1}));
statTable(end).N = sprintf('%d mice',numel(offsetDP1{1}));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';
statTable(end).Statistic = sprintf('Target 1: rank = %f\nTarget 5: rank = %f',...
    stats1.signedrank,stats2.signedrank);
statTable(end).EffectSize = 'N/A';
statTable(end).P = 3*[p1 p2]; % corrected for multiple comparisons


% opto effects on total adaptation
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);

figure; hold on;
plot([ones(size(dPrimeAdaptation{1,1})) 2*ones(size(dPrimeAdaptation{1,1}))]',[dPrimeAdaptation{1,1} dPrimeAdaptation{2,1}]','Marker','o','Color','magenta','MarkerFaceColor','magenta');
plot([3*ones(size(dPrimeAdaptation{1,2})) 4*ones(size(dPrimeAdaptation{1,2}))]',[dPrimeAdaptation{1,2} dPrimeAdaptation{2,2}]','Marker','o','Color','green','MarkerFaceColor','green');
plot([5*ones(size(dPrimeAdaptation{1,3})) 6*ones(size(dPrimeAdaptation{1,3}))]',[dPrimeAdaptation{1,3} dPrimeAdaptation{2,3}]','Marker','o','Color',[0 0 0],'MarkerFaceColor',[0 0 0]);
hold off;
legend({'SST','PV','No opsin control'});
xticks(1:6); xticklabels({'LED off','LED on','LED off','LED on','LED off','LED on'});
ylabel('delta d prime');


% how much does false alarm rate or hit rate contribute to d prime?
% calculate regular d prime, d prime using constant hit rate, and using constant fa rate
truedPrime = cellfun(@(X) norminv(X(:,2,:)) - norminv(X(:,1,:)),mouseLickRate,'UniformOutput',false);
hrdPrime = cellfun(@(X) norminv(X(:,2,:)) - norminv(mean(X(:,1,:),'all')),mouseLickRate,'UniformOutput',false);
fadPrime = cellfun(@(X) norminv(mean(X(:,2,:),'all')) - norminv(X(:,1,:)),mouseLickRate,'UniformOutput',false);

truedPrime = cat(3,truedPrime{:}); truedPrime = truedPrime(:);
hrdPrime = cat(3,hrdPrime{:}); hrdPrime = hrdPrime(:);
fadPrime = cat(3,fadPrime{:}); fadPrime = fadPrime(:);

figure;
mdl1 = fitlm(truedPrime,hrdPrime);
subplot(1,2,1); hold on; plot(mdl1); scatter(truedPrime,hrdPrime,'filled');
xlabel('True d prime'); ylabel('d prime with constant false alarm rate'); title('hit rate contribution to d prime');

mdl2 = fitlm(truedPrime,fadPrime);
subplot(1,2,2); hold on; plot(mdl2); scatter(truedPrime,fadPrime,'filled');
xlabel('True d prime'); ylabel('d prime with constant hit rate'); title('false alarm rate contribution to d prime');

% stat table
statTable(end+1).Comparison = 'Variance in d-prime explained by hit rate vs false alarm rate during hilo';
statTable(end).Figure = 'S10a-b';
statTable(end).Center = sprintf(['Hit rate intercept: estimate: %f SE: %f Hit rate slope: estimate: %f SE: %f\n' ...
    'False alarm rate intercept: estimate: %f SE: %f False alarm rate slope: estimate: %f SE: %f'], ...
    mdl1.Coefficients{"(Intercept)","Estimate"},mdl1.Coefficients{"(Intercept)","SE"}, ...
    mdl1.Coefficients{"x1","Estimate"},mdl1.Coefficients{"x1","SE"}, ...
    mdl2.Coefficients{"(Intercept)","Estimate"},mdl2.Coefficients{"(Intercept)","SE"}, ...
    mdl2.Coefficients{"x1","Estimate"},mdl2.Coefficients{"x1","SE"});
statTable(end).N = sprintf('%d samples', numel(truedPrime));
statTable(end).Test = 'Likelihood ratio test against constant model';
statTable(end).Statistic = sprintf('Hit rate: F = %f\nFalse alarm rate: F = %f', ...
    mdl1.ModelFitVsNullModel.Fstat,mdl2.ModelFitVsNullModel.Fstat);
statTable(end).EffectSize = sprintf('Hit rate: r-squared = %f\nFalse alarm rate: r-squared = %f', ...
    mdl1.Rsquared.Adjusted,mdl2.Rsquared.Adjusted);
statTable(end).P = sprintf('Hit rate: p = %f\nFalse alarm rate: p = %f', ...
    mdl1.ModelFitVsNullModel.Pvalue,mdl2.ModelFitVsNullModel.Pvalue);



%% Analyze offset testing (threshold trials lohi)
sstTrials = strcmp(trialTable.MouseLine(:),'SOM');
pvTrials = strcmp(trialTable.MouseLine(:),'PV');
lohiTrials = strcmp(trialTable.ContrastSwitch(:),'lohi');
experimentalTrials = strcmp(trialTable.Virus(:),'GtACR1');
offsets = unique(trialTable.Offset)';

% use big GLM to look at target timing
temp = trialTable(1,:); temp(1,:) = [];
for condition = 1:3
    if condition==1
        currentCond = lohiTrials & sstTrials & experimentalTrials;
        col = [1 0 1];
        condName = 'SST';
    elseif condition==2
        currentCond = lohiTrials & pvTrials & experimentalTrials;
        col = [0 1 0];
        condName = 'PV';
    else
        currentCond = lohiTrials & (sstTrials | pvTrials) & ~experimentalTrials;
        col = [0 1 1];
        condName = 'Control';
    end

    % prepare data
    temp = vertcat(temp,trialTable(currentCond,:));
end

glmTable = temp(:,["Response" "TargetLevel" "Opto" "Offset" "MouseLine" "Virus"]);
glmTable{:,"Offset"} = log(temp{:,"Offset"});

mdl = fitglm(glmTable,'Response ~ TargetLevel + Opto + Offset + Opto:MouseLine:Virus + Opto:Offset:MouseLine:Virus','Distribution','binomial');
% Nothing but offset and target level is significant


statTable(end+1).Comparison = ['Binomial generalized linear model for LED effects on lohi response rate: ' ...
    'Response ~ TargetLevel + Opto + Offset + Opto:MouseLine:Virus + Opto:Offset:MouseLine:Virus'];
statTable(end).Figure = 'S9a';
intercept = [mdl.Coefficients{"(Intercept)","Estimate"},mdl.Coefficients{"(Intercept)","SE"},...
    mdl.DFE,mdl.Coefficients{"(Intercept)","tStat"},mdl.Coefficients{"(Intercept)","pValue"}];
targetLevel = [mdl.Coefficients{"TargetLevel","Estimate"},mdl.Coefficients{"TargetLevel","SE"},mdl.DFE,...
    mdl.Coefficients{"TargetLevel","tStat"},mdl.Coefficients{"TargetLevel","pValue"}];
opto = [mdl.Coefficients{"Opto","Estimate"},mdl.Coefficients{"Opto","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto","tStat"},mdl.Coefficients{"Opto","pValue"}];
offset = [mdl.Coefficients{"Offset","Estimate"},mdl.Coefficients{"Offset","SE"},mdl.DFE,...
    mdl.Coefficients{"Offset","tStat"},mdl.Coefficients{"Offset","pValue"}];
optoPVcontrol = [mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","Estimate"},...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","tStat"},...
    mdl.Coefficients{"Opto:MouseLine_PV:Virus_control","pValue"}];
optoOffsetPVcontrol = [mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","Estimate"},...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","SE"},mdl.DFE,...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","tStat"},...
    mdl.Coefficients{"Opto:Offset:MouseLine_PV:Virus_control","pValue"}];

statTable(end).Center = sprintf(['Model Coefficients\nEstimate ± standard error\ntstat(df), p-value]\n\n' ...
    'Intercept: %f±%f\nt(%d) = %f, p = %f\n\nTarget level: %f±%f\nt(%d) = %f, p = %f\n\nLED on: %f±%f\nt(%d) = %f, p = %f\n\n' ...
    'Target time: %f±%f\nt(%d) = %f, p = %f\n\nLED:Mouse line:Virus: %f±%f\nt(%d) = %f, p = %f\n\n' ...
    'LED:Target time:Mouse line:Virus: %f±%f\nt(%d) = %f, p = %f'], ...
    intercept(:),targetLevel(:),opto(:),offset(:),optoPVcontrol(:),optoOffsetPVcontrol(:));

statTable(end).N = sprintf('%d trials', size(glmTable,1));
statTable(end).Test = 'Likelihood ratio test against constant model';

[p,F] = coefTest(mdl);

statTable(end).Statistic = sprintf('F = %f',F);
statTable(end).EffectSize = '';
statTable(end).P = p;


% plot performance metrics for each condition
figure;
n = gcf().Number;
mousedPrime = {[] [] [];[] [] []};
mouseCriterion = mousedPrime;
mouseLickRate = mousedPrime;

for condition = 1:3
    if condition==1
        currentCond = lohiTrials & sstTrials & experimentalTrials;
        col = [1 0 1];
        condName = 'SST';
    elseif condition==2
        currentCond = lohiTrials & pvTrials & experimentalTrials;
        col = [0 1 0];
        condName = 'PV';
    else
        currentCond = lohiTrials & (sstTrials | pvTrials) & ~experimentalTrials;
        col = [0 1 1];
        condName = 'Control';
    end

    % prepare data
    condTable = trialTable(currentCond,:);

    % divide data by condition
    dbLevels = unique(condTable.TargetLevel)';
    optoTrials = condTable.Opto==1;

    % calculate d-prime and plot
    for optoLevel = 0:1
        if optoLevel==0
            currentTable = condTable(~optoTrials,:);
        else
            currentTable = condTable(optoTrials,:);
        end

        % fit by mouse, save d-prime
        mice = unique(condTable.MouseID);
        mousedPrime{optoLevel+1,condition} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mouseCriterion{optoLevel+1,condition} = nan(length(mice),length(offsets),length(dbLevels)-1);
        mousedbLickRate = nan(length(offsets),length(dbLevels),length(mice));
        mousedbWeights = nan(size(mousedbLickRate));
        for mouse = 1:length(mice)
            mouseTrials = strcmp(currentTable.MouseID,mice(mouse));
            for i = 1:length(offsets)
                offsetTrials = currentTable.Offset == offsets(i) & mouseTrials;

                % calculate performance at each target level
                for j = 1:length(dbLevels)
                    dbTrials = (currentTable.TargetLevel == dbLevels(j)) & offsetTrials;
                    mousedbLickRate(i,j,mouse) = hitRate(ones(sum(dbTrials),1), ...
                        currentTable.Response(dbTrials));
                    mousedbWeights(i,j,mouse) = sum(dbTrials);

                    % calculate d-prime of threshold/ceiling trials
                    if j>1
                        hits = mousedbLickRate(i,j,mouse)*mousedbWeights(i,j,mouse);
                        targetTrials = mousedbWeights(i,j,mouse);
                        falseAlarms = mousedbLickRate(i,1,mouse)*mousedbWeights(i,1,mouse);
                        noTargetTrials = mousedbWeights(i,1,mouse);
                        [mousedPrime{optoLevel+1,condition}(mouse,i,j-1),mouseCriterion{optoLevel+1,condition}(mouse,i,j-1)] = ...
                            dPrime(hits,targetTrials,falseAlarms,noTargetTrials);
                    end
                end
            end
        end
        mouseLickRate{optoLevel+1,condition} = mousedbLickRate;

        for dbLevel = 1:2
            % plot d prime
            figure(n);
            dPrimeAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            if optoLevel==0
                plotColor = [0 0 0];
            else
                plotColor = col;
            end
            mouseWeights = squeeze(sum(mousedbWeights,[1 2]));
            hold on;
            scatter(offsets,mousedPrime{optoLevel+1,condition}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mousedPrime{optoLevel+1,condition}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mousedPrime{optoLevel+1,condition}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Performance by target time (%s)',condName));
            ylabel('D-Prime');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                dPrimeAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = mousedPrime{2,condition}(:,:,dbLevel) - mousedPrime{1,condition}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in performance during opto');
                ylabel('Δ D-Prime');
                xlabel('Target time (s)');
                xlim([0 1]);
            end

            % plot criterion
            figure(n+1);
            criterionAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            hold on;
            scatter(offsets,mouseCriterion{optoLevel+1,condition}(:,:,dbLevel)',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(mouseCriterion{optoLevel+1,condition}(:,:,dbLevel),1,Weights=mouseWeights),...
                std(mouseCriterion{optoLevel+1,condition}(:,:,dbLevel),mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Criterion by target time (%s)',condName));
            ylabel('Criterion');
            xlabel('Target time (s)');
            xlim([0 1]);
            
            if optoLevel==1
                criterionAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = mouseCriterion{2,condition}(:,:,dbLevel) - mouseCriterion{1,condition}(:,:,dbLevel);
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in criterion during opto');
                ylabel('Δ Criterion');
                xlabel('Target time (s)');
                xlim([0 1]);
            end

            % plot hit rate
            figure(n+2);
            hrAxis((4*(dbLevel-1))+condition) = subplot(2,4,(4*(dbLevel-1))+condition);
            hold on;
            dbLR = squeeze(mouseLickRate{optoLevel+1,condition}(:,dbLevel+1,:))';
            scatter(offsets,dbLR',10,plotColor,'Filled')
            % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
            patchErrorbar(offsets,mean(dbLR,1,Weights=mouseWeights),...
                std(dbLR,mouseWeights,1),plotColor,0.2,'LineWidth',2);
            hold off;
            title(sprintf('Hit rate by target time (%s)',condName));
            ylabel('Hit rate');
            xlabel('Target time (s)');
            xlim([0 1]);
            ylim([0 1]);
            
            if optoLevel==1
                hrAxis(4*dbLevel) = subplot(2,4,4*dbLevel);
                optoChange = squeeze(mouseLickRate{2,condition}(:,dbLevel+1,:))' - squeeze(mouseLickRate{1,condition}(:,dbLevel+1,:))';
                hold on;
                scatter(offsets,optoChange',10,col,'Filled')
                patchErrorbar(offsets,mean(optoChange,1),...
                    std(optoChange,[],1),col,0.2,'LineWidth',2);
                hold off;
                title('Change in hit rate during opto');
                ylabel('Δ Hit rate');
                xlabel('Target time (s)');
                xlim([0 1]);
            end
        end
        % plot false alarm rate
        figure(n+3);
        faAxis(condition) = subplot(1,4,condition);
        hold on;
        dbLR = squeeze(mouseLickRate{optoLevel+1,condition}(:,1,:))';
        scatter(offsets,dbLR',10,plotColor,'Filled')
        % %plot(offsets,mousexOffset{optoLevel+1,condition}','Color',plotColor);
        patchErrorbar(offsets,mean(dbLR,1,Weights=mouseWeights),...
            std(dbLR,mouseWeights,1),plotColor,0.2,'LineWidth',2);
        hold off;
        title(sprintf('FA rate by target time (%s)',condName));
        ylabel('FA rate');
        xlabel('Target time (s)');
        xlim([0 1]);
        ylim([0 1]);

        if optoLevel==1
            subplot(1,4,4);
            optoChange = squeeze(mouseLickRate{2,condition}(:,1,:))' - squeeze(mouseLickRate{1,condition}(:,1,:))';
            hold on;
            scatter(offsets,optoChange',10,col,'Filled')
            patchErrorbar(offsets,mean(optoChange,1),...
                std(optoChange,[],1),col,0.2,'LineWidth',2);
            hold off;
            title('Change in FA rate during opto');
            ylabel('Δ FA rate');
            xlabel('Target time (s)');
            xlim([0 1]);
        end
    end
end
figure(n);
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(dPrimeAxis([4 8]),'y');
linkaxes(dPrimeAxis([1:3 5:7]),'y');

figure(n+1)
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(criterionAxis([4 8]),'y');
linkaxes(criterionAxis([1:3 5:7]),'y');

figure(n+2)
subplot(2,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
subplot(2,4,8);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(hrAxis([4 8]),'y');
linkaxes(hrAxis([1:3 5:7]),'y');

figure(n+3)
subplot(1,4,4);
hold on; plot([0 1],[0 0],'LineStyle','--','Color',[0 0 0],'LineWidth',2);
linkaxes(faAxis(1:3),'y');





% one way anova comparing total d-prime change in opto/no opto across mouse lines
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);
dPrimeAdaptationChange = cellfun(@(off,on) on-off,...
    dPrimeAdaptation(1,:),dPrimeAdaptation(2,:),'UniformOutput',false);
experimentalCondition = cellfun(@(X,cond) repmat(cond,size(X)),...
    dPrimeAdaptationChange,{"SST" "PV" "Control"},'UniformOutput',false);


% first, is there significant adaptation between first & last target in LED off?
statTable(end+1).Comparison = 'Change in performance between first and last targets in LED off (lohi)';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf('%f (Median)',...
    median(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Spread = sprintf('%f (IQR)',...
    iqr(vertcat(dPrimeAdaptation{1,:})));
statTable(end).N = sprintf('%d mice',...
    numel(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test';

[p,~,stats] = signrank(vertcat(dPrimeAdaptation{1,:}));
lohiTotalAdaptation1to5 = vertcat(dPrimeAdaptation{1,:});

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(vertcat(dPrimeAdaptation{1,:}))));
statTable(end).P = p;
% no change - more realistically, compare first two target timepoints?







dPrimeAdaptation = cellfun(@(X) X(:,2,1)-X(:,1,1),mousedPrime,'UniformOutput',false);
dPrimeAdaptationChange = cellfun(@(off,on) on-off,...
    dPrimeAdaptation(1,:),dPrimeAdaptation(2,:),'UniformOutput',false);
experimentalCondition = cellfun(@(X,cond) repmat(cond,size(X)),...
    dPrimeAdaptationChange,{"SST" "PV" "Control"},'UniformOutput',false);


% first, is there significant adaptation between first & second target in LED off?
statTable(end+1).Comparison = 'Change in performance between first and second targets in LED off (lohi)';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf('%f (Median)',...
    median(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Spread = sprintf('%f (IQR)',...
    iqr(vertcat(dPrimeAdaptation{1,:})));
statTable(end).N = sprintf('%d mice',...
    numel(vertcat(dPrimeAdaptation{1,:})));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(vertcat(dPrimeAdaptation{1,:}));
lohiTotalAdaptation = vertcat(dPrimeAdaptation{1,:});

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(vertcat(dPrimeAdaptation{1,:}))));
statTable(end).P = 2*p; % corrected for second test
% there is a significant change. use first and second time points for next comparison


% does opto affect total adaptation in some mouse lines but not others?
dPrimeAdaptationChange = vertcat(dPrimeAdaptationChange{:});
experimentalCondition = vertcat(experimentalCondition{:});
aov = anova(experimentalCondition(:),dPrimeAdaptationChange(:));

statTable(end+1).Comparison = 'One-way ANOVA comparing how LED changes total lohi d-prime adaptation in different mouse lines (FDR corrected for multiple comparisons)';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf('N/A');
statTable(end).Spread = sprintf('N/A');
statTable(end).N = sprintf('%d SST mice\n%d PV mice\n%d Control mice',...
    sum(strcmp(experimentalCondition(:),"SST")),...
    sum(strcmp(experimentalCondition(:),"PV")),...
    sum(strcmp(experimentalCondition(:),"Control")));
statTable(end).Test = 'One-way ANOVA';
statTable(end).Statistic = sprintf('F(2) = %f',aov.stats{1,'F'});
statTable(end).EffectSize = sprintf('r2 = %f',aov.Metrics.AdjustedRSquared);
statTable(end).P = 3*aov.stats{1,'pValue'};

% no effect of LED
% possibilities why:
% - hilo condition only finds performance decrease at the last timepoint (full lo contrast adaptation)
% - adaptation from lo to hi contrast is fast (rabinowitz 2011)
% - because adaptation is so fast, we're not really seeing how the mouse behaves in lo contrast in the lohi condition?

% does LED have a systemic effect on performance in any mouse line?
statTable(end+1).Comparison = 'LED effects on total behavioral adaptation in lohi';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf(['SST LED off: %f\nSST LED on: %f\nSST difference: %f\n' ...
    'PV LED off: %f\nPV LED on: %f\nPV difference: %f\n' ...
    'Control LED off: %f\nControl LED on: %f\nControl difference: %f\n(Median)'],...
    median(dPrimeAdaptation{1,1}),median(dPrimeAdaptation{2,1}),median(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1}),...
    median(dPrimeAdaptation{1,2}),median(dPrimeAdaptation{2,2}),median(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2}),...
    median(dPrimeAdaptation{1,3}),median(dPrimeAdaptation{2,3}),median(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3}));
statTable(end).Spread = sprintf(['SST LED off: %f\nSST LED on: %f\nSST difference: %f\n' ...
    'PV LED off: %f\nPV LED on: %f\nPV difference: %f\n' ...
    'Control LED off: %f\nControl LED on: %f\nControl difference: %f\n(IQR)'],...
    iqr(dPrimeAdaptation{1,1}),iqr(dPrimeAdaptation{2,1}),iqr(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1}),...
    iqr(dPrimeAdaptation{1,2}),iqr(dPrimeAdaptation{2,2}),iqr(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2}),...
    iqr(dPrimeAdaptation{1,3}),iqr(dPrimeAdaptation{2,3}),iqr(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3}));
statTable(end).N = sprintf('SST: %d mice\nPV: %d mice\nControl: %d mice',...
    numel(dPrimeAdaptation{1,1}),numel(dPrimeAdaptation{1,2}),numel(dPrimeAdaptation{1,3}));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p1,~,stats1] = signrank(dPrimeAdaptation{2,1}-dPrimeAdaptation{1,1});
[p2,~,stats2] = signrank(dPrimeAdaptation{2,2}-dPrimeAdaptation{1,2});
[p3,~,stats3] = signrank(dPrimeAdaptation{2,3}-dPrimeAdaptation{1,3});

statTable(end).Statistic = sprintf('SST: rank = %f\nPV: rank = %f\nControl: rank = %f',...
    stats1.signedrank,stats2.signedrank,stats3.signedrank);
statTable(end).EffectSize = 'N/A';
statTable(end).P = 3*[p1 p2 p3]; % corrected for multiple comparisons






% sanity check: is total amount of adaptation the same between lohi and hilo?
statTable(end+1).Comparison = 'Total performance change with no LED (hilo target 5-1, lohi target 1-2)';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf('Hilo: %f\nLohi: %f\n(Median)',...
    median(hiloTotalAdaptation), median(-lohiTotalAdaptation));
statTable(end).Spread = sprintf('Hilo: %f\nLohi: %f\n(IQR)',...
    iqr(hiloTotalAdaptation), iqr(-lohiTotalAdaptation));
statTable(end).N = sprintf('%d hilo, %d lohi',...
    length(hiloTotalAdaptation),length(lohiTotalAdaptation));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test (FDR corrected for multiple comparisons)';

[p,~,stats] = ranksum(hiloTotalAdaptation,-lohiTotalAdaptation);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(length(hiloTotalAdaptation)+length(lohiTotalAdaptation)));
statTable(end).P = p*2; % corrected for multiple comparisons
% no - total adaptation in lohi is smaller

% just in case, is this still true for adaptation between targets 1 and 5 in lohi?
statTable(end+1).Comparison = 'Total performance change with no LED (hilo target 5-1, lohi target 1-5)';
statTable(end).Figure = 'S9b';
statTable(end).Center = sprintf('Hilo: %f\nLohi: %f\n(Median)',...
    median(hiloTotalAdaptation), median(-lohiTotalAdaptation1to5));
statTable(end).Spread = sprintf('Hilo: %f\nLohi: %f\n(IQR)',...
    iqr(hiloTotalAdaptation), iqr(-lohiTotalAdaptation1to5));
statTable(end).N = sprintf('%d hilo, %d lohi',...
    length(hiloTotalAdaptation),length(lohiTotalAdaptation1to5));
statTable(end).Test = 'Two-sided Wilcoxon rank-sum test (FDR corrected for multiple comparisons)';

[p,~,stats] = ranksum(hiloTotalAdaptation,-lohiTotalAdaptation1to5);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(length(hiloTotalAdaptation)+length(lohiTotalAdaptation1to5)));
statTable(end).P = p*2; % corrected for multiple comparisons
% total adaptation is still smaller in lohi

% this is consistent with lohi adaptation being too fast for us to measure
% behavior when the mouse is still strongly adapted to low contrast



% opto effects on total adaptation
dPrimeAdaptation = cellfun(@(X) X(:,5,1)-X(:,1,1),mousedPrime,'UniformOutput',false);

figure; hold on;
plot([ones(size(dPrimeAdaptation{1,1})) 2*ones(size(dPrimeAdaptation{1,1}))]',[dPrimeAdaptation{1,1} dPrimeAdaptation{2,1}]','Marker','o','Color','magenta','MarkerFaceColor','magenta');
plot([3*ones(size(dPrimeAdaptation{1,2})) 4*ones(size(dPrimeAdaptation{1,2}))]',[dPrimeAdaptation{1,2} dPrimeAdaptation{2,2}]','Marker','o','Color','green','MarkerFaceColor','green');
plot([5*ones(size(dPrimeAdaptation{1,3})) 6*ones(size(dPrimeAdaptation{1,3}))]',[dPrimeAdaptation{1,3} dPrimeAdaptation{2,3}]','Marker','o','Color',[0 0 0],'MarkerFaceColor',[0 0 0]);
hold off;
legend({'SST','PV','No opsin control'});
xticks(1:6); xticklabels({'LED off','LED on','LED off','LED on','LED off','LED on'});
ylabel('delta d prime');



% how much does false alarm rate or hit rate contribute to d prime?
% calculate regular d prime, d prime using constant hit rate, and using constant fa rate
truedPrime = cellfun(@(X) norminv(X(:,2,:)) - norminv(X(:,1,:)),mouseLickRate,'UniformOutput',false);
hrdPrime = cellfun(@(X) norminv(X(:,2,:)) - norminv(mean(X(:,1,:),'all')),mouseLickRate,'UniformOutput',false);
fadPrime = cellfun(@(X) norminv(mean(X(:,2,:),'all')) - norminv(X(:,1,:)),mouseLickRate,'UniformOutput',false);

truedPrime = cat(3,truedPrime{:}); truedPrime = truedPrime(:);
hrdPrime = cat(3,hrdPrime{:}); hrdPrime = hrdPrime(:);
fadPrime = cat(3,fadPrime{:}); fadPrime = fadPrime(:);

figure;
mdl1 = fitlm(truedPrime,hrdPrime);
subplot(1,2,1); hold on; plot(mdl1); scatter(truedPrime,hrdPrime,'filled');
xlabel('True d prime'); ylabel('d prime with constant false alarm rate'); title('hit rate contribution to d prime');

mdl2 = fitlm(truedPrime,fadPrime);
subplot(1,2,2); hold on; plot(mdl2); scatter(truedPrime,fadPrime,'filled');
xlabel('True d prime'); ylabel('d prime with constant hit rate'); title('false alarm rate contribution to d prime');

% stat table
statTable(end+1).Comparison = 'Variance in d-prime explained by hit rate vs false alarm rate during lohi';
statTable(end).Figure = 'S10c-d';
statTable(end).Center = sprintf(['Hit rate intercept: estimate: %f SE: %f Hit rate slope: estimate: %f SE: %f\n' ...
    'False alarm rate intercept: estimate: %f SE: %f False alarm rate slope: estimate: %f SE: %f'], ...
    mdl1.Coefficients{"(Intercept)","Estimate"},mdl1.Coefficients{"(Intercept)","SE"}, ...
    mdl1.Coefficients{"x1","Estimate"},mdl1.Coefficients{"x1","SE"}, ...
    mdl2.Coefficients{"(Intercept)","Estimate"},mdl2.Coefficients{"(Intercept)","SE"}, ...
    mdl2.Coefficients{"x1","Estimate"},mdl2.Coefficients{"x1","SE"});
statTable(end).N = sprintf('%d samples', numel(truedPrime));
statTable(end).Test = 'Likelihood ratio test against constant model';
statTable(end).Statistic = sprintf('Hit rate: F = %f\nFalse alarm rate: F = %f', ...
    mdl1.ModelFitVsNullModel.Fstat,mdl2.ModelFitVsNullModel.Fstat);
statTable(end).EffectSize = sprintf('Hit rate: r-squared = %f\nFalse alarm rate: r-squared = %f', ...
    mdl1.Rsquared.Adjusted,mdl2.Rsquared.Adjusted);
statTable(end).P = sprintf('Hit rate: p = %f\nFalse alarm rate: p = %f', ...
    mdl1.ModelFitVsNullModel.Pvalue,mdl2.ModelFitVsNullModel.Pvalue);
