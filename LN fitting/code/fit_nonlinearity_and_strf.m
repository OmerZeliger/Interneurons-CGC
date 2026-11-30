function fit_nonlinearity_and_strf()

clearvars

%% parameters
ops.weight = true;
ops.nbins = 30;
ops.transDur = 0.6;
ops.fitType = 'standard';
ops.antiCurve = 'squared residuals';
ops.withhold = 0.4;
ops.folds = 3;
ops.includeLEDtrans = false;
ops.useCVFolds = true;
ops.pickSingleBestCVfold = true; % if true, do not average cv fold parameters. instead, pick the best one (by r-squared of test set)
ops.testOnWithheld = false; % if this is true, pick best cv fold based on how well it explains the initial test data, NOT the data withheld from that fold
% essentially, use it as a way to try slightly different starting points. NOT a true cv fold method!
ops.useGivenSTRF = false;
ops.STRFdur = .200; % in seconds
ops.nBinsPerChord = 3;
ops.binSeparately = false;
ops.uniformLinearDriveBins = false; % if false, bin linear drive by percentile
ops.yAxisFiringRate = true; % if false, use lambda calculated from poissfit
ops.includeZero = true;
ops.removeLowLDhighFRpoints = false;
ops.excludeExtremeFRPoints = false;
ops.useSimulatedAnnealing = false;

% exponential with multiplication instead of subtraction term
ops.model = @(a,x) a(1)+(a(3)*exp(a(2)*x));
ops.lb = [0 -Inf 0];
ops.ub = [Inf Inf Inf];
ops.startPoint = [0 4 1;0 4 1];

dataPath = './_results';

if ops.useGivenSTRF
    ops.usedSTRFsFrom = 'lnNewFits_Weighted_40Widthheld_3Folds_0.60SecTransition_squared distance to curve_260402_percentileBinned.mat';
end

restartOldFile = false;

clear lnResults; lnResults = struct(); lnResults(1) = [];

%% RUN FROM HERE IF RE-LOADING EXISTING FILE FOR BETTER FITS
% load in old file, continue to iterate and re-fit units with bad fits
if ~exist('restartOldFile','var') || restartOldFile
    clearvars
    dataPath = './_results';
    load(fullfile(dataPath,'lnNewFits_Weighted_40Widthheld_3Folds_0.60SecTransition_standard_260427.mat'));
end

%%

if ops.useGivenSTRF
    STRFfile = load(fullfile(dataPath,ops.usedSTRFsFrom));

    % load in necessary ops from old file
    oldOps = STRFfile.lnResults(1).ops;

    ops.transDur = oldOps.transDur;
    ops.nBinsPerChord = oldOps.nBinsPerChord;
    ops.STRFdur = oldOps.STRFdur;
    ops.includeLEDtrans = oldOps.includeLEDtrans;
end

runName = sprintf('lnNewFits_Weighted_%dWidthheld_%dFolds_%.2fSecTransition_%s_%s.mat',...
    100*ops.withhold,ops.folds,ops.transDur,ops.fitType,char(datetime("today","Format","yyMMdd")));

if exist(fullfile(dataPath,runName),'file')==2
    warning('This will overwrite a previous file. Are you sure you want to continue?')
end

%% setup
files = {dir(dataPath).name};
resultsFiles = files(endsWith(files,'noLED.mat'));

pairedFiles = cellfun(@(X) [X(1:end-9) 'LED.mat'],resultsFiles, 'UniformOutput', false);
if any(~ismember(pairedFiles,files))
    warning('Some cells are missing fits for led off');
    resultsFiles(~ismember(pairedFiles,files)) = [];
end

% parameters for determining good fits
strfSimilarityThrehsold = -Inf;
rsquaredThreshold = 0.4;
fitQualityDifferenceThreshold = .2;
residualPatternPvalThreshold = 0;
residualSignPatternThreshold = 0.25;
extremeResidualThreshold = 0.17;
polyfitSignificanceThreshold = 0.99;

thresholds.strfSimilarityThrehsold = strfSimilarityThrehsold;
thresholds.rsquaredThreshold = rsquaredThreshold;
thresholds.fitQualityDifferenceThreshold = fitQualityDifferenceThreshold;
thresholds.residualPatternPvalThreshold = residualPatternPvalThreshold;
thresholds.residualSignPatternThreshold = residualSignPatternThreshold;
thresholds.extremeResidualThreshold = extremeResidualThreshold;
thresholds.polyfitSignificanceThreshold = polyfitSignificanceThreshold;

