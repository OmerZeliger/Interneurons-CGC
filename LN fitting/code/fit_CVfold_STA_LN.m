function [results,ops] = fit_CVfold_STA_LN(filename,ops,strf)

addpath(fullfile(fileparts(which('fit_CVfold_STA_LN')),'_functions'));

%% define constants & parameters

% for standard fitting:
separatedModel = @(a1,a2,a3,x) ops.model([a1 a2 a3],x);
ft = fittype(separatedModel,independent="x", coefficients=["a1" "a2" "a3"]);

squareResiduals_weighted = @(y, yhat, weight) sum(weight.*((y-yhat).^2));
rsquare_weighted = @(y, yhat, weight) 1-(squareResiduals_weighted(y,yhat,weight)/squareResiduals_weighted(y,mean(y,'Weights',weight),weight));

% load in raw data
oldFile = load(filename);

%% set up ops and fitting parameters

% LN model fitting and testing params
% can be passed as arguments via ops
if ~isfield(ops,'weight')
    ops.weight = true;
end
if ~isfield(ops,'nbins')
    ops.nbins = 50;
end
if ~isfield(ops,'withhold')
    ops.withhold = 0.3;
end
if ~isfield(ops,'folds')
    ops.folds = oldFile.ops.cvfolds;
end
if ~isfield(ops,'transDur')
    ops.transDur = 1.0;
end
if ~isfield(ops,'fitType')
    ops.fitType = 'standard';
end
if ~isfield(ops,'antiCurve')
    ops.antiCurve = 'squared residuals';
end
if ~isfield(ops,'useCVFolds')
    ops.useCVFolds = true;
end
if ~isfield(ops,'pickSingleBestCVfold')
    ops.pickSingleBestCVfold = false;
end
if ~isfield(ops,'testOnWithheld') || ~(ops.useCVFolds && ops.pickSingleBestCVfold)
    ops.testOnWithheld = false;
end
if ~isfield(ops,'binSeparately')
    ops.binSeparately = false;
end
if ~isfield(ops,'nBinsPerChord')
    ops.nBinsPerChord = 1;
end
if ~isfield(ops,'useGivenSTRF')
    ops.useGivenSTRF = false;
elseif ops.useGivenSTRF && (nargin < 3 || isempty(strf) || any(isnan(strf),'all'))
    error('Told to use given STRF but no STRF provided')
end
if ~isfield(ops,'uniformLinearDriveBins') % if false, bin by percentile
    ops.uniformLinearDriveBins = true;
end
if ~isfield(ops,'includeZero') || ...
        strcmp(ops.fitType,'linear in logspace') || ...
        strcmp(ops.fitType,'absolute residual in logspace') || ...
        strcmp(ops.fitType,'orthogonal in logspace')
    ops.includeZero = false;
end
if ~isfield(ops,'removeLowLDhighFRpoints')
    ops.removeLowLDhighFRpoints = false;
end
if ~isfield(ops,'excludeExtremeFRPoints')
    ops.excludeExtremeFRPoints = false;
end
if ~isfield(ops,'includeLEDtrans')
    ops.includeLEDtrans = true; % ops.include excludes led transition blocks by default. this setting doesn't channge that
end
if ~isfield(ops,'useSimulatedAnnealing')
    ops.useSimulatedAnnealing = false;
end
if ~isfield(ops,'useEarlyLED')
    ops.useEarlyLED = false;
end

% fetch relevant info from old file
ops.infile = oldFile.ops.infile;
ops.f = oldFile.ops.f;
ops.fs = oldFile.ops.fs * ops.nBinsPerChord;
ops.mean_contrast = oldFile.ops.mean_contrast;
ops.include = repelem(oldFile.ops.include,ops.nBinsPerChord,1);
ops.blockLength = oldFile.ops.blockLength;

if ops.useEarlyLED
    temp = [flip(ops.include(1:4*ops.fs*(ops.blockLength)));flip(ops.include(1+(4*ops.fs*(ops.blockLength)):8*ops.fs*(ops.blockLength)))];
    ops.include = repmat(temp,[length(ops.include)/length(temp) 1]);
end

% assign sta timepoints based on number of bins per chord
ops.t = 0:(oldFile.ops.period/ops.nBinsPerChord):ops.STRFdur; ops.t = ops.t(1:end-1);

