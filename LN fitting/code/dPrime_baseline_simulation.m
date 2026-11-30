% set up stats table
statTable = struct([]);
%%
% seed for consistent results
clearvars -except statTable

rng(1997);

baselineCenter = 1.1:.2:2.1;

for rep = 1:10
    fprintf('rep %d\n',rep);
    % create nonlinearities with shifted baselines
    expNonlinearity = @(a,x) a(1) + a(3).*exp(a(2).*x);
    for i = 1:100
        shiftedBaselineParams{i} = horzcat(unifrnd(baselineCenter'-1,baselineCenter'+1),unifrnd(0.1,3.1,1)*ones(size(baselineCenter))',unifrnd(0.1,2,1)*ones(size(baselineCenter))');
    end

    % generate spikes at different target levels
    targetLevels = 0.1:0.05:.3; targetLevels = cat(3,targetLevels,zeros(size(targetLevels)));
    nTrialsPerCondition = 100;
    targetSpikes = cell(size(shiftedBaselineParams{1},1),length(targetLevels),length(shiftedBaselineParams));
    for i = 1:size(targetSpikes,1)
        for j = 1:length(shiftedBaselineParams)
            currentEq = @(x) expNonlinearity(shiftedBaselineParams{j}(i,:),x);
            spikes(:,:,:,j) = poissrnd(max(0,repmat(currentEq(targetLevels),nTrialsPerCondition,1)));
        end
        targetPresent(:,:,:) = cat(3,true(size(spikes(:,:,:,1),[1 2])),false(size(spikes(:,:,:,1),[1 2])));
        % fit svm to get yes/no predictions for each condition for d' fitting
        training = [true(50,1);false(50,1)];
        tempSpk = spikes(training,:,:,:); tempTarget = targetPresent(training,:,:);
        tmp = [];
        for j = 1:size(tempSpk,4)
            t = tempSpk(:,:,:,j);
            tmp = [tmp t(:)];
        end
        mdl = fitcsvm(tmp,tempTarget(:));
        % calculate d prime for each target level
        testingSpk = spikes(~training,:,:,:);
        testingTarget = targetPresent(~training,:,:);
        tmp = [];
        for j = 1:size(testingSpk,4)
            t = testingSpk(:,:,:,j);
            tmp = [tmp t(:)];
        end
        preds = reshape(predict(mdl,tmp),size(testingTarget));
        for j = 1:size(targetLevels,2)
            tempPred = preds(:,j,:,:); tempTarget = testingTarget(:,j,:);
            dp{rep}(i,j) = dPrime(tempTarget(:),tempPred(:));
        end
    end
end


% dprimes: dim 1 = baseline, dim 2 = target, dim 3 = replications
dprimes = cat(3,dp{:});
colors = {'red',[1 0.7 0],'green','blue',[1 0 1]};
figure; hold on;
for i = 1:size(dprimes,2)
    patchErrorbar(baselineCenter,mean(squeeze(dprimes(:,i,:)),2)',std(squeeze(dprimes(:,i,:)),[],2)',colors{i});
end
hold off;
xlabel('Baseline level'); ylabel('dPrime');
legend(cellstr(string(targetLevels(:,:,1))));