%% iterate through all cells
nreps = 5;
keepSuperThresholdFits = true; % if this is true, keep individual fits within full units that are well-fit (above threshold)

if ~exist('unitsToRefit','var')
    unitsToRefit = true(size(resultsFiles));
end

for reps = 1:nreps % try to fit each unit up to nreps times if the fit doesn't meet criterion
    fprintf('\n~~~~~~~~~~~~~~~~ rep %d of %d ~~~~~~~~~~~~~~~~',reps,nreps);
    
    if ~isempty(lnResults)
        % check for bad fits, rerun only badly fit units
        % exclude any units where reruns won't help (ie bad strfs)
        % unitsToRefit = true(size(resultsFiles)); % if fit was good last time, don't rerun it

        % refit units where any fit falls below the r-squared threshold
        goodFitUnits = cellfun(@(X) X>rsquaredThreshold, {lnResults.Rsquare},'UniformOutput',false);
        % refit units where the fit quality betweenn opto and no opto is too different
        similarlyFitUnits = cellfun(@(X) all(abs(diff(X(:,:),1))<fitQualityDifferenceThreshold), {lnResults.Rsquare});

        % refit units where orthogonal residuals are too curved
        signPatternScore = cellfun(@(params,test_data) orthResiduals(params,ops.model,test_data),{lnResults.Params},{lnResults.test_data},...
            'UniformOutput',false);
        signPatternScore = cellfun(@(score) max(score,0.001),signPatternScore,'UniformOutput',false);

        residualPattern = cellfun(@(params,test_data) residualsCurved(params,ops.model,test_data),...
            {lnResults.Params},{lnResults.test_data},'UniformOutput',false);
        unpatternedResiduals = cellfun(@(rp) rp>residualPatternPvalThreshold,residualPattern,'UniformOutput',false);

        residualCurve = cellfun(@(patternScore,rsquared) rsquared-patternScore,signPatternScore,{lnResults.Rsquare},'UniformOutput',false);
        uncurvedResiduals = cellfun(@(rc,rsquared) residualSignPatternThreshold<rc,residualCurve,{lnResults.Rsquare},'UniformOutput',false);

        extremeResidualScore = cellfun(@(params,test_data,patternScore) extremeResidualDrivingFit(params,ops.model,test_data)./patternScore,...
            {lnResults.Params},{lnResults.test_data},signPatternScore,'UniformOutput',false);
        notOverwhelmedByExtremeResidual = cellfun(@(er) er>extremeResidualThreshold,extremeResidualScore,'UniformOutput',false);

        noExtraCurve = cellfun(@(params,test_data) ~residualsFitByPoly(params,ops.model,test_data,polyfitSignificanceThreshold),...
            {lnResults.Params},{lnResults.test_data},'UniformOutput',false);

        if exist('fitsAboveThreshold','var')
            oldFitsAboveThreshold = fitsAboveThreshold;
        end
        fitsAboveThreshold = cellfun(@(gf,rp,rc,er,ec) all(cat(3,gf,rp,rc,er,ec),3),...
            goodFitUnits,unpatternedResiduals,uncurvedResiduals,notOverwhelmedByExtremeResidual,noExtraCurve,'UniformOutput',false);
        if exist('oldFitsAboveThreshold','var') % keep any fits that were previously deemed above threshold
            fitsAboveThreshold = cellfun(@(X,Y) X|Y,fitsAboveThreshold,oldFitsAboveThreshold,'UniformOutput',false);
        end

        wellFitUnits = cellfun(@(X) all(X,'all'),fitsAboveThreshold);

        % refit from scratch if the fits are all good but have too different r-square values
        startOver = find(wellFitUnits & ~similarlyFitUnits);
        for i = 1:length(startOver)
            fitsAboveThreshold{startOver(i)} = zeros(2,2);
        end

        unitsToRefit(similarlyFitUnits & wellFitUnits) = false; % don't refit units that fit all criteria

        dissimilarSTRFunits = cellfun(@(X) X<strfSimilarityThrehsold, {lnResults.STRFCorrelation});
        unitsToRefit(dissimilarSTRFunits) = false; % don't refit units with bad strfs

        fprintf('\nrefitting %d units of %d',sum(unitsToRefit),length(unitsToRefit));
    end

    for cellID = 1:length(resultsFiles)
        if unitsToRefit(cellID) % if the unit is badly fit, retry it
            fprintf('\nAnalyzing %d of %d ',cellID,length(resultsFiles));

            if keepSuperThresholdFits
                if exist('fitsAboveThreshold','var')
                    toKeep = fitsAboveThreshold{cellID};
                else
                    toKeep = zeros(2,2);
                end
            end

            fileNames = {fullfile(dataPath,resultsFiles{cellID}),...
                fullfile(dataPath,[resultsFiles{cellID}(1:end-9) 'LED.mat'])};

            % load data
            no_opto_data = load(fileNames{1});

            % save cell info
            lnResults(cellID).Line = no_opto_data.s.cellType;
            lnResults(cellID).CellID = no_opto_data.u.cellID;
            lnResults(cellID).Channel = no_opto_data.u.peakchannel;
            lnResults(cellID).Depth = no_opto_data.s.chanMap.ycoords(lnResults(cellID).Channel);
            lnResults(cellID).Seed = rng("shuffle").Seed;

            % fit new LN equation
            condRsquare = nan([2 2]);
            meanParams = cell([2 2]);
            clear cv_data test_data STRF tempResults tempOps
            %% LN MODEL
            try
                for opto = 0:1
                    if ops.useGivenSTRF
                        [tempResults,tempOps] = fit_CVfold_STA_LN(fileNames{opto+1},ops,STRFfile.lnResults(cellID).STRF{opto+1});
                    else
                        % if a previous run fit a strf, use that strf
                        if isfield(lnResults,'STRF') && ~isempty(lnResults(cellID).STRF) && ~any(isnan(lnResults(cellID).STRF{opto+1}),'all')
                            newOps = ops; newOps.useGivenSTRF = true;
                            [tempResults,tempOps] = fit_CVfold_STA_LN(fileNames{opto+1},newOps,lnResults(cellID).STRF{opto+1});
                        else
                            [tempResults,tempOps] = fit_CVfold_STA_LN(fileNames{opto+1},ops);
                        end
                    end
                    meanParams(opto+1,:) = tempResults.Params;
                    condRsquare(opto+1,:) = tempResults.Rsquare;

                    cv_data(opto+1) = tempResults.fold_data;
                    test_data(opto+1) = tempResults.gc_ln;

                    if ~ops.useGivenSTRF && ...
                            (~isfield(lnResults,'STRF') || ...
                            (isempty(lnResults(cellID).STRF) || any(isnan(lnResults(cellID).STRF{opto+1}),'all')))
                        STRF{opto+1} = tempResults.STA;
                    end
                end
            catch
                meanParams(:,:) = {nan(1,3), nan(1,3); nan(1,3), nan(1,3)};
                condRsquare(:,:) = nan([2 2]);

                clear cv_data test_data
                cv_data(1:2,:) = struct();
                test_data(1:2,:) = struct();

                if ~ops.useGivenSTRF && ...
                        (~isfield(lnResults,'STRF') || ...
                        (isempty(lnResults(cellID).STRF) || any(isnan(lnResults(cellID).STRF{opto+1}),'all')))
                    STRF{1} = nan; STRF{2} = nan;
                end

                tempOps = struct();
            end

            if keepSuperThresholdFits && isfield(lnResults,'Params') && ~isempty(lnResults(cellID).Params)
                for i = 1:numel(toKeep)
                    if toKeep(i)
                        meanParams(i) = lnResults(cellID).Params(i);
                        condRsquare(i) = lnResults(cellID).Rsquare(i);
                    end
                end
                for o = 0:1
                    for c = 1:2
                        if toKeep(o+1,c)
                            cv_data(o+1).x{c} = lnResults(cellID).cv_data(o+1).x{c};
                            cv_data(o+1).y{c} = lnResults(cellID).cv_data(o+1).y{c};
                            cv_data(o+1).weight{c} = lnResults(cellID).cv_data(o+1).weight{c};
                            cv_data(o+1).fold{c} = lnResults(cellID).cv_data(o+1).fold{c};

                            test_data(o+1).x{c} = lnResults(cellID).test_data(o+1).x{c};
                            test_data(o+1).y{c} = lnResults(cellID).test_data(o+1).y{c};
                            test_data(o+1).weight{c} = lnResults(cellID).test_data(o+1).weight{c};
                        end
                    end
                end
            end

            % save results
            lnResults(cellID).Params = meanParams;
            lnResults(cellID).Rsquare = condRsquare;
            if ~ops.useGivenSTRF && ...
                    (~isfield(lnResults,'STRF') || ...
                    (isempty(lnResults(cellID).STRF) || any(isnan(lnResults(cellID).STRF{opto+1}),'all')))
                lnResults(cellID).STRF = STRF;
            end

            lnResults(cellID).cv_data = cv_data;
            lnResults(cellID).test_data = test_data;

            % test for STRF similarity
            if ops.useGivenSTRF
                strfSimilarity = STRFfile.lnResults(cellID).STRFCorrelation;
            elseif ~ops.useGivenSTRF && isfield(lnResults,'STRFCorrelation') && ...
                    ~any(isnan(lnResults(cellID).STRFCorrelation),'all') && ~isempty(lnResults(cellID).STRFCorrelation)
                % if STRFs were generated in a previous run, don't change STRF similarity
                strfSimilarity = lnResults(cellID).STRFCorrelation;
            else
                strfSimilarity = corr(STRF{1}(:),STRF{2}(:));
            end
            lnResults(cellID).STRFCorrelation = strfSimilarity;
            lnResults(cellID).ops = tempOps;
        end
    end
    % save the file after each iteration just in case the code gets interrupted
    save(fullfile(dataPath,runName),'lnResults','ops','unitsToRefit','thresholds', "-v7.3");
