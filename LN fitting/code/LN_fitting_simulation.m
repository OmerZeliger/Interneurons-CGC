homebase = fileparts(fileparts(which('LN_fitting_simulation')));
addpath(fullfile(homebase,'code','_functions'));
statTable = struct([]);

%% generate synthetic data for fitting
rng(1997);
newLNEquation = @(a,x)a(1)+(a(3).*exp(a(2).*x));

% load in real linear drive and firing rate from some neurons
dataPath = fullfile(homebase,'./_results');

files = {dir(dataPath).name};
resultsFiles = files(endsWith(files,'noLED.mat'));

pairedFiles = cellfun(@(X) [X(1:end-9) 'LED.mat'],resultsFiles, 'UniformOutput', false);
if any(~ismember(pairedFiles,files))
    warning('Some cells are missing fits for led off');
    resultsFiles(~ismember(pairedFiles,files)) = [];
end

cells = randperm(length(resultsFiles));
LDexamples = cell(2,2,10);
for i = 1:size(LDexamples,3)
    cellID = cells(i);
    fileName = fullfile(dataPath,resultsFiles{cellID});

    % load data
    data = load(fileName);
    unit = load(fullfile(homebase,data.ops.infile));

    opto_data = load([fileName(1:end-9) 'LED.mat']);
    opto_unit = load(fullfile(homebase,opto_data.ops.infile));

    no_optoLD = data.res.strf_fit.pred;
    optoLD = opto_data.res.strf_fit.pred;

    contrast = cleanResample(data.ops.order_r(:,1)',unit.stimInfo.baseNoiseD,unit.stimInfo.chordDuration)';
    led = cleanResample(data.ops.order_r(:,2)',unit.stimInfo.baseNoiseD,unit.stimInfo.chordDuration)';
    contrasts = unique(contrast);

    tmp = [ones(1,data.ops.fs*0.6) zeros(1,data.ops.fs*(data.ops.blockLength-0.6))];
    trans = repmat(tmp,1,length(data.ops.include)/length(tmp))';

    tmp = [ones(1,data.ops.fs*(2*data.ops.blockLength)) zeros(1,data.ops.fs*(2*data.ops.blockLength))];
    ledtrans = repmat(tmp,1,length(data.ops.include)/length(tmp))';
    trans = trans | ledtrans;

    LDexamples(:,:,i) = {no_optoLD(contrast==contrasts(1) & ~led & ~trans) optoLD(contrast==contrasts(1) & led & ~trans);...
        no_optoLD(contrast==contrasts(2) & ~led & ~trans) optoLD(contrast==contrasts(2) & led & ~trans)};
end
LDexamples = LDexamples(:);

binSize = 1/data.ops.fs;

% add some noise to linear drive (levels vary)
noisyLD = cell(size(LDexamples,1),11);
noiseAdded = nan(size(noisyLD));
for i = 1:length(LDexamples)
    for j = 1:size(noisyLD,2)
        noisyLD{i,j} = LDexamples{i} + normrnd(0,(j-1)*std(LDexamples{i})/3,size(LDexamples{i}));
        noiseAdded(i,j) = (j-1)/10;
    end
end
noisyLD = noisyLD'; noisyLD = noisyLD(:);
LDexamples = repelem(LDexamples,length(noisyLD)/length(LDexamples),1);
noiseAdded = noiseAdded'; noiseAdded = noiseAdded(:);

%% determine nonlinearities appropriate to the data and create fake spike counts
nlExamples = nan(length(noisyLD),3);
nlHigherGain = nlExamples;
a1Range = [0 5]; a2Range = [0.3 10]; a3Range = [0.3 50];
fakeSpikes = cell(size(noisyLD));
fakeHigherGainSpikes = fakeSpikes;
for i = 1:numel(fakeSpikes)
    % create some articial nonlinearities, save values
    % targets: N-by-R matrix, where N is the number of observations and R is the number of responses.
    % Here, R = 3 and targets = nlExamples
    go = true;
    while go
        nlExamples(i,1) = (range(a1Range)*rand(1))+a1Range(1);
        nlExamples(i,2) = (range(a2Range)*rand(1))+a2Range(1);
        nlExamples(i,3) = (range(a3Range)*rand(1))+a3Range(1);

        % maximum drive must be 50 spikes/sec or less
        go = binSize * newLNEquation(nlExamples(i,:),max(noisyLD{i})) > 50;
    end

    % paired data with slightly higher a2 parameter
    nlHigherGain(i,:) = nlExamples(i,:).*[1 1.1 1];

    drive = binSize * newLNEquation(nlExamples(i,:),noisyLD{i});

    % use a poisson function to create spikes
    fakeSpikes{i} = poissrnd(drive);

    % do the same for the nonlinearity with higher gain
    drive = binSize * newLNEquation(nlHigherGain(i,:),noisyLD{i});
    fakeHigherGainSpikes{i} = poissrnd(drive);
end





%% plot loss function of different b and c parameters (fixing a to true value)
test=20;
spikeInfo = binSpikes(LDexamples{test},fakeSpikes{test},50,0);

figure; scatter(spikeInfo.x,spikeInfo.y,'filled');
title('Example simulated unit');
xlabel('linear drive'); ylabel('Simulated firing rate');

costFunction = @(ahat) sum(((binSize*newLNEquation(ahat,spikeInfo.x))-spikeInfo.y).^2);

% run a quick log grid
testTrueParams = nlExamples(test,:);
a2Range = linspace(0,2*testTrueParams(2),20);
a3Range = linspace(0,2*testTrueParams(3),20);
cost = nan(length(a2Range),length(a3Range));
for i = 1:length(a2Range)
    for j = 1:length(a3Range)
        cost(i,j) = costFunction([testTrueParams(1) a2Range(i) a3Range(j)]);
    end
end

figure;
imagesc(a3Range,a2Range,log(cost));
colorbar;
title('Sum of squared residuals as b and c vary');
ylabel('b'); xlabel('c');
% results - there is a ridge, but it has a defined local minimum

%% fit all three params with random starting points and plot the results
figure;
imagesc(a3Range,a2Range,log(cost));
hold on;
ft = fittype('a1+(a3*exp(a2*x))',independent="x", coefficients=["a1" "a2" "a3"]);

fitParams = cell(1,100);
fitRsquare = nan(size(fitParams));
for i = 1:length(fitParams)
    tempSpikeInfo = binSpikes(LDexamples{test},fakeSpikes{test},50,.4);
    [mdl,gof] = fit(tempSpikeInfo.x',tempSpikeInfo.y'./binSize,ft,...
        'Lower',[0.0001 -Inf 0.0001],...
        'Upper',[Inf Inf Inf]);
    fitParams{i} = [mdl.a1 mdl.a2 mdl.a3];
    fitRsquare(i) = gof.adjrsquare;
end

allFits = vertcat(fitParams{:});
scatter(allFits(:,3),allFits(:,2),'Filled');

% results: fits tend to fall along the ridge


%% test if b*c is better at detecting slightly higher gain compared to just b
goodFits = fitRsquare>.5;
fitParamsHighGain = cell(size(fitParams));
fitRsquareHighGain = nan(size(fitRsquare));
for i = 1:length(fitParamsHighGain)
    tempSpikeInfo = binSpikes(LDexamples{test},fakeHigherGainSpikes{test},50,.4);
    [mdl,gof] = fit(tempSpikeInfo.x',tempSpikeInfo.y'./binSize,ft,...
        'Lower',[0.0001 -Inf 0.0001],...
        'Upper',[Inf Inf Inf]);
    fitParamsHighGain{i} = [mdl.a1 mdl.a2 mdl.a3];
    fitRsquareHighGain(i) = gof.adjrsquare;
end

allFitsHighGain = vertcat(fitParamsHighGain{:});
goodFitsHighGain = fitRsquareHighGain>.5;

figure; subplot(1,2,1); hold on;
histogram(allFits(goodFits,3).*allFits(goodFits,2),'FaceColor',[.5 .5 .5]);
histogram(allFitsHighGain(goodFitsHighGain,3).*allFitsHighGain(goodFitsHighGain,2),'FaceColor',[1 .5 0]);
hold off;
legend({'Base','High gain'});
title('Estimated gain (b*c) across multiple timepoint subsampling'); ylabel('count'); xlabel('Gain (b*c)');

subplot(1,2,2); hold on;
histogram(allFits(goodFits,2),'FaceColor',[.5 .5 .5]);
histogram(allFitsHighGain(goodFitsHighGain,2),'FaceColor',[1 .5 0]);
hold off;
legend({'Base','High gain'});
title('Estimated gain (b)'); ylabel('count'); xlabel('Gain (b)');

statTable(end+1).Comparison = 'Change in simulated unit #20 estimated gain when true gain increased by .1 fold';
statTable(end).Figure = 'S2d';
statTable(end).Center = sprintf('b*c low gain: %f\nb*c high gain: %f\nb low gain: %f\nb high gain: %f\n(Median)',...
    median(allFits(goodFits,3).*allFits(goodFits,2)),median(allFitsHighGain(goodFitsHighGain,3).*allFitsHighGain(goodFitsHighGain,2)),...
    median(allFits(goodFits,2)),median(allFitsHighGain(goodFitsHighGain,2)));
statTable(end).Spread = sprintf('b*c: %f\nb: %f\n(IQR)',...
    iqr(allFits(goodFits,3).*allFits(goodFits,2)),iqr(allFitsHighGain(goodFitsHighGain,3).*allFitsHighGain(goodFitsHighGain,2)),...
    iqr(allFits(goodFits,2)),iqr(allFitsHighGain(goodFitsHighGain,2)));
statTable(end).N = sprintf('Low gain: %d units\nHigh gain: %d units',sum(goodFits),sum(goodFitsHighGain));
statTable(end).Test = 'Two-sided Wicoxon rank-sum test (FDR corrected for multiple comparisons)';

[p1,~,stats1] = ranksum(allFits(goodFits,3).*allFits(goodFits,2),allFitsHighGain(goodFitsHighGain,3).*allFitsHighGain(goodFitsHighGain,2));
[p2,~,stats2] = ranksum(allFits(goodFits,2),allFitsHighGain(goodFitsHighGain,2));

statTable(end).Statistic = sprintf('b*c: Z = %f, rank = %f\nb: Z = %f, rank = %f',stats1.zval,stats1.ranksum,stats2.zval,stats2.ranksum);
statTable(end).EffectSize = sprintf('b*c: Z/√n = %f\nb: Z/√n = %f',stats1.zval/sqrt(sum(goodFits)),stats2.zval/sqrt(sum(goodFitsHighGain)));
statTable(end).P = [p1 p2]*2;
% results: for the example nonlinearity, b*c strategy finds a significant difference between the two,
% but b strategy finds no difference


%% repeat the process for all nonlinearity samples and plot summary data
nBins = 50;
withholdPercent = .4;
ft = fittype('a1+(a3*exp(a2*x))',independent="x", coefficients=["a1" "a2" "a3"]);

results = struct([]);
for test = 1:length(LDexamples)
    % normal nonlinearity
    tempSpikeInfo = binSpikes(LDexamples{test},fakeSpikes{test},nBins,withholdPercent);
    [mdl,gof] = fit(tempSpikeInfo.x',tempSpikeInfo.y'./binSize,ft,...
        'Lower',[0.0001 -Inf 0.0001],...
        'Upper',[Inf Inf Inf]);
    results(test).BC(1,1) = mdl.a2 * mdl.a3;
    results(test).B(1,1) = mdl.a2;
    results(test).rSquare(1,1) = gof.adjrsquare;

    % steeper nonlinearity
    tempSpikeInfo = binSpikes(LDexamples{test},fakeHigherGainSpikes{test},nBins,withholdPercent);
    [mdl,gof] = fit(tempSpikeInfo.x',tempSpikeInfo.y'./binSize,ft,...
        'Lower',[0.0001 -Inf 0.0001],...
        'Upper',[Inf Inf Inf]);
    results(test).BC(1,2) = mdl.a2 * mdl.a3;
    results(test).B(1,2) = mdl.a2;
    results(test).rSquare(1,2) = gof.adjrsquare;
end

% assess each strategy at different noise levels
temp = num2cell(noiseAdded);
[results.Noise] = temp{:};
%%
noiseLevels = unique(noiseAdded);
estimatedChange = nan(size(noiseLevels,1),2);
estimateSpread = estimatedChange;
medianChange = estimatedChange;
medianSpread = estimatedChange;
pvalOfChange = estimatedChange;
n = nan(size(noiseLevels));
for noiseLevel = 1:length(noiseLevels)
    noiseTrials = [results.Noise]==noiseLevels(noiseLevel);

    bc = vertcat(results(noiseTrials).BC);
    b = vertcat(results(noiseTrials).B);
    goodFits = all(vertcat(results(noiseTrials).rSquare) > .5,2);

    estimatedChange(noiseLevel,1:2) = [mean(diff(bc(goodFits,:),1,2)./bc(goodFits,1),'omitnan');mean(diff(b(goodFits,:),1,2)./b(goodFits,1),'omitnan')];
    estimateSpread(noiseLevel,1:2) = [std(diff(bc(goodFits,:),1,2)./bc(goodFits,1),'omitnan');
        std(diff(b(goodFits,:),1,2)./b(goodFits,1),'omitnan')]./sqrt(sum(goodFits));
    pvalOfChange(noiseLevel,:) = [signrank(diff(bc(goodFits,:),1,2)) signrank(diff(b(goodFits,:),1,2))];

    medianChange(noiseLevel,1:2) = [median(diff(bc(goodFits,:),1,2)./bc(goodFits,1),'omitnan');median(diff(b(goodFits,:),1,2)./b(goodFits,1),'omitnan')];
    medianSpread(noiseLevel,1:2) = [iqr(diff(bc(goodFits,:),1,2)./bc(goodFits,1));iqr(diff(b(goodFits,:),1,2)./b(goodFits,1))];
    n(noiseLevel) = sum(goodFits);
end

figure;
errorbar([noiseLevels noiseLevels],estimatedChange,estimateSpread./2);
legend({'b*c','b'});
xlabel('Noise added (proportion of signal)'); ylabel('Estimated fold change of gain (ground truth = 0.1)');


medianChange = medianChange';
medianSpread = medianSpread';

statTable(end+1).Comparison = 'Ability for b*c vs b strategy to detect .1 fold gain increase at various noise levels';
statTable(end).Figure = 'S2e';
statTable(end).Center = sprintf(['Fold change, b*c; Fold change, b (increasing noise)\n' ...
    '%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n(Median)'], ...
    medianChange(:));
statTable(end).Spread = sprintf(['Fold change, b*c; Fold change, b (increasing noise)\n' ...
    '%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n%f; %f\n(IQR)'], ...
    medianSpread(:));
statTable(end).N = sprintf('Fits with r^2 > .5 (increasing noise level): %d %d %d %d %d %d %d %d %d %d %d',n(:));
statTable(end).Test = 'Two-tailed Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';
q = reshape(mafdr(pvalOfChange(:),'bhfdr',true),[],2);
statTable(end).Statistic = [];
statTable(end).EffectSize = [];
statTable(end).P = q; % corrected for multiple comparisons









%% LOCAL FUNCTIONS

% bin spikes by un-noised linear drive
function spikeInfo = binSpikes(LDexamples,fakeSpikes,nBins,withholdPercent)

spikeInfo = struct();

% withhold some percent of data, bin remaining
if withholdPercent == 0
    trainPartition = true(size(LDexamples));
else
    trainPartition = cvpartition(length(LDexamples),"HoldOut",withholdPercent).training;
end

xedges = prctile(LDexamples(trainPartition),linspace(0,100,nBins+1));
[n,~,xbins] = histcounts(LDexamples(trainPartition),xedges);

spks = nan(1,nBins);
for b = 1:nBins
    temp = fakeSpikes(trainPartition);
    spks(b) = sum(temp(xbins==b));
end
xcenters = xedges(1:end-1) + ((xedges(2)-xedges(1))/2);
meanSpkPerBin = spks./n;
meanSpkPerBin(n==0) = nan;

spikeInfo.x = xcenters;
spikeInfo.y = meanSpkPerBin;
spikeInfo.weight = n;
end