% statistical tests
% % anovaMat: dim 1 = replications & target, dim 2 = baseline
% anovaMat = [];
% for i = 1:size(dprimes,2)
%     anovaMat = [anovaMat;squeeze(dprimes(:,i,:))'];
% end
% [~,~,mdl] = anova2(anovaMat,size(dprimes,3));
% multcompare(mdl)

% build a glm
targetMat = repmat(targetLevels(:,:,1),[size(dprimes,1) 1 size(dprimes,3)]);
baselineMat = repmat(baselineCenter',[1 size(dprimes,2) size(dprimes,3)]);
mdl = fitglm([targetMat(:) baselineMat(:)],dprimes(:));

% stat table
statTable(end+1).Comparison = ['Normal generalized linear model for simulated neurometric discriminability ' ...
    'across target levels and baseline FR: D prime ~ Target level + Mean population FR'];
statTable(end).Figure = 'S6b';
intercept = [mdl.Coefficients{"(Intercept)","Estimate"},mdl.Coefficients{"(Intercept)","SE"},...
    mdl.DFE,mdl.Coefficients{"(Intercept)","tStat"},mdl.Coefficients{"(Intercept)","pValue"}];
targetLevel = [mdl.Coefficients{"x1","Estimate"},mdl.Coefficients{"x1","SE"},mdl.DFE,...
    mdl.Coefficients{"x1","tStat"},mdl.Coefficients{"x1","pValue"}];
baseline = [mdl.Coefficients{"x2","Estimate"},mdl.Coefficients{"x2","SE"},mdl.DFE,...
    mdl.Coefficients{"x2","tStat"},mdl.Coefficients{"x2","pValue"}];

statTable(end).Center = sprintf(['Model Coefficients\nEstimate ± standard error\ntstat(df), p-value]\n' ...
    '\nIntercept: %f±%f\nt(%d) = %f, p = %f\n\nTarget level: %f±%f\nt(%d) = %f, p = %f\n' ...
    '\nBaseline FR: %f±%f\nt(%d) = %f, p = %f'], ...
    intercept(:),targetLevel(:),baseline(:));

statTable(end).N = sprintf('%d trials', numel(dprimes));
statTable(end).Test = 'Likelihood ratio test against constant model';

[p,F] = coefTest(mdl);

statTable(end).Statistic = sprintf('F = %f',F);
statTable(end).EffectSize = '';
statTable(end).P = p;




% post-hoc tests for d prime change easiest and hardest target
dprimeFoldChange = squeeze(dprimes(:,end,:)./dprimes(:,1,:))-1;

statTable(end+1).Comparison = 'Fold change in d prime between lowest and highest target linear drive';
statTable(end).Figure = 'S6b';
statTable(end).Center = sprintf('%f (Median)',median(dprimeFoldChange,'all'));
statTable(end).Spread = sprintf('%f (IQR)',iqr(dprimeFoldChange,'all'));
statTable(end).N = sprintf('%d trials',numel(dprimeFoldChange));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(dprimeFoldChange(:));

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dprimeFoldChange)));
statTable(end).P = p*2;

% post-hoc tests for d prime change between lowest and highest baseline fr
dprimeFoldChange = squeeze(dprimes(end,:,:)./dprimes(1,:,:))-1;

statTable(end+1).Comparison = 'Fold change in d prime between lowest and highest simulated baseline FR';
statTable(end).Figure = 'S6b';
statTable(end).Center = sprintf('%f (Median)',median(dprimeFoldChange,'all'));
statTable(end).Spread = sprintf('%f (IQR)',iqr(dprimeFoldChange,'all'));
statTable(end).N = sprintf('%d trials',numel(dprimeFoldChange));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(dprimeFoldChange(:));

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dprimeFoldChange)));
statTable(end).P = p*2;


%% how does increasing gain affect d prime?
clearvars -except statTable

rng(1997);

gainCenter = 1.1:.2:2.1;

for rep = 1:10
    fprintf('rep %d\n',rep);
    % create nonlinearities with shifted baselines
    expNonlinearity = @(a,x) a(1) + a(3).*exp(a(2).*x);
    for i = 1:100
        shiftedBaselineParams{i} = horzcat(unifrnd(0.1,3.1,1)*ones(size(gainCenter))',unifrnd(gainCenter'-1,gainCenter'+1),unifrnd(0.1,2,1)*ones(size(gainCenter))');
    end

    % generate spikes at different target levels
    targetLevels = 0.1:0.05:.3; targetLevels = cat(3,targetLevels,zeros(size(targetLevels)));
    nTrialsPerCondition = 100;
    targetSpikes = cell(size(shiftedBaselineParams{1},1),length(targetLevels),length(shiftedBaselineParams));
    for i = 1:size(targetSpikes,1)
        for j = 1:length(shiftedBaselineParams)
            currentEq = @(x) expNonlinearity(shiftedBaselineParams{j}(i,:),x);
            spikes(:,:,:,j) = poissrnd(max(0,repmat(currentEq(targetLevels),nTrialsPerCondition,1)));
        end
        targetPresent(:,:,:) = cat(3,true(size(spikes(:,:,:,1),[1 2])),false(size(spikes(:,:,:,1),[1 2])));
        % fit svm to get yes/no predictions for each condition for d' fitting
        training = [true(50,1);false(50,1)];
        tempSpk = spikes(training,:,:,:); tempTarget = targetPresent(training,:,:);
        tmp = [];
        for j = 1:size(tempSpk,4)
            t = tempSpk(:,:,:,j);
            tmp = [tmp t(:)];
        end
        mdl = fitcsvm(tmp,tempTarget(:));
        % calculate d prime for each target level
        testingSpk = spikes(~training,:,:,:);
        testingTarget = targetPresent(~training,:,:);
        tmp = [];
        for j = 1:size(testingSpk,4)
            t = testingSpk(:,:,:,j);
            tmp = [tmp t(:)];
        end
        preds = reshape(predict(mdl,tmp),size(testingTarget));
        for j = 1:size(targetLevels,2)
            tempPred = preds(:,j,:,:); tempTarget = testingTarget(:,j,:);
            dp{rep}(i,j) = dPrime(tempTarget(:),tempPred(:));
        end
    end