end

% save the updated 'unitsToRefit'
goodFitUnits = cellfun(@(X) all(X>rsquaredThreshold,'all'), {lnResults.Rsquare});
similarlyFitUnits = cellfun(@(X) all(abs(diff(X(:,:),1))<fitQualityDifferenceThreshold), {lnResults.Rsquare});
signPatternScore = cellfun(@(params,test_data) orthResiduals(params,ops.model,test_data),{lnResults.Params},{lnResults.test_data},...
    'UniformOutput',false);
signPatternScore = cellfun(@(score) max(score,0.001),signPatternScore,'UniformOutput',false);
unpatternedResiduals = cellfun(@(params,test_data) ...
    all(residualsCurved(params,ops.model,test_data)>residualPatternPvalThreshold,'all'),...
    {lnResults.Params},{lnResults.test_data});
uncurvedResiduals = cellfun(@(patternScore,rsquared)...
    all(patternScore<(rsquared-residualSignPatternThreshold),'all'),...
    signPatternScore,{lnResults.Rsquare});
notOverwhelmedByExtremeResidual = cellfun(@(params,test_data,patternScore) ...
    all((extremeResidualDrivingFit(params,ops.model,test_data)./patternScore)>extremeResidualThreshold,'all'),...
    {lnResults.Params},{lnResults.test_data},signPatternScore);
