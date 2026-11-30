homebase = fileparts(fileparts(which('contrast_inhibition_figures')));
addpath(fullfile(homebase,'code','_functions'));
statTable = struct([]);

%% led calibration raster plots
clearvars -except homebase statTable;

unitsToPlot = {fullfile(homebase,'_full_data','CA131_2021-08-25_14-43-58_045_228_su.mat'),...
    fullfile(homebase,'_full_data','CA129_2021-08-24_12-33-41_024_113_su.mat')};
for rep = 1:length(unitsToPlot)
    load(unitsToPlot{rep});

    blockIdx = find(contains({s.block.name},'clicksWithLaser'),1);

    eventStart = s.block(blockIdx).stimOn;
    stimLength = round(eventStart(2) - eventStart(1));

    ledSpikes = cell(1,length(eventStart));
    for i = 1:length(eventStart)
        ledSpikes{i} = u.spikes{blockIdx}(...
            u.spikes{blockIdx} >= eventStart(i) & ...
            u.spikes{blockIdx} < eventStart(i)+stimLength) - eventStart(i);
    end

    ledPower = s.block(blockIdx).stimInfo.powers;
    numReps = s.block(blockIdx).nreps;
    ledPower = repmat(ledPower',[numReps 1]);
    [~,powerOrder] = sort(ledPower);
    sortedLedSpikes = ledSpikes(powerOrder);
    ypos = cellfun(@(sp,num) ones(size(sp))*num,sortedLedSpikes,num2cell(1:length(sortedLedSpikes)),'UniformOutput',false);
    x = vertcat(sortedLedSpikes{:}); y = vertcat(ypos{:});

    % make raster plot
    figure;
    subplot(3,2,1:4);
    hold on;
    patch([.9 .9 1.5 1.5],[1 max(y) max(y) 1],[0 1 1],'EdgeColor','none');
    scatter(x,y,18,[0 0 0],'.');
    hold off;

    [~,unitName] = fileparts(unitsToPlot{rep});
    title(sprintf('%s-cre line, %s',s.cellType,unitName));
    xlim([0 stimLength]);
    xlabel('Time from trial start (s)'); ylabel('LED power (V)'); %TODO: convert to proper units
    yticks([1 max(y)]); yticklabels([0 max(ledPower)]);

    % plot fr over time (highest LED level)
    clickTimes = 0:0.1:0.4; clickTimes = [clickTimes clickTimes + (stimLength/2)];
    subplot(3,2,5:6);
    maxLEDtrials = ledPower(powerOrder) == max(ledPower);
    binSize = 0.020; % in seconds
    frBins = cellfun(@(X) histcounts(X,'BinEdges',0:binSize:stimLength),sortedLedSpikes(maxLEDtrials),'UniformOutput',false);
    xs = 0:binSize:stimLength-binSize;
    hold on;
    plot(xs,mean(vertcat(frBins{:}),1)/binSize);
    ymax = ylim; ymax = ymax(2);
    patch([.9 .9 1.5 1.5],[0 ymax ymax 0],[0 1 1],'EdgeColor','none');
    plot([clickTimes;clickTimes],[0 ymax],'Color',[0 0 0]);
    hold off;
    xlim([0 stimLength]);
end

%% LED strengths used for each recording
clearvars -except homebase statTable;
dataPath = fullfile(homebase,'_data');
load(fullfile(dataPath,'_led_calibration','calfile.mat'));

files = dir(dataPath);
for i = 1:length(cal)
    idx = find(contains({files.name},cal(i).sessID),1,'first');
    if isscalar(idx)
        unit = load(fullfile(dataPath,files(idx).name));

        cal(i).cellType = unit.s.cellType;
    else
        cal(i).cellType = 'N/A';
    end
end

% do SST and PV mice use different LED strengths?
SSTs = strcmp({cal.cellType},'SOM');
PVs = strcmp({cal.cellType},'PV');

figure; hold on;
scatter(ones(size([cal(SSTs).UsedMw_mm2])),[cal(SSTs).UsedMw_mm2],[],[1 0 1],'filled');
[~,q] = iqr([cal(SSTs).UsedMw_mm2]); m = median([cal(SSTs).UsedMw_mm2]);
errorbar(1,m,m-q(1),q(2)-m);
scatter(2*ones(size([cal(PVs).UsedMw_mm2])),[cal(PVs).UsedMw_mm2],[],[0 1 0],'filled');
[~,q] = iqr([cal(PVs).UsedMw_mm2]); m = median([cal(PVs).UsedMw_mm2]);
errorbar(2,m,m-q(1),q(2)-m);
hold off;
title('LED power');
xticks([1 2]); xticklabels({'SST-Cre','PV-Cre'});
ylabel('LED power (mW/mm^2)');

statTable(end+1).Comparison = 'LED power (mW/mm^2) for PV-Cre vs SST-Cre recordings';
statTable(end).Figure = 'S1e';
statTable(end).Center = sprintf('PV-Cre: %f\nSST-Cre: %f\n(Median)',...
    median([cal(PVs).UsedMw_mm2]),median([cal(SSTs).UsedMw_mm2]));
statTable(end).Spread = sprintf('PV-Cre: %f\nSST-Cre: %f\n(IQR)',...
    iqr([cal(PVs).UsedMw_mm2]),iqr([cal(SSTs).UsedMw_mm2]));
statTable(end).N = sprintf('PV-Cre sessions: %d\nSST-Cre sessions: %d',...
    sum(PVs),sum(SSTs));
statTable(end).Test = 'Two-sided Wicoxon rank-sum test';
[p,~,stats] = ranksum([cal(PVs).UsedMw_mm2],[cal(SSTs).UsedMw_mm2]);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs|PVs)));
statTable(end).P = p;


%% average firing rate across all sessions
% (as well as histograms of firing rate change and pie graph of facilitation/suppression/no change)
% for each session, check that neurons are significantly affected by LED
clearvars -except homebase statTable;

dataPath = fullfile(homebase,'_data');
files = {dir(dataPath).name}; units = files(contains(files,'u.mat'));

% get information that stays constant across all recording sessions
load(fullfile(dataPath,units{1}));

ledBlocks = s.block.stimInfo.allCond(:,2);
contrastBlocks = s.block.stimInfo.allCond(:,1);
% how many contrast blocks are in a single cycle of led on/off?
nBlocksPerRep = 2 * (find(ledBlocks ~= ledBlocks(1),1,'first')-1);

baseNoiseD = s.block.stimInfo.params.baseNoiseD;
binSize = stimInfo.chordDuration;
stimLength = stimInfo.nTrials * stimInfo.nReps * baseNoiseD; % the entire length of the stim with all repeats

% load all neuron files and store information
for unit = 1:length(units)
    fprintf('Now loading cell %i/%i\n',unit,length(units));
    load(fullfile(dataPath,units{unit}));
    results(unit).Unit = units{unit};
    results(unit).BinnedFR = histcounts(u.spikes,0:binSize:stimLength);
    results(unit).NormFR = zscore(results(unit).BinnedFR);
    results(unit).MouseLine = s.cellType;
    results(unit).Session = s.sessID;
end

pvUnits = strcmp({results.MouseLine},'PV');

% plot PV and SST separately
for line = 1:2
    if line==1 % run PV units
        currentLine = find(pvUnits);
    else % run SST units
        currentLine = find(~pvUnits);
    end

    % average across trials (led on/off cycles)
    normTrialFR = mean(reshape(vertcat(results(currentLine).NormFR),length(currentLine),(baseNoiseD*nBlocksPerRep)/binSize, []),3);
    meanTrialFR = mean(normTrialFR,1);
    stdTrialFR = std(normTrialFR,0,1);
    semTrialFR = stdTrialFR ./ sqrt(length(currentLine));

    % plot led on/off separately
    ledBins = logical(repelem(ledBlocks(1:nBlocksPerRep),baseNoiseD/binSize));
    if strcmp(results(currentLine(1)).MouseLine,'SOM') %TODO: move earlier
        col = [1 0 1];
    else
        col = [0 1 0];
    end

    figure;
    patchErrorbar(binSize*(1:sum(ledBins)),meanTrialFR(~ledBins),semTrialFR(~ledBins),[0 0 0],0.2,'LineWidth',1);
    patchErrorbar(binSize*(1:sum(ledBins)),meanTrialFR(ledBins),semTrialFR(ledBins),col,0.2,'LineWidth',1);

    % add contrast timing to plot
    contrastY = ylim; contrastY = contrastY(2);
    contrasts = unique(contrastBlocks);
    hold on;
    for i = 1:nBlocksPerRep/2
        if contrastBlocks(i) == min(contrasts)
            contrastcol = [0 0 1];
        else
            contrastcol = [1 0 0];
        end
        startTime = baseNoiseD*(i-1);
        plot([startTime startTime + baseNoiseD],[contrastY contrastY],'Color',contrastcol,'LineWidth',2);
    end
    hold off;

    title(sprintf('%s-cre line',results(currentLine(1)).MouseLine));
    xlabel('Time from LED on/off (s)'); ylabel('Average z-scored firing rate');
    legend({'','LED off','','LED on','low contrast','high contrast'});

    % histogram of change in firing rate during LED on
    figure;
    histogram(mean(normTrialFR(:,ledBins),2) - mean(normTrialFR(:,~ledBins),2),-.8:.05:.8,'FaceColor',col);
    title(sprintf('%s-cre line, p = %e',...
        results(currentLine(1)).MouseLine,...
        signrank(mean(normTrialFR(:,ledBins),2) - mean(normTrialFR(:,~ledBins),2))));
    xlabel('Change in average z-scored FR during LED on'); ylabel('Count');

    statTable(end+1).Comparison = sprintf('Average firing rate during LED on vs LED off in %s-Cre line',...
        results(currentLine(1)).MouseLine);
    statTable(end).Figure = 'S1f-g';
    statTable(end).Center = sprintf('LED off: %f\nLED on: %f\n(Median)',...
        median(mean(normTrialFR(:,~ledBins),2)),median(mean(normTrialFR(:,ledBins),2)));
    statTable(end).Spread = sprintf('LED off: %f\nLED on: %f\n(IQR)',...
        iqr(mean(normTrialFR(:,~ledBins),2)),iqr(mean(normTrialFR(:,ledBins),2)));
    statTable(end).N = sprintf('%d mice\n%d units',...
        length(unique(cellfun(@(X) string(X(1:5)),units(currentLine)))),length(currentLine));
    statTable(end).Test = 'Two-sided paired Wicoxon sign-rank test';

    [p,~,stats] = signrank(mean(normTrialFR(:,ledBins),2) - mean(normTrialFR(:,~ledBins),2));
    statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
    statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(length(currentLine)));
    statTable(end).P = p; 
    

    % make pie charts of significantly-modulated neurons
    optoModUnits{line} = [0 0 0];
    for i = 1:length(currentLine)
        blockFR = reshape(results(currentLine(i)).BinnedFR,[],(baseNoiseD*nBlocksPerRep)/binSize);
        trialNoLedFR = sum(blockFR(:,~ledBins),2);
        trialLedFR = sum(blockFR(:,ledBins),2);
        p=ranksum(trialNoLedFR,trialLedFR);
        if p < 0.05
            if mean(trialLedFR) > mean(trialNoLedFR) % facilitated by led
                optoModUnits{line}(2) = optoModUnits{line}(2) + 1;
                results(currentLine(i)).OptoMod = 1;
            else % inhibited by led
                optoModUnits{line}(3) = optoModUnits{line}(3) + 1;
                results(currentLine(i)).OptoMod = -1;
            end
        else % not affected by led
            optoModUnits{line}(1) = optoModUnits{line}(1) + 1;
            results(currentLine(i)).OptoMod = 0;
        end
    end
    figure;
    piechart(optoModUnits{line},{'no effect','facilitated','inhibited'});
    title(sprintf('%s-cre line',results(currentLine(1)).MouseLine));