%% load the data for this neuron
load(ops.infile);

%% stimulus formatting
% duplicate spectrogram and order
spec_r = repelem(repmat(spec',nreps,1) - mean(spec(:)),ops.nBinsPerChord,1);
order_r = oldFile.ops.order_r;

% index the contrast,laser,scene for the whole timecourse
contrast = repelem(cleanResample(order_r(:,1)',stimInfo.baseNoiseD,stimInfo.chordDuration)',ops.nBinsPerChord,1);

% set up contrast with the true values, then normalized by its harmonic mean
c = contrast;
cc0 = ops.mean_contrast ./ c;

% contrast values for indexing
ch = unique(cc0,'stable');

% get spikes and make a histogram
spikes = u.spikes;
edges = 0:(stimInfo.chordDuration/ops.nBinsPerChord):(length(spec_r)*stimInfo.chordDuration/ops.nBinsPerChord);
y0 = histcounts(spikes,edges)';

% create a mask for transition times
tmp = [ones(1,ops.fs*ops.transDur) zeros(1,ops.fs*(ops.blockLength-ops.transDur))];
trans = repmat(tmp,1,length(ops.include)/length(tmp))';

% if selected, create mask for led transition times
% (first two contrast blocks after led on or off)
if ~ops.includeLEDtrans
    if ~ops.useEarlyLED
        tmp = [ones(1,ops.fs*(2*ops.blockLength)) zeros(1,ops.fs*(2*ops.blockLength))];
        ledtrans = repmat(tmp,1,length(ops.include)/length(tmp))';
        trans = trans | ledtrans;
    else
        tmp = [zeros(1,ops.fs*(2*ops.blockLength)) ones(1,ops.fs*(2*ops.blockLength))];
        ledtrans = repmat(tmp,1,length(ops.include)/length(tmp))';
        trans = trans | ledtrans;
    end
end

%% CREATE STRF
if ops.useGivenSTRF
    % reconstruct prediction
    tempStim = spec_r'; tempStim = [tempStim(:,end-size(strf,2)+2:end) tempStim];
    x = conv2(tempStim,flip(strf,1),'valid')';
else
    fprintf('Calculating STRF... ');
    % create stimulus design matrix
    X = lagDesignMatrix(spec_r,length(ops.t))';

    % average across all spike times (using ops.include, not including transitions)
    allowedTimesLo = ops.include & ~trans & cc0==ch(1);
    allowedTimesHi = ops.include & ~trans & cc0==ch(2);
    spks = y0(allowedTimesLo | allowedTimesHi);
    STA = mean(X(allowedTimesLo | allowedTimesHi,:),1,'Weights',spks);

    % bootstrap null distributions (using ops.include, not including transitions)
    spksLo = y0(allowedTimesLo);
    spksHi = y0(allowedTimesHi);

    nullSTA = nan(20,length(STA));
    for i = 1:size(nullSTA,1)
        rndSpksLo = spksLo(randperm(length(spksLo)));
        rndSpksHi = spksHi(randperm(length(spksHi)));
        nullSTA(i,:) = mean([X(allowedTimesLo,:);X(allowedTimesHi,:)],1,'Weights',[rndSpksLo;rndSpksHi]);
    end

    % zero out STRF pixels that aren't significant
    pixelSignificance = nan(size(STA));
    for i = 1:length(STA)
        [~,pixelSignificance(i)] = ttest(nullSTA(:,i),STA(i));
    end

    STA(pixelSignificance > 0.001) = 0; % 0.001 chosen as cutoff after talking to Yale
    STA = STA/norm(STA); % normalize STA to be a unit vector
    STA = STA/50; % some extra normalization so i don't have to change the parameter starting points

    % create linear drive predictions
    x = conv2(X,flip(STA),'valid');

    results.STA = reshape(STA,[],length(ops.t));
end
x(~ops.include) = nan;

%% RUN LN MODEL

% withhold ops.withhold% of data for testing
labels = append(string(cc0),string(ops.include),string(trans));
testPartition = cvpartition(labels,"HoldOut",ops.withhold);
testData = testPartition.test;
ops.testData = testData;

% bin and save test data
I = ops.include & ~trans & testData;
cc = cc0(I); % get contrast index for each sample
ytmp = y0(I); % observed spikes
xtmp = x(I); % get prediction and observed spikes

% calculate each contrast separately
for j = 1:2
    x_temp = xtmp(cc==ch(j));
    y_temp = ytmp(cc==ch(j));

    if ops.uniformLinearDriveBins
        if ops.yAxisFiringRate
            [x_gc{j},y_gc{j},weight_gc{j}] = binUniform(x_temp,y_temp,ops);
        else
            [x_gc{j},y_gc{j},weight_gc{j}] = binUniformPoisson(x_temp,y_temp,ops);
        end
    else
        if ops.yAxisFiringRate
            [x_gc{j},y_gc{j},weight_gc{j}] = binPercentile(x_temp,y_temp,ops);
        else
            [x_gc{j},y_gc{j},weight_gc{j}] = binPercentilePoisson(x_temp,y_temp,ops);
        end
    end
end

test_gc.x = x_gc;
test_gc.y = y_gc;
test_gc.weight = weight_gc;

% split data by cv folds
if ops.useCVFolds
    % split data into cvfolds
    labels = append(labels,string(testData));
    cvFolds = cvpartition(labels,"KFold",ops.folds);
    ops.cv_sample = nan(size(testData));
    for i = 1:ops.folds
        ops.cv_sample(cvFolds.test(i)) = i;
    end

    % bin data by cvfold and contrast condition
    for i = 1:ops.folds
        I = ops.include & ops.cv_sample == i & ~trans & ~testData; % include sample trials, exclude transition
        cc = cc0(I); % contrast index for each sample
        ytmp = y0(I); % observed spikes
        xtmp = x(I); % get prediction and observed spikes

        % bin contrasts separately
        for j = 1:2
            x_temp = xtmp(cc==ch(j));
            y_temp = ytmp(cc==ch(j));

            if ops.uniformLinearDriveBins
                if ops.yAxisFiringRate
                    [x_gc{j},y_gc{j},weight_gc{j}] = binUniform(x_temp,y_temp,ops);
                else
                    [x_gc{j},y_gc{j},weight_gc{j}] = binUniformPoisson(x_temp,y_temp,ops);
                end
            else
                if ops.yAxisFiringRate
                    [x_gc{j},y_gc{j},weight_gc{j}] = binPercentile(x_temp,y_temp,ops);
                else
                    [x_gc{j},y_gc{j},weight_gc{j}] = binPercentilePoisson(x_temp,y_temp,ops);
                end
            end
        end
        cv_nlPoints(i).x = x_gc;
        cv_nlPoints(i).y = y_gc;
        cv_nlPoints(i).weight = weight_gc;

        if ~ops.binSeparately
            % bin an additional training set comprising all non-testing data
            I = ops.include & ops.cv_sample ~= i & ~trans & ~testData; % include non-sample trials, exclude transition
            cc = cc0(I); % contrast index for each sample
            ytmp = y0(I); % observed spikes
            xtmp = x(I); % get prediction and observed spikes

            % bin contrasts separately
            for j = 1:2
                x_temp = xtmp(cc==ch(j));
                y_temp = ytmp(cc==ch(j));

                if ops.uniformLinearDriveBins
                    if ops.yAxisFiringRate
                        [x_gc{j},y_gc{j},weight_gc{j}] = binUniform(x_temp,y_temp,ops);
                    else
                        [x_gc{j},y_gc{j},weight_gc{j}] = binUniformPoisson(x_temp,y_temp,ops);
                    end
                else
                    if ops.yAxisFiringRate
                        [x_gc{j},y_gc{j},weight_gc{j}] = binPercentile(x_temp,y_temp,ops);
                    else
                        [x_gc{j},y_gc{j},weight_gc{j}] = binPercentilePoisson(x_temp,y_temp,ops);
                    end
                end
            end
            cv_trainingPoints(i).x = x_gc;
            cv_trainingPoints(i).y = y_gc;
            cv_trainingPoints(i).weight = weight_gc;
        end
    end
else % if fitting on all test data
    I = ops.include & ~trans & ~testData; % include sample trials, exclude transition
    cc = cc0(I); % contrast index for each sample
    ytmp = y0(I); % observed spikes
    xtmp = x(I); % get prediction and observed spikes

    % bin contrasts separately
    for j = 1:2
        x_temp = xtmp(cc==ch(j));
        y_temp = ytmp(cc==ch(j));

        if ops.uniformLinearDriveBins
            if ops.yAxisFiringRate
                [x_gc{j},y_gc{j},weight_gc{j}] = binUniform(x_temp,y_temp,ops);
            else
                [x_gc{j},y_gc{j},weight_gc{j}] = binUniformPoisson(x_temp,y_temp,ops);
            end
        else
            if ops.yAxisFiringRate
                [x_gc{j},y_gc{j},weight_gc{j}] = binPercentile(x_temp,y_temp,ops);
            else
                [x_gc{j},y_gc{j},weight_gc{j}] = binPercentilePoisson(x_temp,y_temp,ops);
            end
        end
    end
    fold_nlPoints.x = x_gc;
    fold_nlPoints.y = y_gc;
    fold_nlPoints.weight = weight_gc;
end


%% fit nonlinearities to training data
fprintf('Fitting nonlinearity... ');
% cross-validated fits for each set of predictions
fold_data.x = {[],[]};
fold_data.y = {[],[]};
fold_data.weight = {[],[]};
fold_data.fold = {[],[]};
for i = 1:ops.folds
    % fit each contrast separately
    foldParams = nan(2,3);
    foldRsquared = nan(1,2);
    foldCurveCost = nan(1,2);
    for j = 1:2
        if ops.useCVFolds
            if ops.binSeparately
                idx = 1:ops.folds; idx(idx==i) = [];
                temp = vertcat(cv_nlPoints(idx).x); trainX{j} = horzcat(temp{:,j});
                temp = vertcat(cv_nlPoints(idx).y); trainY{j} = horzcat(temp{:,j});
                temp = vertcat(cv_nlPoints(idx).weight); trainWeight{j} = horzcat(temp{:,j});
            else
                trainX{j} = cv_trainingPoints(i).x{j};
                trainY{j} = cv_trainingPoints(i).y{j};
                trainWeight{j} = cv_trainingPoints(i).weight{j};
            end
        else % if just trying different starting points
            trainX{j} = fold_nlPoints.x{j};
            trainY{j} = fold_nlPoints.y{j};
            trainWeight{j} = fold_nlPoints.weight{j};
        end


        %% fit LN model
        if strcmp(ops.fitType,'standard')% else if using matlab's fit function with various options
            if isfield(ops,'startPoint') % if given, set start point
                varargs = {'StartPoint',ops.startPoint(j,:)};
            elseif isfield(ops,'startFunction') % if given, use a function to determine start point
                varargs = {'StartPoint',ops.startFunction(trainX{j},trainY{j})};
            else
                varargs = {}; % if fitting from all data, use a random start point
            end 
            mdl = fit(trainX{j}', trainY{j}',ft,'Lower',ops.lb,'Upper',ops.ub,'Weights',trainWeight{j}', varargs{:});

            foldParams(j,1) = mdl.a1; foldParams(j,2) = mdl.a2; foldParams(j,3) = mdl.a3;
        end

        %% test fits on withheld data
        if ops.useCVFolds && ~ops.testOnWithheld
            testX{j} = cv_nlPoints(i).x{j};
            testY{j} = cv_nlPoints(i).y{j};
            testWeight{j} = cv_nlPoints(i).weight{j};
        else
            testX{j} = test_gc.x{j};
            testY{j} = test_gc.y{j};
            testWeight{j} = test_gc.weight{j};
        end

        % calculate r squared
        yhat = ops.model(foldParams(j,:),testX{j});
        actualY = testY{j};
        foldRsquared(j) = rsquare_weighted(actualY,yhat,testWeight{j});

        % calculate curviness cost function
        if strcmp(ops.antiCurve,'balanced')
            foldCurveCost(j) = antiCurveCostFunction(foldParams(j,:),ops.model,testX{j},testY{j},testWeight{j});
        elseif strcmp(ops.antiCurve,'anti curve')
            foldCurveCost(j) = sum(testWeight{j}.*(smoothdata(distFromCurve([],[testX{j}' testY{j}'],@(X) ops.model(foldParams(j,:),X),true,testWeight{j}),'gaussian',5,'omitmissing').^2));
        else
            foldCurveCost(j) = nan;
        end

        fold_data.x{j} = [fold_data.x{j} testX{j}];
        fold_data.y{j} = [fold_data.y{j} testY{j}];
        fold_data.weight{j} = [fold_data.weight{j} testWeight{j}];
        fold_data.fold{j} = [fold_data.fold{j} i*ones(size(testWeight{j}))];

    end
    gc_ln(i).x = trainX;
    gc_ln(i).y = trainY;
    gc_ln(i).weight = trainWeight;
    gc_ln(i).testX = testX;
    gc_ln(i).testY = testY;
    gc_ln(i).testWeight = testWeight;
    gc_ln(i).ahat = foldParams;
    gc_ln(i).rsquared = foldRsquared';
    gc_ln(i).curveCost = foldCurveCost';
end

% save crossvalidation structs
results.gc_ln_folds = gc_ln;
results.fold_data = fold_data;

%% test nonlinearity fit on withheld data
if ops.useCVFolds && ~ops.pickSingleBestCVfold
    finalParams = mean(cat(3,gc_ln.ahat),3,"omitnan"); % mean parameters
else
    finalParams = nan(2,3);
    if ~strcmp(ops.antiCurve,'squared residuals')
        [~,idx] = min(cat(3,gc_ln.curveCost),[],3);
    else
        [~,idx] = max(cat(3,gc_ln.rsquared),[],3);
    end
    for j = 1:2
        finalParams(j,:) = gc_ln(idx(j)).ahat(j,:);
    end
end

% test fits against withheld data
% test each contrast separately
for j = 1:2
    yhat = ops.model(finalParams(j,:),test_gc.x{j});
    actualY = test_gc.y{j};
    n = test_gc.weight{j};
    % calculate r-squared
    nl_rsquare(j) = rsquare_weighted(actualY,yhat,n);
end

% save testing information
results.gc_ln = test_gc;


%% save results
results.Params{1} = finalParams(1,:);
results.Params{2} = finalParams(2,:);
results.Rsquare = nl_rsquare;


end


%% local functions
% calculate orthogonal distance from data to linear fit
function residuals = orthResiduals(x,y,slope,intercept)
if slope ~= 0
    rotAngle = rad2deg(acos(1/slope));
    rotMat = rotz(rotAngle); rotMat = rotMat(1:2,1:2);

    newCoords = [x' y'-intercept] * rotMat;
    residuals = newCoords(:,2)';
else
    residuals = y-intercept;
end
end


function [x,y,weight] = binUniform(x_temp,y_temp,ops)
% histogram eq
% bin the linear prediction with default binning
[n,edges,bins] = histcounts(x_temp,ops.nbins);

% fit poisson distribution to low and high linear drives
highldLambda = poissfit(y_temp(x_temp>=median(edges)));
veryHighldLambda = poissfit(y_temp(x_temp>=prctile(edges([n>0 false]),85)));
lowldLambda = poissfit(y_temp(x_temp<median(edges)));

% count spikes in each bin
nl = zeros(1,max(bins));
for k = 1:length(nl)
    nl(k) = sum(y_temp(bins == k));
end

bt = (1/ops.fs) * n; % total time for each bin
y_temp = nl ./ bt; % firing rate per bin (nspikes / bin time)
x_temp = edges(1:end-1) - diff(edges)/2; % bin centers

% if specified, remove bins with low linear drive with unusually high firing rates
if ops.removeLowLDhighFRpoints
    dist = std(y_temp(x_temp < 0),n(x_temp < 0),'omitmissing');
    cutoff = mean(y_temp(x_temp < 0),'omitmissing','Weights',n(x_temp < 0)) + (3*dist);
    y_temp(y_temp>cutoff & x_temp < 0) = nan;
end

% if specified, remove firing rates of 0
if ~ops.includeZero
    y_temp(y_temp==0) = nan;
end

% if specified, remove bins whose extremely high fr is likely by chance
if ops.excludeExtremeFRPoints
    extremePoints = (y_temp-mean(y_temp,'omitmissing'))./std(y_temp,'omitmissing') > 3; % deliberately not weighted
    extremePoints = find(extremePoints);

    score = nan(1,length(extremePoints));
    for i = 1:length(extremePoints)
         score(i) = mean(nl(extremePoints(i)) > sum(poissrnd(veryHighldLambda,100,n(extremePoints(i))),2));
    end

    y_temp(extremePoints(score > 0.95)) = nan;
end

% if using unweighted fit, change all weights to 1
if ~ops.weight
    n = ones(size(n));
end

% remove nans
x_temp(isnan(y_temp)) = [];
n(isnan(y_temp)) = [];
y_temp(isnan(y_temp)) = [];

x = x_temp;
y = y_temp;
weight = n;
end



% create evenly-weighted bins
function [x,y,weight] = binPercentile(x_temp,y_temp,ops)
% histogram eq

edges = prctile(x_temp,linspace(0,100,ops.nbins+1));
[n,~,bins] = histcounts(x_temp,edges);

% fit poisson distribution to low and high linear drives
% (probably won't be needed here)
highldLambda = poissfit(y_temp(x_temp>=median(edges)));
lowldLambda = poissfit(y_temp(x_temp<median(edges)));
% TODO: add option to remove high fr outliers

% count spikes in each bin
% and get mean linear drive of each bin
nl = zeros(1,max(bins));
ld = zeros(size(nl));
for k = 1:length(nl)
    nl(k) = sum(y_temp(bins == k));
    ld(k) = mean(x_temp(bins==k));
end

bt = (1/ops.fs) * n; % total time for each bin
y_temp = nl ./ bt; % firing rate per bin (nspikes / bin time)
x_temp = ld; % mean of linear drives in each bin

% if specified, remove bins with low linear drive with unusually high firing rates
if ops.removeLowLDhighFRpoints
    dist = std(y_temp(x_temp < 0),n(x_temp < 0),'omitmissing');
    cutoff = mean(y_temp(x_temp < 0),'omitmissing','Weights',n(x_temp < 0)) + (3*dist);
    y_temp(y_temp>cutoff & x_temp < 0) = nan;
end

% if specified, remove firing rates of 0
if ~ops.includeZero
    y_temp(y_temp==0) = nan;
end

% if using unweighted fit, change all weights to 1
if ~ops.weight
    n = ones(size(n));
end

% remove nans
x_temp(isnan(y_temp)) = [];
n(isnan(y_temp)) = [];
y_temp(isnan(y_temp)) = [];

x = x_temp;
y = y_temp;
weight = n;
end

function [x,y,weight] = binUniformPoisson(x_temp,y_temp,ops)
% histogram eq
% bin the linear prediction with default binning
[n,edges,bins] = histcounts(x_temp,ops.nbins);

% estimate poisson lambda per point
for i = 1:max(bins)
    [lambda(i),ci{i}] = poissfit(y_temp(bins==i));
    v(i) = ci{i}(2) - ci{i}(1);
end
lambda(n==0) = nan;

% estimate weight based on confidence interval size
n = 1./(v.^2);

x_temp = edges(1:end-1) - diff(edges)/2; % bin centers

% if using unweighted fit, change all weights to 1
if ~ops.weight
    n = ones(size(n));
end

% remove nans
x_temp(isnan(lambda)) = [];
n(isnan(lambda)) = [];
lambda(isnan(lambda)) = [];

x = x_temp;
y = lambda;
weight = n;
end

% create evenly-weighted bins
function [x,y,weight] = binPercentilePoisson(x_temp,y_temp,ops)
% histogram eq
edges = prctile(x_temp,linspace(0,100,ops.nbins+1));
[n,~,bins] = histcounts(x_temp,edges);

% estimate poisson lambda per point
for i = 1:max(bins)
    [lambda(i),ci{i}] = poissfit(y_temp(bins==i));
    v(i) = ci{i}(2) - ci{i}(1);
    ld(i) = mean(x_temp(bins==i));
end
lambda(n==0) = nan;

% estimate weight based on confidence interval size
n = 1./(v.^2);

x_temp = ld; % mean of linear drives in each bin

% if using unweighted fit, change all weights to 1
if ~ops.weight
    n = ones(size(n));
end

% remove nans
x_temp(isnan(lambda)) = [];
n(isnan(lambda)) = [];
lambda(isnan(lambda)) = [];

x = x_temp;
y = lambda;
weight = n;
end






function cost = antiCurveCostFunction(a,eq,x,y,weight)
%curveX = linspace(min(x)-(range(x)/2),max(x)+range(x),1000);
residuals = distFromCurve([],[x' y'],@(X) eq(a,X),true,weight');
absResiduals = residuals./abs(residuals);
curveCost = mean(diff(absResiduals)==0);

cost = sum(weight.*(residuals.^2)) * curveCost;
end