noExtraCurve = cellfun(@(params,test_data) all(~residualsFitByPoly(params,ops.model,test_data,polyfitSignificanceThreshold),'all'),...
            {lnResults.Params},{lnResults.test_data});

unitsToRefit(goodFitUnits & similarlyFitUnits & unpatternedResiduals & uncurvedResiduals & notOverwhelmedByExtremeResidual & noExtraCurve) = false; % don't refit units that fit all criteria
dissimilarSTRFunits = cellfun(@(X) any(X<strfSimilarityThrehsold), {lnResults.STRFCorrelation});
unitsToRefit(dissimilarSTRFunits) = false; % don't refit units with bad strfs

save(fullfile(dataPath,runName),'lnResults','ops','unitsToRefit','thresholds', "-v7.3");


%% test for STRF-reliability:
for cellID = 1:length(resultsFiles)
    fprintf('Analyzing %d of %d\n',cellID,length(resultsFiles));

    fileName = (fullfile(dataPath,resultsFiles{cellID}));

    % load data
    data = load(fileName);
    data.ops.includeLEDtrans = ops.includeLEDtrans;

    [sr_p,sr_effectSize,nullCorr,STAcorr] = STRF_shuffleTest(data.ops,2000); 

    lnResults(cellID).SoundResponsiveP = sr_p;
    lnResults(cellID).SoundResponsiveEffectSize = sr_effectSize;
    lnResults(cellID).NullCorrelationDistribution = nullCorr;
    lnResults(cellID).STACorrelationDistribution = STAcorr;