end

% statistical test for difference in opto mod between lines
sessions = unique({results.Session});
sessModResults = struct([]);
for i = 1:length(sessions)
    sessUnits = strcmp({results.Session},sessions(i));
    sessModResults(i).MouseLine = results(find(sessUnits,1,'first')).MouseLine;
    sessModResults(i).Inhib = sum([results(sessUnits).OptoMod]==-1);
    sessModResults(i).Facil = sum([results(sessUnits).OptoMod]==1);
    sessModResults(i).NoChange = sum([results(sessUnits).OptoMod]==0);
end
proportions = [vertcat(sessModResults.Inhib) vertcat(sessModResults.Facil) vertcat(sessModResults.NoChange)];
proportions = proportions./sum(proportions,2);
line = repmat({sessModResults.MouseLine}',1,2);
optoEffect = repmat({'Inhib','Facil','NoChange'},length(sessModResults),1);

statTable(end+1).Comparison = 'ANOVA for LED effects on unit firing rate';
statTable(end).Figure = 'S1f-g';
statTable(end).Center = 'n/a';
statTable(end).Spread = 'n/a';
statTable(end).N = sprintf('%d sessions',length(sessions));
statTable(end).Test = 'Two-way ANOVA with interaction';

p = proportions(:,1:2)'; l = line'; o = optoEffect(:,1:2)';
[aov,tbl] = anovan(p(:),{l(:) o(:)},'model','interaction');

statTable(end).Statistic = sprintf('F(mouse line) = %f\nF(facilitation/suppression) = %f\nF(interaction) = %f',tbl{2,6},tbl{3,6},tbl{4,6});
statTable(end).EffectSize = sprintf('η^2 = %f\nη^2 = %f\nη^2 = %f',tbl{2,2},tbl{3,2},tbl{4,2});
statTable(end).P = sprintf('%f\n%f\n%f',tbl{2,7},tbl{3,7},tbl{4,7});
% results: significant interaction between mouse line and suppression/facilitation



% save firing rate with led on and off in high and low contrast for later
% firing rate (dim 1: unit number, dim 2: time, dim 3: trial number)
binnedTrialFR = reshape(vertcat(results.BinnedFR),length(results), (baseNoiseD*nBlocksPerRep)/binSize, []);

% get LED and contrast block timing
ledBins = logical(repelem(ledBlocks(1:nBlocksPerRep),baseNoiseD/binSize));
contrast = repelem(contrastBlocks(1:nBlocksPerRep),baseNoiseD/binSize);
contrasts = unique(contrast);

% get transition timing (first half of contrast, first two LED on and off blocks)
trans = [true((baseNoiseD/binSize)/2,1);false((baseNoiseD/binSize)/2,1)];
trans = repmat(trans,length(ledBins)/length(trans),1);
trans([1:(baseNoiseD/binSize)*2 find(ledBins,1):find(ledBins,1)+((baseNoiseD/binSize)*2)-1]) = true;

condFR = cell(1,length(results));
for i = 1:length(condFR)
    unitTrialFR = {[],[];[],[]};
    for opto = 0:1
        if ~opto
            optoTime = ~ledBins;
        else
            optoTime = ledBins;
        end
        for hilocond = 1:2
            condTime = optoTime & contrast==contrasts(hilocond) & ~trans;

            unitTrialFR{opto+1,hilocond} = squeeze(mean(binnedTrialFR(i,condTime,:),2))./binSize;
        end
    end
    condFR{i} = unitTrialFR;
end

%% find putative fast-spiking single units in SST-Cre recordings
clearvars -except homebase statTable condFR pvUnits

dataPath = fullfile(homebase,'_data');
sampleRate = 30000; % sample rate of ephys recording
contamThreshold = .02;

files = {dir(dataPath).name}; units = files(contains(files,'u.mat'));
singleUnitIdx = find(contains(units,'_su.mat'));

results = struct([]);
name = cell(1,length(singleUnitIdx));

for i = 1:length(singleUnitIdx)
    load(fullfile(dataPath,units{singleUnitIdx(i)}));
    wf = u.peakwaveform;

    isSingle = mean(diff(u.spikes)<0.002) < contamThreshold; % low contamination percentage

    % calculate spike features - half-width, valley, amplitude, latency
    % as described in:
    % https://www.researchgate.net/figure/Time-domain-features-of-action-potentials-A-Waveform-shape-features-Amplitude_fig1_341030327
    [~,minIdx] = min(wf);
    peaks = find(islocalmax(wf));
    if isSingle && length(peaks) >= 2 && peaks(1) < minIdx && peaks(end) > minIdx
        p1 = peaks(find(peaks<minIdx,1,'last'));
        p2 = peaks(find(peaks>minIdx,1,'first'));

        name(i) = units(singleUnitIdx(i));
        results(i).Valley = (p2-p1)/sampleRate;
        results(i).Latency = (p2-minIdx)/sampleRate;
        results(i).HalfWidth = diff(find(diff(sign(wf-(mean([wf(p2) wf(minIdx)]))))~=0))./sampleRate;
        results(i).PeakToTrough = -(wf(p2)./wf(minIdx));
        if ~isscalar(results(i).HalfWidth)
            error('weird waveform');
        end

        results(i).FiringRate = length(u.spikes)./(((s.block.template.stimLength-1) .* s.block.nreps)./s.block.template.fs);

        % calculate ISI histogram
        results(i).MedianISI = median(diff(u.spikes));
        results(i).ModeISI = mode(diff(u.spikes));
    end
end
% get rid of cells with weird waveforms
bad = cellfun(@(X) isempty(X),name);
results(bad) = []; name(bad) = [];

% cluster units
[coeff,score,~,~,explained] = pca(zscore(squeeze(cell2mat(struct2cell(results))),[],2)');

sumd = cell(1,10);
for i = 1:length(sumd)
    [~,~,sumd{i}] = kmeans(score(:,1:3),i);
end
elbow = cellfun(@(X) sum(X),sumd);
plot(elbow);
% use 4

rng(1997);
idx = kmeans(score(:,1:3),4);
figure; hold on;
for i = 1:max(idx)
    scatter3([results(idx==i).HalfWidth],[results(idx==i).PeakToTrough],[results(idx==i).FiringRate]);
end
hold off;
rng('shuffle');
fs = idx==4 & [results.FiringRate]' > 10;
% if we assume the k-means clustering is accurate, approx. 13% of neurons are fast-spiking
% this is ~consistent with pv neuron density

figure; hold on;
h = histogram(1000.*[results(~fs).HalfWidth],12);
histogram(1000.*[results(fs).HalfWidth],h.BinEdges);
hold off;
legend({'Putative regular-spiking','Putative fast-spiking'});
title('Half-widths of putative regular- and fast-spiking single units');
xlabel('Half-width (ms)');
ylabel('Count');

statTable(end+1).Comparison = 'Spike half-width of putative fast-spiking and regular-spiking single units';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('Fast-spiking: %f\nRegular-spiking: %f\n(Median)',...
    median([results(fs).HalfWidth]),median([results(~fs).HalfWidth]));
statTable(end).Spread = sprintf('Fast-spiking: %f\nRegular-spiking: %f\n(IQR)',...
    iqr([results(fs).HalfWidth]),iqr([results(~fs).HalfWidth]));
statTable(end).N = sprintf('Fast-spiking: %d\nRegular-spiking: %d',...
    sum(fs),sum(~fs));
statTable(end).Test = 'Two-sided Wicoxon rank-sum test';
[p,~,stats] = ranksum([results(fs).HalfWidth],[results(~fs).HalfWidth]);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(length(fs)));
statTable(end).P = p;

figure; hold on;
h = histogram(1000.*[results(~fs).MedianISI],0:10:200);
histogram(1000.*[results(fs).MedianISI],h.BinEdges);
hold off;
legend({'Putative regular-spiking','Putative fast-spiking'});
title('Median ISI of putative regular- and fast-spiking single units');
xlabel('Median inter-spike interval (ms)');
ylabel('Count');

statTable(end+1).Comparison = 'Median inter-spike interval of putative fast-spiking and regular-spiking single units';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('Fast-spiking: %f\nRegular-spiking: %f\n(Median)',...
    median([results(fs).MedianISI]),median([results(~fs).MedianISI]));
statTable(end).Spread = sprintf('Fast-spiking: %f\nRegular-spiking: %f\n(IQR)',...
    iqr([results(fs).MedianISI]),iqr([results(~fs).MedianISI]));
statTable(end).N = sprintf('Fast-spiking: %d\nRegular-spiking: %d',...
    sum(fs),sum(~fs));
statTable(end).Test = 'Two-sided Wicoxon rank-sum test';
[p,~,stats] = ranksum([results(fs).MedianISI],[results(~fs).MedianISI]);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.ranksum);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(length(fs)));
statTable(end).P = p;
% results: putative fast-spiking interneurons have faster spike half-widths
% and faster median inter-spike intervals