end


% dprimes: dim 1 = gain, dim 2 = target, dim 3 = replications
dprimes = cat(3,dp{:});
colors = {'red',[1 0.7 0],'green','blue',[1 0 1]};
figure; hold on;
for i = 1:size(dprimes,2)
    patchErrorbar(gainCenter,mean(squeeze(dprimes(:,i,:)),2)',std(squeeze(dprimes(:,i,:)),[],2)',colors{i});
end
hold off;
xlabel('Gain level'); ylabel('dPrime');
legend(cellstr(string(targetLevels(:,:,1))));


% statistical tests
% % anovaMat: dim 1 = replications & target, dim 2 = gain
% anovaMat = [];
% for i = 1:size(dprimes,2)
%     anovaMat = [anovaMat;squeeze(dprimes(:,i,:))'];
% end
% [~,~,mdl] = anova2(anovaMat,size(dprimes,3));
% multcompare(mdl)

% build a glm
targetMat = repmat(targetLevels(:,:,1),[size(dprimes,1) 1 size(dprimes,3)]);
gainMat = repmat(gainCenter',[1 size(dprimes,2) size(dprimes,3)]);
mdl = fitglm([targetMat(:) gainMat(:)],dprimes(:));

% stat table
statTable(end+1).Comparison = ['Normal generalized linear model for simulated neurometric discriminability ' ...
    'across target levels and gain: D prime ~ Target level + Mean population FR'];
statTable(end).Figure = 'S6a';
intercept = [mdl.Coefficients{"(Intercept)","Estimate"},mdl.Coefficients{"(Intercept)","SE"},...
    mdl.DFE,mdl.Coefficients{"(Intercept)","tStat"},mdl.Coefficients{"(Intercept)","pValue"}];
targetLevel = [mdl.Coefficients{"x1","Estimate"},mdl.Coefficients{"x1","SE"},mdl.DFE,...
    mdl.Coefficients{"x1","tStat"},mdl.Coefficients{"x1","pValue"}];
gain = [mdl.Coefficients{"x2","Estimate"},mdl.Coefficients{"x2","SE"},mdl.DFE,...
    mdl.Coefficients{"x2","tStat"},mdl.Coefficients{"x2","pValue"}];

statTable(end).Center = sprintf(['Model Coefficients\nEstimate ± standard error\ntstat(df), p-value]\n' ...
    '\nIntercept: %f±%f\nt(%d) = %f, p = %f\n\nTarget level: %f±%f\nt(%d) = %f, p = %f\n' ...
    '\nGain: %f±%f\nt(%d) = %f, p = %f'], ...
    intercept(:),targetLevel(:),gain(:));

statTable(end).N = sprintf('%d trials', numel(dprimes));
statTable(end).Test = 'Likelihood ratio test against constant model';

[p,F] = coefTest(mdl);

statTable(end).Statistic = sprintf('F = %f',F);
statTable(end).EffectSize = '';
statTable(end).P = p;



% post-hoc tests for d prime change easiest and hardest target
dprimeFoldChange = squeeze(dprimes(:,end,:)./dprimes(:,1,:))-1;

statTable(end+1).Comparison = 'Fold change in d prime between lowest and highest target linear drive';
statTable(end).Figure = 'S6a';
statTable(end).Center = sprintf('%f (Median)',median(dprimeFoldChange,'all'));
statTable(end).Spread = sprintf('%f (IQR)',iqr(dprimeFoldChange,'all'));
statTable(end).N = sprintf('%d trials',numel(dprimeFoldChange));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(dprimeFoldChange(:));

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dprimeFoldChange)));
statTable(end).P = p*2;

% post-hoc tests for d prime change between lowest and highest baseline fr
dprimeFoldChange = squeeze(dprimes(end,:,:)./dprimes(1,:,:))-1;

statTable(end+1).Comparison = 'Fold change in d prime between lowest and highest simulated gain';
statTable(end).Figure = 'S6a';
statTable(end).Center = sprintf('%f (Median)',median(dprimeFoldChange,'all'));
statTable(end).Spread = sprintf('%f (IQR)',iqr(dprimeFoldChange,'all'));
statTable(end).N = sprintf('%d trials',numel(dprimeFoldChange));
statTable(end).Test = 'Two-sided Wilcoxon sign-rank test (FDR corrected for multiple comparisons)';

[p,~,stats] = signrank(dprimeFoldChange(:));

statTable(end).Statistic = sprintf('Z = %f, rank = %f',stats.zval,stats.signedrank);
statTable(end).EffectSize = sprintf('Z/√n = %f',...
    stats.zval/(numel(dprimeFoldChange)));
statTable(end).P = p*2;