end

% save file with new STRF reliability calculations
save(fullfile(dataPath,runName),'lnResults','ops','unitsToRefit','thresholds', "-v7.3");






%% fit additional STRFs and nonlinearities to well-fit units from SST lines
% using the first two contrast blocks of LED on,
% in order to test whether presence of somatostatin peptide influences
% change in CGC during SST suppression

% load in old file
clearvars
earlyResults = struct(); earlyResults(1) = [];
dataPath = './_results';
filename = '_LNfits_final.mat';
load(fullfile(dataPath,filename));

if ops.useGivenSTRF
    STRFfile = load(fullfile(dataPath,ops.usedSTRFsFrom));
end

% setup
files = {dir(dataPath).name};
resultsFiles = files(endsWith(files,'noLED.mat'));

pairedFiles = cellfun(@(X) [X(1:end-9) 'LED.mat'],resultsFiles, 'UniformOutput', false);
if any(~ismember(pairedFiles,files))
    warning('Some cells are missing fits for led off');
    resultsFiles(~ismember(pairedFiles,files)) = [];
end

% parameters for determining good fits
strfSimilarityThrehsold = thresholds.strfSimilarityThrehsold;
rsquaredThreshold = thresholds.rsquaredThreshold;
fitQualityDifferenceThreshold = thresholds.fitQualityDifferenceThreshold;
residualPatternPvalThreshold = thresholds.residualPatternPvalThreshold;
residualSignPatternThreshold = thresholds.residualSignPatternThreshold;
extremeResidualThreshold = thresholds.extremeResidualThreshold;
polyfitSignificanceThreshold = thresholds.polyfitSignificanceThreshold;

%% iterate through all cells
nreps = 5;
keepSuperThresholdFits = true;
% if this is true, keep individual fits within full units that are well-fit (above threshold)

if ~exist('earlyLedUnitsToRefit','var')
    earlyLedUnitsToRefit = ~unitsToRefit & strcmp({lnResults.Line},'SOM');
end