% save indices of fast-spiking and regular-spiking single units
temp = cellfun(@(X) strcmp(units,X),name(fs),'UniformOutput',false);
temp = vertcat(temp{:});
fastSpiking = any(temp,1);

temp = cellfun(@(X) strcmp(units,X),name(~fs),'UniformOutput',false);
temp = vertcat(temp{:});
regularSpiking = any(temp,1);



% average FR of fast-spiking units during led off
% get information that stays constant across all recording sessions
load(fullfile(dataPath,units{1}));

ledBlocks = s.block.stimInfo.allCond(:,2);
contrastBlocks = s.block.stimInfo.allCond(:,1);
% how many contrast blocks are in a single cycle of led on/off?
nBlocksPerRep = 2 * (find(ledBlocks ~= ledBlocks(1),1,'first')-1);

baseNoiseD = s.block.stimInfo.params.baseNoiseD;
binSize = stimInfo.chordDuration;
stimLength = stimInfo.nTrials * stimInfo.nReps * baseNoiseD; % the entire length of the stim with all repeats

% load all neuron files and store information
fsresults = struct([]);
fsIdx = find(fastSpiking);
for uidx = 1:length(fsIdx)
    unit = fsIdx(uidx);
    fprintf('Now loading cell %i/%i\n',uidx,length(fsIdx));
    load(fullfile(dataPath,units{unit}));
    fsresults(uidx).Unit = units{unit};
    fsresults(uidx).BinnedFR = histcounts(u.spikes,0:binSize:stimLength);
    fsresults(uidx).NormFR = zscore(fsresults(uidx).BinnedFR);
    fsresults(uidx).MouseLine = s.cellType;
    fsresults(uidx).Session = s.sessID;
end

% average across trials (led on/off cycles)
normTrialFR = mean(reshape(vertcat(fsresults.NormFR),length(fsresults),(baseNoiseD*nBlocksPerRep)/binSize, []),3);
meanTrialFR = mean(normTrialFR,1);
stdTrialFR = std(normTrialFR,0,1);
semTrialFR = stdTrialFR ./ sqrt(length(fsresults));

% plot led off
ledBins = logical(repelem(ledBlocks(1:nBlocksPerRep),baseNoiseD/binSize));

temp = normTrialFR(:,~ledBins); [~,idx] = sort(mean(temp(:,1:20),2));
sortedNormTrialFR = temp(idx,:);
figure; subplot(2,1,2); imagesc(sortedNormTrialFR); colorbar;
subplot(2,1,1);
patchErrorbar(binSize*(1:sum(ledBins)),meanTrialFR(~ledBins),semTrialFR(~ledBins),[0 0 0],0.2,'LineWidth',1);

% add contrast timing to plot
contrastY = ylim; contrastY = contrastY(2);
contrasts = unique(contrastBlocks);
hold on;
for i = 1:nBlocksPerRep/2
    if contrastBlocks(i) == min(contrasts)
        contrastcol = [0 0 1];
    else
        contrastcol = [1 0 0];
    end
    startTime = baseNoiseD*(i-1);
    plot([startTime startTime + baseNoiseD],[contrastY contrastY],'Color',contrastcol,'LineWidth',2);
end
hold off;

title('Fast-spiking firing rate');
xlabel('Time from LED on/off (s)'); ylabel('Average z-scored firing rate');
legend({'','LED off','low contrast','high contrast'});


% plot hi mean fr - lo mean fr
contrast = repelem(contrastBlocks(1:4),baseNoiseD/binSize,1);
transition = repmat([true(1,1/binSize) false(1,(baseNoiseD-1)/binSize)],1,4)';
loMean = mean(sortedNormTrialFR(:,~transition & contrast==min(contrast)),2);
hiMean = mean(sortedNormTrialFR(:,~transition & contrast==max(contrast)),2);

figure; histogram(hiMean-loMean);
title('Fast-spiking change in FR (hi - lo)');

statTable(end+1).Comparison = 'FS unit FR across contrast';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('Low contrast:%f\nHigh contrast:%f\n(Median)',median(loMean),median(hiMean));
statTable(end).Spread = sprintf('Low contrast:%f\nHigh contrast:%f\n(IQR)',iqr(loMean),iqr(hiMean));
statTable(end).N = sprintf('%d units',length(loMean));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test';

[p,~,stats] = signrank(hiMean-loMean);

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(length(loMean)));
statTable(end).P = p;




% average firing rate of regular-spiking units
% load all neuron files and store information
rsresults = struct([]);
rsIdx = find(regularSpiking);
for uidx = 1:length(rsIdx)
    unit = rsIdx(uidx);
    fprintf('Now loading cell %i/%i\n',uidx,length(rsIdx));
    load(fullfile(dataPath,units{unit}));
    rsresults(uidx).Unit = units{unit};
    rsresults(uidx).BinnedFR = histcounts(u.spikes,0:binSize:stimLength);
    rsresults(uidx).NormFR = zscore(rsresults(uidx).BinnedFR);
    rsresults(uidx).MouseLine = s.cellType;
    rsresults(uidx).Session = s.sessID;
end

% average across trials (led on/off cycles)
normTrialFR = mean(reshape(vertcat(rsresults.NormFR),length(rsresults),(baseNoiseD*nBlocksPerRep)/binSize, []),3);
meanTrialFR = mean(normTrialFR,1);
stdTrialFR = std(normTrialFR,0,1);
semTrialFR = stdTrialFR ./ sqrt(length(rsresults));

% plot led off
ledBins = logical(repelem(ledBlocks(1:nBlocksPerRep),baseNoiseD/binSize));

temp = normTrialFR(:,~ledBins); [~,idx] = sort(mean(temp(:,1:20),2));
sortedNormTrialFR = temp(idx,:);
figure; subplot(2,1,2); imagesc(sortedNormTrialFR); colorbar;
subplot(2,1,1);
patchErrorbar(binSize*(1:sum(ledBins)),meanTrialFR(~ledBins),semTrialFR(~ledBins),[0 0 0],0.2,'LineWidth',1);

% add contrast timing to plot
contrastY = ylim; contrastY = contrastY(2);
contrasts = unique(contrastBlocks);
hold on;
for i = 1:nBlocksPerRep/2
    if contrastBlocks(i) == min(contrasts)
        contrastcol = [0 0 1];
    else
        contrastcol = [1 0 0];
    end
    startTime = baseNoiseD*(i-1);
    plot([startTime startTime + baseNoiseD],[contrastY contrastY],'Color',contrastcol,'LineWidth',2);
end
hold off;

title('Regular-spiking firing rate');
xlabel('Time from LED on/off (s)'); ylabel('Average z-scored firing rate');
legend({'','LED off','low contrast','high contrast'});


% plot hi mean fr - lo mean fr
contrast = repelem(contrastBlocks(1:4),baseNoiseD/binSize,1);
transition = repmat([true(1,1/binSize) false(1,(baseNoiseD-1)/binSize)],1,4)';
loMean = mean(sortedNormTrialFR(:,~transition & contrast==min(contrast)),2);
hiMean = mean(sortedNormTrialFR(:,~transition & contrast==max(contrast)),2);

figure; histogram(hiMean-loMean);
title('Regular-spiking change in FR (hi - lo)');


statTable(end+1).Comparison = 'RS unit FR across contrast';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('Low contrast:%f\nHigh contrast:%f\n(Median)',median(loMean),median(hiMean));
statTable(end).Spread = sprintf('Low contrast:%f\nHigh contrast:%f\n(IQR)',iqr(loMean),iqr(hiMean));
statTable(end).N = sprintf('%d units',length(loMean));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test';

[p,~,stats] = signrank(hiMean-loMean);

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(length(loMean)));
statTable(end).P = p;



% plot average wf and isi histogram of fs and rs unit
load(fullfile(dataPath,units{find(fastSpiking,1,'first')}));
wf = u.peakwaveform;
isi = 1000*diff(u.spikes);
figure; subplot(2,2,1); plot(1000*(0:(length(wf)-1))/sampleRate,wf);
title('Putative fast-spiking waveform'); xlabel('Time (ms)'), ylabel('uV');
subplot(2,2,2); histogram(isi,0:5:1000);
title('Putative fast-spiking ISI histogram'); xlabel('ISI (ms)'); ylabel('Count');

load(fullfile(dataPath,units{find(regularSpiking,1,'first')}));
wf = u.peakwaveform;
isi = 1000*diff(u.spikes);
subplot(2,2,3); plot(1000*(0:(length(wf)-1))/sampleRate,wf);
title('Putative regular-spiking waveform'); xlabel('time (ms)'), ylabel('uV');
subplot(2,2,4); histogram(isi,0:5:1000);
title('Putative regular-spiking ISI histogram'); xlabel('ISI (ms)'); ylabel('Count');

%% plot LN model fits
clearvars -except homebase statTable condFR fastSpiking regularSpiking

dataPath = fullfile(homebase,'_results');
filename = 'LNfits_final.mat';
load(fullfile(dataPath,filename));

newLNEquation = ops.model;

% STRF quality thresholds
strfSimilarityThreshold = 0.2;
strfReliabilityThreshold = 0.05;

% start analysis
noOptoLoGain = cellfun(@(X) X{1,1}(2)*X{1,1}(3),{lnResults.Params});
optoLoGain = cellfun(@(X) X{2,1}(2)*X{2,1}(3),{lnResults.Params});
noOptoHiGain = cellfun(@(X) X{1,2}(2)*X{1,2}(3),{lnResults.Params});
optoHiGain = cellfun(@(X) X{2,2}(2)*X{2,2}(3),{lnResults.Params});

noOptoCGC = noOptoLoGain./noOptoHiGain;
optoCGC = optoLoGain./optoHiGain;

SSTs = contains({lnResults.Line},'SOM');
similarSTRFUnits = [lnResults.STRFCorrelation] > strfSimilarityThreshold;
reliableSTRFUnits = [lnResults.SoundResponsiveP] < strfReliabilityThreshold;
goodUnits = ~unitsToRefit & similarSTRFUnits & reliableSTRFUnits;

% does CGC occur in the no-opto condition?
figure;
histogram(noOptoCGC(goodUnits),0:.5:15);
title('CGC ratio'); ylabel('Count'); xlabel('CGC ratio');

statTable(end+1).Comparison = 'Degree of contrast gain control in LED off';
statTable(end).Figure = '1i';
statTable(end).Center = sprintf('%f\n(Median)',median(noOptoCGC(goodUnits)));
statTable(end).Spread = sprintf('%f\n(IQR)',iqr(noOptoCGC(goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults.CellID}))),sum(goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(noOptoCGC(goodUnits),1);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

% does CGC fully compensate for contrast change?
statTable(end+1).Comparison = 'Degree of contrast gain control in LED off';
statTable(end).Figure = '1i';
statTable(end).Center = sprintf('%f\n(Median)',median(noOptoCGC(goodUnits)));
statTable(end).Spread = sprintf('%f\n(IQR)',iqr(noOptoCGC(goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults.CellID}))),sum(goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(noOptoCGC(goodUnits),3);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons




% among units that have CGC, does opto decrease CGC?
unitsWithCGC = noOptoCGC > 1;

% fit GLME model to opto CGC given no opto CGC and mouse line
NoOptoCGC = (noOptoCGC(goodUnits)');
Line = {lnResults(goodUnits).Line}';
OptoCGC = (optoCGC(goodUnits)');
glmeTable = table(NoOptoCGC,Line,OptoCGC);

mdl = fitglme(glmeTable,'OptoCGC ~ NoOptoCGC + Line + NoOptoCGC:Line');
% results: SST:CGC interaction is significant

statTable(end+1).Comparison = 'Generalized linear mixed-effects model:\nLEDonCGCratio ~ LEDoffCGCratio + MouseLine + (LEDoffCGCratio|MouseLine)';
statTable(end).Figure = '1j-k';
statTable(end).Center = [sprintf('Model Coefficients\nEstimate ± standard error\n[tstat(df), p-value]\n') ...
    sprintf('CGC ratio in LED off: %f±%f\nt(%d) = %f, p = %f\n', ...
    mdl.Coefficients{2,2},mdl.Coefficients{2,3},mdl.Coefficients{2,5}, ...
    mdl.Coefficients{2,4},mdl.Coefficients{2,6}) ...
    sprintf('Mouse Line (SST-Cre): %f±%f\nt(%d) = %f, p = %f\n', ...
    mdl.Coefficients{3,2},mdl.Coefficients{3,3},mdl.Coefficients{3,5}, ...
    mdl.Coefficients{3,4},mdl.Coefficients{3,6}) ...
    sprintf('CGC ratio in LED off|Mouse Line (CGC|SST): %f±%f\nt(%d) = %f, p = %f', ...
    mdl.Coefficients{4,2},mdl.Coefficients{4,3},mdl.Coefficients{4,5}, ...
    mdl.Coefficients{4,4},mdl.Coefficients{4,6})];
statTable(end).N = sprintf('%d units',mdl.NumObservations);
statTable(end).Test = 'Likelihood ratio test against model without interaction\nLEDonCGCratio ~ LEDoffCGCratio + MouseLine';
altmdl = fitglme(glmeTable,'OptoCGC ~ NoOptoCGC + Line');
stats = compare(altmdl,mdl);
statTable(end).Statistic = sprintf('Likelihood ratio test statistic (%d) = %f',stats{2,7},stats{2,6});
statTable(end).P = stats{2,8};



% plotting and post-hoc tests:
figure;
subplot(1,2,1);
hold on;
scatter(noOptoCGC(SSTs & goodUnits & unitsWithCGC),optoCGC(SSTs & goodUnits & unitsWithCGC),10,'filled','magenta');
xerr = std(noOptoCGC(SSTs & goodUnits & unitsWithCGC))/sqrt(sum(SSTs & goodUnits & unitsWithCGC));
yerr = std(optoCGC(SSTs & goodUnits & unitsWithCGC))/sqrt(sum(SSTs & goodUnits & unitsWithCGC));
errorbar(mean(noOptoCGC(SSTs & goodUnits & unitsWithCGC)),mean(optoCGC(SSTs & goodUnits & unitsWithCGC)),...
    yerr,yerr,xerr,xerr,'Color','black','LineWidth',1.5);
limits = [0 max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('CGC with opto off'); ylabel('CGC with opto on');
title('CGC change during SST suppression');

statTable(end+1).Comparison = 'Within-unit CGC ratio change during SST suppression';
statTable(end).Figure = '1j';
statTable(end).Center = sprintf('LED off: %f\nLED on: %f\nDifference: %f\n(Median)',...
    median(noOptoCGC(SSTs & goodUnits & unitsWithCGC)), median(optoCGC(SSTs & goodUnits & unitsWithCGC)),...
    median(noOptoCGC(SSTs & goodUnits & unitsWithCGC)-optoCGC(SSTs & goodUnits & unitsWithCGC)));
statTable(end).Spread = sprintf('LED off: %f\nLED on: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoCGC(SSTs & goodUnits & unitsWithCGC)), iqr(optoCGC(SSTs & goodUnits & unitsWithCGC)),...
    iqr(noOptoCGC(SSTs & goodUnits & unitsWithCGC)-optoCGC(SSTs & goodUnits & unitsWithCGC)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(SSTs).CellID}))),sum(SSTs & goodUnits & unitsWithCGC));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(noOptoCGC(SSTs & goodUnits & unitsWithCGC)-optoCGC(SSTs & goodUnits & unitsWithCGC));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & goodUnits & unitsWithCGC)));
statTable(end).P = p*2; % corrected for multiple comparisons


subplot(1,2,2);
hold on;
scatter(noOptoCGC(~SSTs & goodUnits & unitsWithCGC),optoCGC(~SSTs & goodUnits & unitsWithCGC),10,'filled','green');
xerr = std(noOptoCGC(~SSTs & goodUnits & unitsWithCGC))/sqrt(sum(~SSTs & goodUnits & unitsWithCGC));
yerr = std(optoCGC(~SSTs & goodUnits & unitsWithCGC))/sqrt(sum(~SSTs & goodUnits & unitsWithCGC));
errorbar(mean(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)),mean(optoCGC(~SSTs & goodUnits & unitsWithCGC)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [0 max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('CGC with opto off'); ylabel('CGC with opto on');
title('CGC change during PV suppression');

statTable(end+1).Comparison = 'Within-unit CGC ratio change during PV suppression';
statTable(end).Figure = '1k';
statTable(end).Center = sprintf('LED off: %f\nLED on: %f\nDifference: %f\n(Median)',...
    median(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)), median(optoCGC(~SSTs & goodUnits & unitsWithCGC)),...
    median(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)-optoCGC(~SSTs & goodUnits & unitsWithCGC)));
statTable(end).Spread = sprintf('LED off: %f\nLED on: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)), iqr(optoCGC(~SSTs & goodUnits & unitsWithCGC)),...
    iqr(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)-optoCGC(~SSTs & goodUnits & unitsWithCGC)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(~SSTs).CellID}))),sum(~SSTs & goodUnits & unitsWithCGC));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(noOptoCGC(~SSTs & goodUnits & unitsWithCGC)-optoCGC(~SSTs & goodUnits & unitsWithCGC));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & goodUnits & unitsWithCGC)));
statTable(end).P = p*2; % corrected for multiple comparisons



% bar plots showing change in individual units
% SSTs
figure; hold on;
plot(repmat([1 2],[sum(SSTs & goodUnits & unitsWithCGC) 1])',...
    [noOptoCGC(SSTs & goodUnits & unitsWithCGC);optoCGC(SSTs & goodUnits & unitsWithCGC)],'magenta','Marker','.');
% PVs
plot(repmat([3 4],[sum(~SSTs & goodUnits & unitsWithCGC) 1])',...
    [noOptoCGC(~SSTs & goodUnits & unitsWithCGC);optoCGC(~SSTs & goodUnits & unitsWithCGC)],'green','Marker','.');
hold off;
ylabel('CGC ratio');





% do regular- and fast-spiking units have CGC ratio > 1?
statTable(end+1).Comparison = 'Do fast-spiking single units exhibit CGC?';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('%f (Median)',median(noOptoCGC(goodUnits & fastSpiking)));
statTable(end).Spread = sprintf('%f (IQR)',iqr(noOptoCGC(goodUnits & fastSpiking)));
statTable(end).N = sprintf('%d',sum(goodUnits & fastSpiking));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test';
[p,~,stats] = signrank(noOptoCGC(goodUnits & fastSpiking),1,'method','approximate');
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodUnits & fastSpiking)));
statTable(end).P = p;