for reps = 1:nreps % try to fit each unit up to nreps times if the fit doesn't meet criterion
    fprintf('\n~~~~~~~~~~~~~~~~ rep %d of %d ~~~~~~~~~~~~~~~~',reps,nreps);
    
    if ~isempty(earlyResults)
        % check for bad fits, rerun only badly fit units
        % exclude any units where reruns won't help (ie bad strfs)
        
        temp = {earlyResults.Rsquare};
        for i = 1:length(temp)
            if isempty(temp{i})
                temp{i} = [Inf Inf];
            end
        end
        % refit units where any fit falls below the r-squared threshold
        goodFitUnits = cellfun(@(X) X>rsquaredThreshold, temp,'UniformOutput',false);
        % refit units where the fit quality betweenn opto and no opto is too different
        similarlyFitUnits = cellfun(@(X,Y) all(abs(X-Y)<fitQualityDifferenceThreshold,'all'),{lnResults.Rsquare},temp);
        %%

        % refit units where orthogonal residuals are too curved
        signPatternScore = cellfun(@(params,test_data) orthResiduals(params,ops.model,test_data),{earlyResults.Params},{earlyResults.test_data},...
            'UniformOutput',false);
        signPatternScore = cellfun(@(score) max(score,0.001),signPatternScore,'UniformOutput',false);

        residualPattern = cellfun(@(params,test_data) residualsCurved(params,ops.model,test_data),...
            {earlyResults.Params},{earlyResults.test_data},'UniformOutput',false);
        unpatternedResiduals = cellfun(@(rp) rp>residualPatternPvalThreshold,residualPattern,'UniformOutput',false);

        residualCurve = cellfun(@(patternScore,rsquared) rsquared-patternScore,signPatternScore,temp,'UniformOutput',false);
        uncurvedResiduals = cellfun(@(rc,rsquared) residualSignPatternThreshold<rc,residualCurve,temp,'UniformOutput',false);

        extremeResidualScore = cellfun(@(params,test_data,patternScore) extremeResidualDrivingFit(params,ops.model,test_data)./patternScore,...
            {earlyResults.Params},{earlyResults.test_data},signPatternScore,'UniformOutput',false);
        notOverwhelmedByExtremeResidual = cellfun(@(er) er>extremeResidualThreshold,extremeResidualScore,'UniformOutput',false);

        noExtraCurve = cellfun(@(params,test_data) ~residualsFitByPoly(params,ops.model,test_data,polyfitSignificanceThreshold),...
            {earlyResults.Params},{earlyResults.test_data},'UniformOutput',false);

        if exist('fitsAboveThreshold','var')
            oldFitsAboveThreshold = fitsAboveThreshold;
        end
        fitsAboveThreshold = cellfun(@(gf,rp,rc,er,ec) all(cat(3,gf,rp(1,:),rc(1,:),er(1,:),ec(1,:)),3),...
            goodFitUnits,unpatternedResiduals,uncurvedResiduals,notOverwhelmedByExtremeResidual,noExtraCurve,'UniformOutput',false);
        if exist('oldFitsAboveThreshold','var') % keep any fits that were previously deemed above threshold
            fitsAboveThreshold = cellfun(@(X,Y) X|Y,fitsAboveThreshold,oldFitsAboveThreshold,'UniformOutput',false);
        end

        wellFitUnits = cellfun(@(X) all(X,'all'),fitsAboveThreshold);

        % refit from scratch if the fits are all good but have too different r-square values
        startOver = find(wellFitUnits & ~similarlyFitUnits);
        for i = 1:length(startOver)
            fitsAboveThreshold{startOver(i)} = zeros(1,2);
        end

        earlyLedUnitsToRefit(similarlyFitUnits & wellFitUnits) = false; % don't refit units that fit all criteria
        
        dissimilarSTRFunits = cellfun(@(X) any(X<strfSimilarityThrehsold), {earlyResults.STRFCorrelation});
        earlyLedUnitsToRefit(dissimilarSTRFunits) = false; % don't refit units with bad strfs

        fprintf('\nrefitting %d units of %d',sum(earlyLedUnitsToRefit),length(earlyLedUnitsToRefit));
    end

    for cellID = 1:length(resultsFiles)
        if earlyLedUnitsToRefit(cellID) % if the unit is badly fit, retry it
            fprintf('\nAnalyzing %d of %d ',cellID,length(resultsFiles));

            if keepSuperThresholdFits
                if exist('fitsAboveThreshold','var')
                    toKeep = fitsAboveThreshold{cellID};
                else
                    toKeep = zeros(1,2);
                end
            end

            fileNames = {fullfile(dataPath,[resultsFiles{cellID}(1:end-9) 'LED.mat'])};

            % load data
            no_opto_data = load(fileNames{1});

            % save cell info
            earlyResults(cellID).CellID = no_opto_data.u.cellID;
            earlyResults(cellID).Seed = rng("shuffle").Seed;

            % fit new LN equation
            condRsquare = nan([1 2]);
            meanParams = cell([1 2]);
            clear cv_data test_data STRF tempResults tempOps
            %% LN MODEL
            try
                % if a previous run fit a strf, use that strf
                if isfield(earlyResults,'STRF') && ~isempty(earlyResults(cellID).STRF) && ~any(isnan(earlyResults(cellID).STRF{1}),'all')
                    newOps = ops; newOps.useGivenSTRF = true; newOps.useEarlyLED = true;
                    [tempResults,tempOps] = fit_CVfold_STA_LN(fileNames{1},newOps,earlyResults(cellID).STRF{1});
                else
                    newOps = ops; newOps.useGivenSTRF = false; newOps.useEarlyLED = true;
                    [tempResults,tempOps] = fit_CVfold_STA_LN(fileNames{1},newOps);
                end
                meanParams(1,:) = tempResults.Params;
                condRsquare(1,:) = tempResults.Rsquare;

                cv_data(1) = tempResults.fold_data;
                test_data(1) = tempResults.gc_ln;

                if ~ops.useGivenSTRF && ...
                        (~isfield(earlyResults,'STRF') || ...
                        (isempty(earlyResults(cellID).STRF) || any(isnan(earlyResults(cellID).STRF{1}),'all')))
                    STRF{1} = tempResults.STA;
                end
            catch
                meanParams(1,:) = {nan(1,3), nan(1,3)};
                condRsquare(1,:) = nan([1 2]);

                clear cv_data test_data
                cv_data(1,:) = struct();
                test_data(1,:) = struct();

                if ~ops.useGivenSTRF && ...
                        (~isfield(earlyResults,'STRF') || ...
                        (isempty(earlyResults(cellID).STRF) || any(isnan(earlyResults(cellID).STRF{1}),'all')))
                    STRF{1} = nan;
                end

                tempOps = struct();
            end

            if keepSuperThresholdFits && isfield(earlyResults,'Params') && ~isempty(earlyResults(cellID).Params)
                for i = 1:numel(toKeep)
                    if toKeep(i)
                        meanParams(i) = earlyResults(cellID).Params(i);
                        condRsquare(i) = earlyResults(cellID).Rsquare(i);
                    end
                end
                for c = 1:2
                    if toKeep(1,c)
                        cv_data(1).x{c} = earlyResults(cellID).cv_data(1).x{c};
                        cv_data(1).y{c} = earlyResults(cellID).cv_data(1).y{c};
                        cv_data(1).weight{c} = earlyResults(cellID).cv_data(1).weight{c};
                        cv_data(1).fold{c} = earlyResults(cellID).cv_data(1).fold{c};

                        test_data(1).x{c} = earlyResults(cellID).test_data(1).x{c};
                        test_data(1).y{c} = earlyResults(cellID).test_data(1).y{c};
                        test_data(1).weight{c} = earlyResults(cellID).test_data(1).weight{c};
                    end
                end
            end

            % save results
            earlyResults(cellID).Params = meanParams;
            earlyResults(cellID).Rsquare = condRsquare;
            if ~isfield(earlyResults,'STRF') || (isempty(earlyResults(cellID).STRF) || any(isnan(earlyResults(cellID).STRF{1}),'all'))
                earlyResults(cellID).STRF = STRF;
            end

            earlyResults(cellID).cv_data = cv_data;
            earlyResults(cellID).test_data = test_data;

            % test for STRF similarity
            if ops.useGivenSTRF
                strfSimilarity = corr(STRFfile.lnResults(cellID).STRF{1}(:),earlyResults(cellID).STRF{1}(:));
            elseif ~ops.useGivenSTRF && isfield(earlyResults,'STRFCorrelation') && ...
                    ~any(isnan(earlyResults(cellID).STRFCorrelation),'all') && ~isempty(earlyResults(cellID).STRFCorrelation)
                % if STRFs were generated in a previous run, don't change STRF similarity
                strfSimilarity = earlyResults(cellID).STRFCorrelation;
            else
                strfSimilarity = corr(lnResults(cellID).STRF{1}(:),STRF{1}(:));
            end
            earlyResults(cellID).STRFCorrelation = strfSimilarity;
            earlyResults(cellID).ops = tempOps;
        end
    end
    if length(earlyResults) < length(lnResults)
        earlyResults(length(lnResults)).CellID = [];
    end

    % save the file after each iteration just in case the code gets interrupted
    save(fullfile(dataPath,['_' filename]),'lnResults','earlyResults','ops','unitsToRefit','earlyLedUnitsToRefit','thresholds', "-v7.3");
end

% save the updated 'earlyLedUnitsToRefit'
temp = {earlyResults.Rsquare};
for i = 1:length(temp)
    if isempty(temp{i})
        temp{i} = [Inf Inf];
    end
end
goodFitUnits = cellfun(@(X) all(X>rsquaredThreshold,'all'), temp);
similarlyFitUnits = cellfun(@(X,Y) all(abs(X-Y)<fitQualityDifferenceThreshold,'all'),{lnResults.Rsquare},temp);
signPatternScore = cellfun(@(params,test_data) orthResiduals(params,ops.model,test_data),{earlyResults.Params},{earlyResults.test_data},...
    'UniformOutput',false);
signPatternScore = cellfun(@(score) max(score,0.001),signPatternScore,'UniformOutput',false);
unpatternedResiduals = cellfun(@(params,test_data) ...
    all(residualsCurved(params,ops.model,test_data)>residualPatternPvalThreshold,'all'),...
    {earlyResults.Params},{earlyResults.test_data});
uncurvedResiduals = cellfun(@(patternScore,rsquared)...
    all(patternScore<(rsquared-residualSignPatternThreshold),'all'),...
    signPatternScore,temp);
notOverwhelmedByExtremeResidual = cellfun(@(params,test_data,patternScore) ...
    all((extremeResidualDrivingFit(params,ops.model,test_data)./patternScore)>extremeResidualThreshold,'all'),...
    {earlyResults.Params},{earlyResults.test_data},signPatternScore);