statTable(end+1).Comparison = 'Do regular-spiking single units exhibit CGC?';
statTable(end).Figure = 'N/A';
statTable(end).Center = sprintf('%f (Median)',median(noOptoCGC(goodUnits & regularSpiking)));
statTable(end).Spread = sprintf('%f (IQR)',iqr(noOptoCGC(goodUnits & regularSpiking)));
statTable(end).N = sprintf('%d',sum(goodUnits & regularSpiking));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test';
[p,~,stats] = signrank(noOptoCGC(goodUnits & regularSpiking),1,'method','approximate');
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodUnits & regularSpiking)));
statTable(end).P = p;
% results: regular-spiking units have CGC, fast-spiking units are approaching significance (probably because of being underpowered)

figure; hold on;
histogram(noOptoCGC(goodUnits & regularSpiking),0:16); histogram(noOptoCGC(goodUnits & fastSpiking),0:16);
legend({'Regular-spiking','fast-spiking'});
hold off;




% do the first two contrast blocks of SST LED on have similarly decreased CGC?
goodEarlyUnits = goodUnits & SSTs & unitsWithCGC & ~earlyLedUnitsToRefit & cellfun(@(X) any(X>strfSimilarityThreshold),{earlyResults.STRFCorrelation});
earlyLedLoGain = cellfun(@(X) X{1,1}(2)*X{1,1}(3),{earlyResults(goodEarlyUnits).Params});
earlyLedHiGain = cellfun(@(X) X{1,2}(2)*X{1,2}(3),{earlyResults(goodEarlyUnits).Params});

earlyLedCGC = earlyLedLoGain./earlyLedHiGain;


statTable(end+1).Comparison = 'Is CGC ratio similar in the first two SST suppression contrast blocks compared to the second two?';
statTable(end).Figure = 'S4b';
statTable(end).Center = sprintf('Late SST suppression: %f\nEarly SST suppression: %f\n(Median)',...
    median(optoCGC(goodEarlyUnits)),median(earlyLedCGC));
statTable(end).Spread = sprintf('Late SST suppression: %f\nEarly SST suppression: %f\n(IQR)', ...
    iqr(optoCGC(goodEarlyUnits)),iqr(earlyLedCGC));
statTable(end).N = sprintf('Late SST suppression: %d\nEarly SST suppression: %d',sum(goodEarlyUnits),length(earlyLedCGC));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(optoCGC(goodEarlyUnits)-earlyLedCGC);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodEarlyUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

statTable(end+1).Comparison = 'Is CGC ratio in the first two SST suppression contrast blocks decreased compared to no-LED control?';
statTable(end).Figure = 'S4b';
statTable(end).Center = sprintf('LED off: %f\nEarly SST suppression: %f\n(Median)',...
    median(noOptoCGC(goodEarlyUnits)),median(earlyLedCGC));
statTable(end).Spread = sprintf('LED off: %f\nEarly SST suppression: %f\n(IQR)', ...
    iqr(noOptoCGC(goodEarlyUnits)),iqr(earlyLedCGC));
statTable(end).N = sprintf('LED off: %d\nEarly SST suppression: %d',sum(goodEarlyUnits),length(earlyLedCGC));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoCGC(goodEarlyUnits)-earlyLedCGC);
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodEarlyUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons
% results: significant difference between led on and off,
% no difference between early and late led