noExtraCurve = cellfun(@(params,test_data) all(~residualsFitByPoly(params,ops.model,test_data,polyfitSignificanceThreshold),'all'),...
            {earlyResults.Params},{earlyResults.test_data});

earlyLedUnitsToRefit(goodFitUnits & similarlyFitUnits & unpatternedResiduals & uncurvedResiduals & notOverwhelmedByExtremeResidual & noExtraCurve) = false; % don't refit units that fit all criteria
dissimilarSTRFunits = cellfun(@(X) any(X<strfSimilarityThrehsold), {lnResults.STRFCorrelation});
earlyLedUnitsToRefit(dissimilarSTRFunits) = false; % don't refit units with bad strfs

save(fullfile(dataPath,['_' filename]),'lnResults','earlyResults','ops','unitsToRefit','earlyLedUnitsToRefit','thresholds', "-v7.3");
end
















%% local functions
function p = residualsCurved(params,eq,test_data)
p = nan(2,2);
if ~isempty(params) & ~isnan(params{1}(1))
    try
        for opto = 0:1
            for cond = 1:2
                xs = test_data(opto+1).x{cond};
                ys = test_data(opto+1).y{cond};
                weights = test_data(opto+1).weight{cond};

                [residuals,closestX] = distFromCurve([],[xs' ys'],@(X) eq(params{opto+1,cond},X),true,weights);
                mdl = fitlm(closestX,residuals,'constant','Weights',weights);
                p(opto+1,cond) = dwtest(mdl);
            end
        end
    catch
    end
end
end


function patternScore = orthResiduals(params,eq,test_data)
patternScore = nan(2,2);
try
    for opto = 0:1
        for cond = 1:2
            xs = test_data(opto+1).x{cond};
            ys = test_data(opto+1).y{cond};
            weights = test_data(opto+1).weight{cond};
            [residuals,~] = distFromCurve([],[xs' ys'],@(X) eq(params{opto+1,cond},X),true,weights);
            patternScore(opto+1,cond) = residualsSignPatterned(residuals);
        end
    end
catch
end
end


function percentile = residualsSignPatterned(residuals)
    residuals = residuals - median(residuals) + 0.0001;
    
    smoothedResiduals = smoothdata(residuals,2,"movmean",5);
    smoothedResiduals = smoothedResiduals./abs(smoothedResiduals);

    patternScore = sum(diff(smoothedResiduals)==0); % how many residuals have a neighbor on the same side of the line?

    patternNull = nan(1,200);
    for i = 1:length(patternNull)
        smoothedResiduals = smoothdata(residuals(randperm(length(residuals))),2,"movmean",5);
        smoothedResiduals = smoothedResiduals./abs(smoothedResiduals);
        patternNull(i) = sum(diff(smoothedResiduals)==0);
    end

    percentile = mean(patternScore>patternNull);
end

function score = extremeResidualDrivingFit(params,eq,test_data)
score = nan(2,2);
try
    for opto = 0:1
        for cond= 1:2
            xs = test_data(opto+1).x{cond};
            ys = test_data(opto+1).y{cond};
            weights = test_data(opto+1).weight{cond};

            [residuals,~,curveXPosition] = distFromCurve([],[xs' ys'],...
                @(X) eq(params{opto+1,cond},X),true,weights);

            score(opto+1,cond) = extremeResidual(curveXPosition,residuals);
        end
    end
catch
end
end

function percentOfRemainingVariability = extremeResidual(curve,residuals)
extremes = zscore(curve) > 3;
if sum(extremes) > 0
    percentOfRemainingVariability = sum(residuals(extremes).^2)/sum(residuals.^2);
else
    percentOfRemainingVariability = Inf;
end
end

function significant = residualsFitByPoly(params,eq,test_data,cisize)
significant = ones(2,2);
try
    for opto = 0:1
        for cond= 1:2
            xs = test_data(opto+1).x{cond};
            ys = test_data(opto+1).y{cond};
            weights = test_data(opto+1).weight{cond};

            residuals = ys-eq(params{opto+1,cond},xs);

            mdl = fit(xs',residuals','poly2',Weights=weights);
            confIntervals = confint(mdl,cisize);
            aboveZero = all(confIntervals > 0,1); belowZero = all(confIntervals < 0,1);
            significant(opto+1,cond) = any(aboveZero(1:2) | belowZero(1:2));
        end
    end
catch
end
end