% there's a ramping effect on SST firing rate suggesting neuropeptide presence (likely somatostatin)
% decrease in CGC early on in the ramp suggests that the effect is more likely driven by GABA than by somatostatin release
% (though this analysis can't confirm this)

% plot comparison between CGC in baseline, early, and late
baselineFoldChange = (noOptoCGC(goodEarlyUnits)-noOptoCGC(goodEarlyUnits))./noOptoCGC(goodEarlyUnits);
earlyFoldChange = (earlyLedCGC-noOptoCGC(goodEarlyUnits))./noOptoCGC(goodEarlyUnits);
lateFoldChange = (optoCGC(goodEarlyUnits)-noOptoCGC(goodEarlyUnits))./noOptoCGC(goodEarlyUnits);

figure; hold on;
plot(repelem(1:3,sum(goodEarlyUnits),1)',[baselineFoldChange;earlyFoldChange;lateFoldChange],'Marker','o','Color',[.3 .3 .3]);
errorbar(1:3,[mean(baselineFoldChange) mean(earlyFoldChange) mean(lateFoldChange)], ...
    [std(baselineFoldChange) std(earlyFoldChange) std(lateFoldChange)]./sqrt(length(lateFoldChange)),'Color',[0 0 0],'LineWidth',2);
hold off;
xticks([1 2 3]); xticklabels({'No LED','Early LED','Late LED'});
ylabel('CGC ratio fold change');


%% is depth related to CGC?
depthInfo = load(fullfile(dataPath,'session_layers.mat'));
granularDepth = cellfun(@(X) 25*(X-1),depthInfo.granularLayer,'UniformOutput',false);
granularDepth = vertcat(granularDepth{:});
for i = 1:length(depthInfo.sessionID)
    sessionUnits = contains({lnResults.CellID},depthInfo.sessionID(i));
    [lnResults(sessionUnits).GranularDepth] = deal(granularDepth(i,:));
end

rd = [[lnResults.Depth]' [lnResults.Depth]'] - vertcat(lnResults.GranularDepth);
infragranular = rd(:,2)' > 0; supragranular = rd(:,1)' < 0; granular = ~(infragranular | supragranular);

hold on;
scatter(ones(1,sum(goodUnits & supragranular)),noOptoCGC(goodUnits & supragranular),'filled','black');
errorbar(1,mean(noOptoCGC(goodUnits & supragranular)),std(noOptoCGC(goodUnits & supragranular))./sqrt(sum(goodUnits & supragranular)),'LineWidth',2);
scatter(2.*ones(1,sum(goodUnits & granular)),noOptoCGC(goodUnits & granular),'filled','black');
errorbar(2,mean(noOptoCGC(goodUnits & granular)),std(noOptoCGC(goodUnits & granular))./sqrt(sum(goodUnits & granular)),'LineWidth',2);
scatter(3.*ones(1,sum(goodUnits & infragranular)),noOptoCGC(goodUnits & infragranular),'filled','black');
errorbar(3,mean(noOptoCGC(goodUnits & infragranular)),std(noOptoCGC(goodUnits & infragranular))./sqrt(sum(goodUnits & infragranular)),'LineWidth',2);
hold off;
xticks([1 2 3]); xticklabels({'Supragranular','granular','infragranular'});
ylabel('CGC ratio');
title('CGC ratio across cortical depth');
% no difference across layers

statTable(end+1).Comparison = 'ANOVA for CGC strength across cortical layers';
statTable(end).Figure = 'S3b';
statTable(end).Center = 'n/a';
statTable(end).Spread = 'n/a';
statTable(end).N = sprintf('%d supragranular units\n%d granular units\n%d infragranular units', ...
    sum(goodUnits & supragranular),sum(goodUnits & granular),sum(goodUnits & infragranular));
statTable(end).Test = 'One-way ANOVA';

[aov,tbl] = anovan([noOptoCGC(goodUnits & supragranular) noOptoCGC(goodUnits & granular) noOptoCGC(goodUnits & infragranular)], ...
    {[ones(1,sum(goodUnits & supragranular)) 2.*ones(1,sum(goodUnits & granular)) 3.*ones(1,sum(goodUnits & infragranular))]});

statTable(end).Statistic = sprintf('F = %f',tbl{2,6});
statTable(end).EffectSize = sprintf('η^2 = %f',tbl{2,2});
statTable(end).P = tbl{2,7};



%% what exactly does SST inhibition affect?
% does SST inhibition affect low contrast, high contrast, or both?
figure;
subplot(1,2,1);
scatter(noOptoLoGain(SSTs & goodUnits), optoLoGain(SSTs & goodUnits),10,'filled','blue');
hold on;
plot([0 50],[0 50],'black');
hold off;
title(sprintf('SST low contrast, p = %.4f',...
    signrank(noOptoLoGain(SSTs & goodUnits)-optoLoGain(SSTs & goodUnits))));
xlabel('Gain with opto off'); ylabel('Gain with opto on');

subplot(1,2,2);
scatter(noOptoHiGain(SSTs & goodUnits), optoHiGain(SSTs & goodUnits),10,'filled','red');
hold on;
plot([0 40],[0 40],'black');
hold off;
title(sprintf('SST high contrast, p = %.4f',...
    signrank(noOptoHiGain(SSTs & goodUnits)-optoHiGain(SSTs & goodUnits))));
xlabel('Gain with opto off'); ylabel('Gain with opto on');
% no effect during low or high contrast.

statTable(end+1).Comparison = 'Within-unit change in low-contrast gain during SST suppression';
statTable(end).Figure = '2a';
statTable(end).Center = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(Median)',...
    median(noOptoLoGain(SSTs & goodUnits)),median(optoLoGain(SSTs & goodUnits)),...
    median(noOptoLoGain(SSTs & goodUnits)-optoLoGain(SSTs & goodUnits)));
statTable(end).Spread = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(IQR)',...
    iqr(noOptoLoGain(SSTs & goodUnits)),iqr(optoLoGain(SSTs & goodUnits)),...
    iqr(noOptoLoGain(SSTs & goodUnits)-optoLoGain(SSTs & goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(SSTs).CellID}))),sum(SSTs & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoLoGain(SSTs & goodUnits)-optoLoGain(SSTs & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

statTable(end+1).Comparison = 'Within-unit change in high-contrast gain during SST suppression';
statTable(end).Figure = '2a';
statTable(end).Center = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(Median)',...
    median(noOptoHiGain(SSTs & goodUnits)),median(optoHiGain(SSTs & goodUnits)),...
    median(noOptoHiGain(SSTs & goodUnits)-optoHiGain(SSTs & goodUnits)));
statTable(end).Spread = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(IQR)',...
    iqr(noOptoHiGain(SSTs & goodUnits)),iqr(optoHiGain(SSTs & goodUnits)),...
    iqr(noOptoHiGain(SSTs & goodUnits)-optoHiGain(SSTs & goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(SSTs).CellID}))),sum(SSTs & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoHiGain(SSTs & goodUnits)-optoHiGain(SSTs & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons



% does PV inhibition affect low contrast, high contrast, or both?
figure;
subplot(1,2,1);
scatter(noOptoLoGain(~SSTs & goodUnits), optoLoGain(~SSTs & goodUnits),10,'filled','blue');
hold on;
plot([0 70],[0 70],'black');
hold off;
title(sprintf('PV low contrast, p = %.4f',...
    signrank(noOptoLoGain(~SSTs & goodUnits)-optoLoGain(~SSTs & goodUnits))));
xlabel('Gain with opto off'); ylabel('Gain with opto on');

subplot(1,2,2);
scatter(noOptoHiGain(~SSTs & goodUnits), optoHiGain(~SSTs & goodUnits),10,'filled','red');
hold on;
plot([0 40],[0 40],'black');
hold off;
title(sprintf('PV high contrast, p = %.4f',...
    signrank(noOptoHiGain(~SSTs & goodUnits)-optoHiGain(~SSTs & goodUnits))));
xlabel('Gain with opto off'); ylabel('Gain with opto on');

statTable(end+1).Comparison = 'Within-unit change in low-contrast gain during PV suppression';
statTable(end).Figure = '2b';
statTable(end).Center = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(Median)',...
    median(noOptoLoGain(~SSTs & goodUnits)),median(optoLoGain(~SSTs & goodUnits)),...
    median(noOptoLoGain(~SSTs & goodUnits)-optoLoGain(~SSTs & goodUnits)));
statTable(end).Spread = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(IQR)',...
    iqr(noOptoLoGain(~SSTs & goodUnits)),iqr(optoLoGain(~SSTs & goodUnits)),...
    iqr(noOptoLoGain(~SSTs & goodUnits)-optoLoGain(~SSTs & goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(~SSTs).CellID}))),sum(~SSTs & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoLoGain(~SSTs & goodUnits)-optoLoGain(~SSTs & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

statTable(end+1).Comparison = 'Within-unit change in high-contrast gain during PV suppression';
statTable(end).Figure = '2b';
statTable(end).Center = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(Median)',...
    median(noOptoHiGain(~SSTs & goodUnits)),median(optoHiGain(~SSTs & goodUnits)),...
    median(noOptoHiGain(~SSTs & goodUnits)-optoHiGain(~SSTs & goodUnits)));
statTable(end).Spread = sprintf('LED off:%f\nLED on:%f\nDifference:%f\n(IQR)',...
    iqr(noOptoHiGain(~SSTs & goodUnits)),iqr(optoHiGain(~SSTs & goodUnits)),...
    iqr(noOptoHiGain(~SSTs & goodUnits)-optoHiGain(~SSTs & goodUnits)));
statTable(end).N = sprintf('%d mice\n%d units',...
    length(unique(cellfun(@(X) string(X(1:5)),{lnResults(~SSTs).CellID}))),sum(~SSTs & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoHiGain(~SSTs & goodUnits)-optoHiGain(~SSTs & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons


% so what does drive CGC decrease during SST suppression?
figure;
pVals = nan(4,2);
% sst
mdl1 = fitlm(noOptoLoGain(SSTs & goodUnits),optoLoGain(SSTs & goodUnits)-noOptoLoGain(SSTs & goodUnits));
pVals(1,:) = mdl1.Coefficients.pValue;
subplot(2,2,1); hold on; plot(mdl1);
scatter(noOptoLoGain(SSTs & goodUnits),optoLoGain(SSTs & goodUnits)-noOptoLoGain(SSTs & goodUnits),'filled','MarkerFaceColor',[0 0 1]);
hold off;
title('Low contrast gain change by initial gain (SST suppression)');
ylabel('Δ gain (LED on - off)'); xlabel('Initial gain');
mdl2 = fitlm(noOptoHiGain(SSTs & goodUnits),optoHiGain(SSTs & goodUnits)-noOptoHiGain(SSTs & goodUnits));
pVals(2,:) = mdl2.Coefficients.pValue;
subplot(2,2,2); hold on; plot(mdl2);
scatter(noOptoHiGain(SSTs & goodUnits),optoHiGain(SSTs & goodUnits)-noOptoHiGain(SSTs & goodUnits),'filled','MarkerFaceColor',[1 0 0]);
hold off;
title('High contrast gain change by initial gain (SST suppression)');
ylabel('Δ gain (LED on - off)'); xlabel('Initial gain');
% pv
mdl3 = fitlm(noOptoLoGain(~SSTs & goodUnits),optoLoGain(~SSTs & goodUnits)-noOptoLoGain(~SSTs & goodUnits));
pVals(3,:) = mdl3.Coefficients.pValue;
subplot(2,2,3); hold on; plot(mdl3);
scatter(noOptoLoGain(~SSTs & goodUnits),optoLoGain(~SSTs & goodUnits)-noOptoLoGain(~SSTs & goodUnits),'filled','MarkerFaceColor',[0 0 1]);
hold off;
title('Low contrast gain change by initial gain (PV suppression)');
ylabel('Δ gain (LED on - off)'); xlabel('Initial gain');
mdl4 = fitlm(noOptoHiGain(~SSTs & goodUnits),optoHiGain(~SSTs & goodUnits)-noOptoHiGain(~SSTs & goodUnits));
pVals(4,:) = mdl4.Coefficients.pValue;
subplot(2,2,4); hold on; plot(mdl4);
scatter(noOptoHiGain(~SSTs & goodUnits),optoHiGain(~SSTs & goodUnits)-noOptoHiGain(~SSTs & goodUnits),'filled','MarkerFaceColor',[1 0 0]);
hold off;
title('High contrast gain change by initial gain (PV suppression)');
ylabel('Δ gain (LED on - off)'); xlabel('Initial gain');
% results: intercept and slope are significant for SST suppression at low and high contrast,
% but only intercept is significant for PV suppression in both contrasts

% find x-intercepts of linear regression models 
% sst
mdl11 = fitlm(optoLoGain(SSTs & goodUnits)-noOptoLoGain(SSTs & goodUnits),noOptoLoGain(SSTs & goodUnits));
pVals(1,end+1) = mdl11.Coefficients.pValue(1);
mdl12 = fitlm(optoHiGain(SSTs & goodUnits)-noOptoHiGain(SSTs & goodUnits),noOptoHiGain(SSTs & goodUnits));
pVals(2,end) = mdl12.Coefficients.pValue(1);
% pv
mdl13 = fitlm(optoLoGain(~SSTs & goodUnits)-noOptoLoGain(~SSTs & goodUnits),noOptoLoGain(~SSTs & goodUnits));
pVals(3,end) = mdl13.Coefficients.pValue(1);
mdl14 = fitlm(optoHiGain(~SSTs & goodUnits)-noOptoHiGain(~SSTs & goodUnits),noOptoHiGain(~SSTs & goodUnits));
pVals(4,end) = mdl14.Coefficients.pValue(1);

statTable(end+1).Comparison = 'Gain change from SST but not PV suppression depends on initial gain.';
statTable(end).Figure = '2c-d';
statTable(end).Center = sprintf(['Intercept (SST, low gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (SST, high gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (PV, low gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (PV, high gain): %f Slope: %f X-intercept: %f\n(Estimate)'],...
    mdl1.Coefficients{"(Intercept)","Estimate"},mdl1.Coefficients{"x1","Estimate"},mdl11.Coefficients{"(Intercept)","Estimate"}, ...
    mdl2.Coefficients{"(Intercept)","Estimate"},mdl2.Coefficients{"x1","Estimate"},mdl12.Coefficients{"(Intercept)","Estimate"}, ...
    mdl3.Coefficients{"(Intercept)","Estimate"},mdl3.Coefficients{"x1","Estimate"},mdl13.Coefficients{"(Intercept)","Estimate"}, ...
    mdl4.Coefficients{"(Intercept)","Estimate"},mdl4.Coefficients{"x1","Estimate"},mdl14.Coefficients{"(Intercept)","Estimate"});
statTable(end).Spread = sprintf(['Intercept (SST, low gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (SST, high gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (PV, low gain): %f Slope: %f X-intercept: %f\n' ...
    'Intercept (PV, high gain): %f Slope: %f X-intercept: %f\n(Standard error)'],...
    mdl1.Coefficients{"(Intercept)","SE"},mdl1.Coefficients{"x1","SE"},mdl11.Coefficients{"(Intercept)","SE"}, ...
    mdl2.Coefficients{"(Intercept)","SE"},mdl2.Coefficients{"x1","SE"},mdl12.Coefficients{"(Intercept)","SE"}, ...
    mdl3.Coefficients{"(Intercept)","SE"},mdl3.Coefficients{"x1","SE"},mdl13.Coefficients{"(Intercept)","SE"}, ...
    mdl4.Coefficients{"(Intercept)","SE"},mdl4.Coefficients{"x1","SE"},mdl14.Coefficients{"(Intercept)","SE"});
statTable(end).N = sprintf('SST units: %d\nPV units: %d',sum(SSTs & goodUnits),sum(~SSTs & goodUnits));
statTable(end).Test = 'Linear regression model (Estimates FDR corrected for multiple comparisons)'; % ALLOWED
%q = reshape(mafdr(pVals(:),'BHFDR',true),4,2);
statTable(end).Statistic = sprintf(['F-statistic vs. constant model; p-value\n' ...
    'SST, low gain: %f; %f\nSST, high gain: %f; %f\nPV, low gain: %f; %f\nPV, high gain: %f; %f'], ...
    mdl1.ModelFitVsNullModel.Fstat,mdl1.ModelFitVsNullModel.Pvalue, ...
    mdl2.ModelFitVsNullModel.Fstat,mdl2.ModelFitVsNullModel.Pvalue, ...
    mdl3.ModelFitVsNullModel.Fstat,mdl3.ModelFitVsNullModel.Pvalue, ...
    mdl4.ModelFitVsNullModel.Fstat,mdl4.ModelFitVsNullModel.Pvalue);
statTable(end).EffectSize = sprintf('SST, low gain: r^2 = %f\nSST, high gain: r^2 = %f\nPV, low gain: r^2 = %f,\nPV, high gain: r^2 = %f',...
    mdl1.Rsquared.Adjusted,mdl2.Rsquared.Adjusted,mdl3.Rsquared.Adjusted,mdl4.Rsquared.Adjusted);
statTable(end).P = pVals*2; % corrected for multiple comparisons



% simulate gain changes using the model fit on SST suppression
% test to see if it results in CGC decrease of PV units
simLoGain = predict(mdl1,noOptoLoGain(~SSTs & goodUnits)') + noOptoLoGain(~SSTs & goodUnits)';
simHiGain = predict(mdl2,noOptoHiGain(~SSTs & goodUnits)') + noOptoHiGain(~SSTs & goodUnits)';
simCGC = simLoGain./simHiGain;

subplot(1,2,1); hold on;
scatter(noOptoCGC(~SSTs & goodUnits),simCGC','filled','MarkerFaceColor','magenta');
limits = [0 max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
xerr = std(noOptoCGC(~SSTs & goodUnits))/sqrt(sum(~SSTs & goodUnits));
yerr = std(simCGC)/sqrt(length(simCGC));
errorbar(mean(noOptoCGC(~SSTs & goodUnits)),mean(simCGC),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
hold off;
title('Simulated SST units');
xlabel('CGC ratio (PV-Cre line)'); ylabel('CGC ratio after simulated SST suppression');

statTable(end+1).Comparison = 'Does simulating gain changes observed in SST suppression cause decreased CGC?';
statTable(end).Figure = '2f';
statTable(end).Center = sprintf('Baseline (PV units): %f\nSST simulation: %f\nDifference: %f\n(Median)',...
    median(noOptoCGC(~SSTs & goodUnits)),median(simCGC),median(noOptoCGC(~SSTs & goodUnits)-simCGC'));
statTable(end).Spread = sprintf('Baseline (PV units): %f\nSST simulation: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoCGC(~SSTs & goodUnits)),iqr(simCGC),iqr(noOptoCGC(~SSTs & goodUnits)-simCGC'));
statTable(end).N = sprintf('Baseline (PV units): %d\nSST simulation: %d',sum(goodEarlyUnits),length(earlyLedCGC));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoCGC(~SSTs & goodUnits)-simCGC');
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodEarlyUnits)));
statTable(end).P = p;
% results: it does decrease CGC


% as a negative control, take SST unit baselines and simulate PV-like gain change
simLoGain = predict(mdl3,noOptoLoGain(SSTs & goodUnits)') + noOptoLoGain(SSTs & goodUnits)';
simHiGain = predict(mdl4,noOptoHiGain(SSTs & goodUnits)') + noOptoHiGain(SSTs & goodUnits)';
simCGC = simLoGain./simHiGain;

subplot(1,2,2); hold on;
scatter(noOptoCGC(SSTs & goodUnits),simCGC','filled','MarkerFaceColor','green');
limits = [0 max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
xerr = std(noOptoCGC(SSTs & goodUnits))/sqrt(sum(SSTs & goodUnits));
yerr = std(simCGC)/sqrt(length(simCGC));
errorbar(mean(noOptoCGC(SSTs & goodUnits)),mean(simCGC),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
hold off;
title('Simulated PV units');
xlabel('CGC ratio (SST-Cre line)'); ylabel('CGC ratio after simulated PV suppression');

statTable(end+1).Comparison = 'Does simulating gain changes observed in PV suppression cause decreased CGC?';
statTable(end).Figure = '2g';
statTable(end).Center = sprintf('Baseline (SST units): %f\nPV simulation: %f\nDifference: %f\n(Median)',...
    median(noOptoCGC(SSTs & goodUnits)),median(simCGC),median(noOptoCGC(SSTs & goodUnits)-simCGC'));
statTable(end).Spread = sprintf('Baseline (SST units): %f\nPV simulation: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoCGC(SSTs & goodUnits)),iqr(simCGC),iqr(noOptoCGC(SSTs & goodUnits)-simCGC'));
statTable(end).N = sprintf('Baseline (SST units): %d\nPV simulation: %d',sum(goodEarlyUnits),length(earlyLedCGC));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoCGC(SSTs & goodUnits)-simCGC');
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(goodEarlyUnits)));
statTable(end).P = p;


%% does minimum firing rate change across either mouse line?
clearvars -except statTable lnResults similarSTRFUnits reliableSTRFUnits SSTs newLNEquation condFR fastSpiking regularSpiking noOptoCGC optoCGC goodUnits
wellFitUnits = goodUnits;

% estimate baseline firing rate by picking the minimum FR of the unit
% (for units with minimum firing rates > 0)
noOptoLoBaseline = nan(1,length(lnResults));
noOptoHiBaseline = noOptoLoBaseline; optoLoBaseline = noOptoLoBaseline; optoHiBaseline = noOptoLoBaseline;
for i = 1:length(lnResults)
    try
        noOptoLoBaseline(i) = min(lnResults(i).test_data(1).y{1});
        noOptoHiBaseline(i) = min(lnResults(i).test_data(1).y{2});
        optoLoBaseline(i) = min(lnResults(i).test_data(2).y{1});
        optoHiBaseline(i) = min(lnResults(i).test_data(2).y{2});
    catch
    end
end

% calculate simple change in min FR across contrasts
noOptoBaselineAdaptation = noOptoLoBaseline - noOptoHiBaseline;


% tried including units with min fr of 0, same results except for more Inf, -Inf, and NaN

% replacing 0s with an arbitrary small number:
% noOptoLoBaseline(noOptoLoBaseline==0) = 0.1;
% noOptoHiBaseline(noOptoHiBaseline==0) = 0.1;
% optoLoBaseline(optoLoBaseline==0) = 0.1;
% optoHiBaseline(optoHiBaseline==0) = 0.1;
% tried replacing 0s with a small positive number, same results as excluding 0s

% excluding 0s:
goodUnits = ~any([noOptoLoBaseline;noOptoHiBaseline;optoLoBaseline;optoHiBaseline]==0,1);

figure; histogram(noOptoBaselineAdaptation(similarSTRFUnits & reliableSTRFUnits & goodUnits));

statTable(end+1).Comparison = 'Change in minimum firing rate across contrasts';
statTable(end).Figure = '3b';
statTable(end).Center = sprintf('Minimum FR low contrast (spikes/sec): %f\nMinimum FR high contrast (spikes/sec): %f\nDifference: %f\n(Median)',...
    median(noOptoLoBaseline(similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(noOptoHiBaseline(similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoBaselineAdaptation(similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Minimum FR low contrast (spikes/sec): %f\nMinimum FR high contrast (spikes/sec): %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoLoBaseline(similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(noOptoHiBaseline(similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoBaselineAdaptation(similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoBaselineAdaptation(similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p;
% results: min FR is a bit higher in low contrast

% is there any correlation between CGC ratio and baseline adaptation?
% calculate log baseline ratio: above zero means min FR is higher in low contrast
noOptoBaselineAdaptation = log(noOptoLoBaseline ./ noOptoHiBaseline);
optoBaselineAdaptation = log(optoLoBaseline ./ optoHiBaseline);

scatter(noOptoCGC(goodUnits & wellFitUnits),noOptoBaselineAdaptation(goodUnits & wellFitUnits),'filled');
title('Relationship between CGC strength and baseline adaptation');
xlabel('CGC ratio'); ylabel('Baseline adaptation (log(lo:hi))');

statTable(end+1).Comparison = 'Relationship between CGC ratio and baseline adaptation';
statTable(end).Figure = '3e';
statTable(end).Center = 'N/A';
statTable(end).Spread = 'N/A';
statTable(end).N = sprintf('%d units',sum(goodUnits & wellFitUnits));
statTable(end).Test = 'Spearmans rank correlation';
[rho,pval] = corr(noOptoCGC(goodUnits & wellFitUnits)',noOptoBaselineAdaptation(goodUnits & wellFitUnits)','Type','Spearman');
statTable(end).Statistic = sprintf('Rho = %f',rho);
statTable(end).EffectSize = 'N/A';
statTable(end).P = pval; 
% there's a fairly strong relationship between baseline adaptation and CGC
% this does not support the hypothesis that baseline adaptation helps regulate firing rate across contrast to compensate for incomplete CGC;
% if anything, it suggests that baseline adaptation may be a function of CGC

% in that case, why does PV suppression affect baseline adaptation?

% plot relationship between CGC change during SST suppression and change in baseline adaptation
figure;
subplot(1,2,1);
scatter(optoCGC(SSTs & goodUnits & wellFitUnits)-noOptoCGC(SSTs & goodUnits & wellFitUnits),...
    optoBaselineAdaptation(SSTs & goodUnits & wellFitUnits)-noOptoBaselineAdaptation(SSTs & goodUnits & wellFitUnits),'filled','MarkerFaceColor','magenta');
title('SST suppression'); xlabel('Change in CGC (LED on - off)'); ylabel('Change in baseline adaptation (LED on - off)');
mdl1 = fitlm((optoCGC(SSTs & goodUnits & wellFitUnits)-noOptoCGC(SSTs & goodUnits & wellFitUnits))',...
    (optoBaselineAdaptation(SSTs & goodUnits & wellFitUnits)-noOptoBaselineAdaptation(SSTs & goodUnits & wellFitUnits))');
hold on; plot(mdl1);
% significant correlation, meaning baseline adaptation is at least partially driven by CGC

% same for PV suppression
subplot(1,2,2);
scatter(optoCGC(~SSTs & goodUnits & wellFitUnits)-noOptoCGC(~SSTs & goodUnits & wellFitUnits),...
    optoBaselineAdaptation(~SSTs & goodUnits & wellFitUnits)-noOptoBaselineAdaptation(~SSTs & goodUnits & wellFitUnits),'filled','MarkerFaceColor','green');
title('PV suppression'); xlabel('Change in CGC (LED on - off)'); ylabel('Change in baseline adaptation (LED on - off)');
mdl2 = fitlm((optoCGC(~SSTs & goodUnits & wellFitUnits)-noOptoCGC(~SSTs & goodUnits & wellFitUnits))',...
    (optoBaselineAdaptation(~SSTs & goodUnits & wellFitUnits)-noOptoBaselineAdaptation(~SSTs & goodUnits & wellFitUnits))');
hold on; plot(mdl2);
% no relationship at all - meaning, however PV suppression impacts baseline adaptation, it's not via CGC-related mechanisms

statTable(end+1).Comparison = 'SST and PV inactivation effects on CGC-baseline adaptation relationship';
statTable(end).Figure = '3f-g';
statTable(end).Center = sprintf('SST inactivation Intercept: %f Slope: %f\nPV inactivation Intercept: %f Slope: %f\n(Estimate)',...
    mdl1.Coefficients{1,1},mdl1.Coefficients{2,1},mdl2.Coefficients{1,1},mdl2.Coefficients{2,1});
statTable(end).Spread = sprintf('SST inactivation Intercept: %f Slope: %f\nPV inactivation Intercept: %f Slope: %f\n(SE)', ...
    mdl1.Coefficients{1,2},mdl1.Coefficients{2,2},mdl2.Coefficients{1,2},mdl2.Coefficients{2,2});
statTable(end).N = sprintf('SST: %d units\nPV: %d units',sum(SSTs & goodUnits & wellFitUnits),sum(~SSTs & goodUnits & wellFitUnits));
statTable(end).Test = 'Linear regression model';

statTable(end).Statistic = sprintf('F-statistic vs constant model\nSST: %f p = %f\nPV: %f p = %f',...
    mdl1.ModelFitVsNullModel.Fstat,mdl1.ModelFitVsNullModel.Pvalue,mdl2.ModelFitVsNullModel.Fstat,mdl2.ModelFitVsNullModel.Pvalue);
statTable(end).EffectSize = sprintf('SST: r^2 = %f\nPV: r^2 = %f',mdl1.Rsquared.Adjusted,mdl2.Rsquared.Adjusted);
statTable(end).P = [mdl1.Coefficients{:,4}';mdl2.Coefficients{:,4}'];







% does opto affect baseline adaptation?
figure;
subplot(1,2,1);
hold on;
scatter(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','magenta');
xerr = std(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('log(lo:hi) with opto off'); ylabel('log(lo:hi) with opto on');
title('log-ratio of min FR between contrasts across SST suppression');

statTable(end+1).Comparison = 'Change in baseline adaptation during SST suppression';
statTable(end).Figure = '3c';
statTable(end).Center = sprintf('Log-ratio of min FR (lo:hi) with opto off: %f\nLog-ratio of min FR (lo:hi) with opto on: %f\nDifference: %f\n(Median)',...
    median(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Log-ratio of min FR (lo:hi) with opto off: %f\nLog-ratio of min FR (lo:hi) with opto on: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(noOptoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoBaselineAdaptation(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

subplot(1,2,2);
hold on;
scatter(noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','green');
xerr = std(noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('log(lo:hi) with opto off'); ylabel('log(lo:hi) with opto on');
title('log-ratio of min FR between contrasts across PV suppression');

statTable(end+1).Comparison = 'Change in baseline adaptation during PV suppression';
statTable(end).Figure = '3d';
statTable(end).Center = sprintf('Log-ratio of min FR (lo:hi) with opto off: %f\nLog-ratio of min FR (lo:hi) with opto on: %f\nDifference: %f\n(Median)',...
    median(noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Log-ratio of min FR (lo:hi) with opto off: %f\nLog-ratio of min FR (lo:hi) with opto on: %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(optoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    noOptoBaselineAdaptation(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons
% results: PV suppression slightly increases baseline adaptation
% no effect of SST suppression

% interestingly, PV changes more than can be explained with multiplicative min FR increase;
% the ratio between low and high increases during PV suppression


% does PV or SST suppression affect baseline firing rate within contrast?
% SST
figure;
subplot(1,2,1);
hold on;
scatter(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','blue');
xerr = std(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('lo baseline with opto off'); ylabel('lo baseline with opto on');
title('low contrast baseline change during SST suppression');

statTable(end+1).Comparison = 'Change in minimum firing rate within lo contrast with and without SST suppression';
statTable(end).Figure = 'S5a';
statTable(end).Center = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(Median)',...
    median(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p;



subplot(1,2,2);
hold on;
scatter(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','red');
xerr = std(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('hi baseline with opto off'); ylabel('hi baseline with opto on');
title('high contrast baseline change during SST suppression');

statTable(end+1).Comparison = 'Change in minimum firing rate within hi contrast with and without SST suppression';
statTable(end).Figure = 'S5a';
statTable(end).Center = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(Median)',...
    median(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p;



% PV
figure;
subplot(1,2,1);
hold on;
scatter(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','blue');
xerr = std(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('lo baseline with opto off'); ylabel('lo baseline with opto on');
title('low contrast baseline change during PV suppression');

statTable(end+1).Comparison = 'Change in minimum firing rate within lo contrast with and without PV suppression';
statTable(end).Figure = 'S5b';
statTable(end).Center = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(Median)',...
    median(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoLoBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p;



subplot(1,2,2);
hold on;
scatter(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','red');
xerr = std(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('hi baseline with opto off'); ylabel('hi baseline with opto on');
title('high contrast baseline change during PV suppression');

statTable(end+1).Comparison = 'Change in minimum firing rate within hi contrast with and without PV suppression';
statTable(end).Figure = 'S5b';
statTable(end).Center = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(Median)',...
    median(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Minimum FR opto off (spikes/sec): %f\nMinimum FR opto on (spikes/sec): %f\nDifference: %f\n(IQR)', ...
    iqr(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test';
[p,~,stats] = signrank(noOptoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    optoHiBaseline(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p;
% results: both SST and PV suppression increase baseline firing rate within contrast condition






% for PV, does the opto off/on ratio increase more in low contrast than in high?
logLoContrastChange = log(optoLoBaseline ./ noOptoLoBaseline);
logHiContrastChange = log(optoHiBaseline ./ noOptoHiBaseline);

figure;
hold on;
scatter(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','green');
xerr = std(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('log(min FR PV suppression:min FR no LED) (low contrast)'); ylabel('log(min FR PV suppression:min FR no LED) (high contrast)');
title('larger log-ratio increase of min FR by opto in low contrast than in high contrast');

statTable(end+1).Comparison = 'Amount of PV suppression effects in high vs low contrast';
statTable(end).Figure = 'S5e';
statTable(end).Center = sprintf('Log-ratio of min FR (opto on:opto off) in lo contrast: %f\nLog-ratio of min FR in high contrast: %f\nDifference: %f\n(Median)',...
    median(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Log-ratio of min FR (opto on:opto off) in lo contrast: %f\nLog-ratio of min FR in high contrast: %f\nDifference: %f\n(IQR)', ...
    iqr(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(logLoContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(~SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons

% results: in opto, low contrast min FR increases more than high contrast min FR



% negative control for SST:
figure;
hold on;
scatter(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),...
    logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits),10,'filled','magenta');
xerr = std(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
yerr = std(logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits))/...
    sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
errorbar(mean(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    mean(logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),yerr,yerr,xerr,xerr,...
    'Color','black','LineWidth',1.5);
limits = [min([xlim ylim]) max([xlim ylim])];
ylim(limits); xlim(limits);
plot(limits,limits,'Color',[0 0 0]);
hold off;
xlabel('log(min FR SST suppression:min FR no LED) (low contrast)'); ylabel('log(min FR SST suppression:min FR no LED) (high contrast)');
title('no change in lo-min-FR:hi-min-FR by SST suppression');



statTable(end+1).Comparison = 'Amount of SST suppression effects in high vs low contrast';
statTable(end).Figure = 'S5d';
statTable(end).Center = sprintf('Log-ratio of min FR (opto on:opto off) in lo contrast: %f\nLog-ratio of min FR in high contrast: %f\nDifference: %f\n(Median)',...
    median(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    median(logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    median(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).Spread = sprintf('Log-ratio of min FR (opto on:opto off) in lo contrast: %f\nLog-ratio of min FR in high contrast: %f\nDifference: %f\n(IQR)', ...
    iqr(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)), ...
    iqr(logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)),...
    iqr(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).N = sprintf('%d units',sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Test = 'Two-sided Wicoxon paired sign-rank test (FDR corrected for multiple comparisons)';
[p,~,stats] = signrank(logLoContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)-...
    logHiContrastChange(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits));
statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval, stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',stats.zval/sqrt(sum(SSTs & similarSTRFUnits & reliableSTRFUnits & goodUnits)));
statTable(end).P = p*2; % corrected for multiple comparisons
% results: no difference in high vs low contrast min FR adaptation during SST suppression