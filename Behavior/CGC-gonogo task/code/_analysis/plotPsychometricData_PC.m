function plotPsychometricData_PC(dat,faCutoff,lineColor)

%% setup

% precompute the total number of fits
nSess = 0;
for i = 1:length(dat)
    nSess = nSess + length(dat(i).psych.date);
end

% construct a big matrix of values for each session, indexed by mouse
cnt = 0;
for i = 1:length(dat)
    
    % pull put parameters
    
    % get first day of training
    dt0 = datetime(num2str(min(dat(i).training.date)),...
                  'InputFormat','yyMMdd');
    
    for j = 1:length(dat(i).psych.date)
        cnt = cnt + 1;
        
        fprintf('Preprocessing %d/%d sessions...',cnt,nSess); tic;
        
        % populate session matrices
        perfMat(cnt,:) = normcdf((norminv(dat(i).psych.hr(j,:))-norminv(dat(i).psych.fa(j)))./sqrt(2));
        dpMat(cnt,:) = norminv(dat(i).psych.hr(j,:)) - norminv(dat(i).psych.fa(j));
        faMat(cnt) = dat(i).psych.fa(j);
        respRate(cnt) = sum(dat(i).psych.nresp(j,:),2) ./ sum(dat(i).psych.ntrials(j,:),2);
        snrMat(cnt,:) = dat(i).psych.snr(j,:);
        contrastI(cnt) = dat(i).psych.contrast(j);
        days(cnt) =  day(datetime(num2str(dat(i).psych.date(j)),'InputFormat','yyMMdd') ...
                         - dt0);
        mouseI(cnt) = i;
        nt(cnt,:) = dat(i).psych.ntrials(j,:);
        
        % load and save parameters
        PARMS{cnt} = load(dat(i).psych.file(j,:),'params');
        
        %[~,~,thresh(cnt),~] =
        %fitLogistic(snrMat(cnt,:),perfMat(cnt,:));
        
        % fit ** PERCENT CORRECT
        x = snrMat(cnt,:); 
        y = normcdf(norminv(perfMat(cnt,:))-norminv(faMat(cnt)))./sqrt(2);
        p0 = [min(x) ...
              max(diff(y))/max(diff(x))*10 ...
              min(y) ...
              1-max(y)];
        [prms(cnt,:),mdl,thresh(cnt),sense(cnt),ft(cnt)] = ...
            fitLogGrid(x,y,p0,nt(cnt,:),5);
        toc;

    end
end



%% some useful vectors
fitErr = [ft.minErr];                    % fit error
meanI = mean(snrMat,2);                  % target means
rangeI = range(snrMat,2);                % target range
mxSlopes = max(diff(perfMat,[],2) ./ ... % maximum slopes
               diff(snrMat,[],2),[],2);

% check contrast stuff
for i = 1:length(PARMS)
    contCheck(i) = PARMS{i}.params.sd(2) > PARMS{i}.params.sd(1);
end
contrastI = contCheck+1;



% make a parameter index of the presentation probabilities and the
% reward contingencies
for i = 1:length(PARMS)
    
    rangeSwitchI(i) = size(PARMS{i}.params.targetDBShift,1) == 2;
    
    dbpI(i,:) = PARMS{i}.params.dbP;
    if isfield(PARMS{i}.params,'rewCont')
        rewcI(i,:) = PARMS{i}.params.rewCont;
    else
        rewcI(i,:) = [0 1 1 1 1 1 1];
    end
    
    % all rewarded?
    rewAll(i) = all(rewcI(i,2:end)==1);

    % all targets equally likely?
    equiProb(i) = all(diff(dbpI(i,2:end)) == 0);
    
    % mouseID
    mouseID(i,:) = PARMS{i}.params.IDstr;

end

% make a mean psychometric curve over all unique SNRs or each mouse
cnt = 1;
clear mPerf snr mouse contrast
for i = 1:length(unique(mouseI))
    
    % index sessions for this mouse
    ind = mouseI == i & faMat < faCutoff;
    
    % get unique contrasts x SNRs
    [uC,~,uCI] = unique(contrastI(ind));
    [uSNR,~,uSNRI] = unique(snrMat(ind,:),'rows');
    
    % for each contrast
    for c = 1:length(uC)
        
        % for each unique snr
        for j = 1:size(uSNR,1)
            
            I = ind & contrastI == uC(c) & all(snrMat == uSNR(j,:),2)';
            
            if sum(I) > 0
                mPerf(cnt,:) = mean(perfMat(I,:),1);
                snr(cnt,:) = uSNR(j,:);
                mouse(cnt) = i;
                contrast(cnt) = uC(c);
                cnt = cnt + 1;
            end
        end
    end
end

% remove the line where there is no effect... not sure what that is
I = find(all(diff(mPerf,[],2)==0,2));
mPerf(I,:) = [];
snr(I,:) = [];
mouse(I) = [];
contrast(I) = [];

% plot parameters
cc = {'b','r'};
ls = {'--','-'};
ms = {'none','b','r'};
cl = {'High Contrast','Low Contrast'};



%% PLOTTING

%% plot the individual curves for each mouse
% compute mean curves and fit
f31 = figure(312); clf;
uMouse = unique(mouseI);
nsp = ceil(sqrt(length(uMouse)));
cnt = 1;
for i = 1:length(uMouse)
    
    subplot(nsp,nsp,cnt); hold on;
    plot([-10 30],[.5 .5],'k');
    
    % for each contrast
    for j = 1:2
        I = mouseI == uMouse(i) & ...
            contrastI == j & ...
            respRate > .25;
        
        mouseStr = mode(mouseID(I,:));
        
        % get all SNRs and performance values
        currSNR = snrMat(I,:);
        currPerf = perfMat(I,:);
        
        % weighted fit
        [prms,mdl,mouseThresh(i,j),mouseSense(i,j)] = ...
            fitLogGrid(currSNR(:),currPerf(:));
        
        % mean stats
        x = unique(currSNR(:));
        y = grpstats(currPerf(:),currSNR(:),'mean');
        
        % max slopes
        dr = diff(y) ./ diff(x);
        mouseMaxSlope(i,j) = max(dr);
        
        % plot a mean and fit for each mouse
        xfine = linspace(min(currSNR(:)),max(currSNR(:)),100);
        ph = scatter(currSNR(:),currPerf(:),3,cc{j},'MarkerFaceColor',cc{j});
        ph.MarkerFaceAlpha = .1;
        ph.MarkerEdgeAlpha = .1;
        plot(xfine,mdl(prms,xfine),'Color',cc{j},'LineWidth',1);
        plot([mouseThresh(i,j) mouseThresh(i,j)],...
             [.5 mdl(prms,mouseThresh(i,j))], ...
             '--','Color',cc{j})
        title(mouseStr); plotPrefs; xlim([-10 30]); ylim([0 1]);
        if i == length(uMouse)
            xlabel('Target Volume (dB SNR)');
            ylabel('Percent Correct');
        end
        drawnow;
        
        
    end
    
    cnt = cnt + 1;
    
end
saveFigPDF(f31,[800 800],'./_individualPsychCurves_PC.pdf')


%% aggregate mouse data
fmain = figure(213); clf;

% plot the aggregate psychometric curves over all mice and
% conditions, along with weighted fits
subplot(6,4,1); hold on;
plot([-10 30],[.5 .5],'k');
for i = 1:2
    % index SNRs and performance in this contrast
    currSNR = snr(contrast==i,:)';
    currPerf = mPerf(contrast==i,:)';
    
    % compute mean performance for each SNR value
    meanPerf = grpstats(currPerf(:),currSNR(:),'mean');
    stdPerf = grpstats(currPerf(:),currSNR(:),'std');
    
    % mean false alarm rate and error
    mFA = mean(faMat(contrastI==i));
    semFA = std(grpstats(faMat(contrastI==i),mouseI(contrastI==i)))./...
            sqrt(length(unique(mouseI(contrastI==i))));
    
    % get unique snrs and their frequency
    [usnrcnt, usnrs] = hist(currSNR(:),unique(currSNR(:)));
    
    % weighted logistic fit
    [prms,mdl,threshold,sensitivity] = fitLogGrid(usnrs,meanPerf,[],usnrcnt');
    
    xfine = linspace(min(currSNR(:)),max(currSNR(:)),100);
    p(1) = errorbar(usnrs,meanPerf,stdPerf ./ sqrt(usnrcnt'),...
                    'o','Color',cc{i},'MarkerSize',4,'CapSize',2,'MarkerFaceColor',cc{i});
    p(2) = plot(xfine,mdl(prms,xfine),...
                'Color',cc{i},'LineWidth',1);
    p(3) = plot([threshold threshold],[.5 mdl(prms,threshold)],...
                '--','Color',cc{i},'LineWidth',1);
    
end

xlabel('Target SNR (dB)');
ylabel('Percent Correct');
legend(p,'Hit Rate','Fit','Threshold','Location','nw');
title(sprintf('Aggregate Psychometric Curves\n(n=%d mice)',length(unique(mouseI))));
plotPrefs; axis tight; ylim([.35 1]);

% thresholds
subplot(6,4,2); hold on
barWithError(fliplr(mouseThresh),{'High Contrast','Low Contrast'},[1 0 0; 0 0 1]);
[~,pval] = ttest(mouseThresh(:,1),mouseThresh(:,2));
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel('Threshold (dB SNR)'); plotPrefs;
title(sprintf('Aggregate Thresholds\n(n=%d mice)',length(mouseThresh)));

% sensitivity
subplot(6,4,3); hold on
barWithError(fliplr(mouseMaxSlope),{'High Contrast','Low Contrast'},[1 0 0; 0 0 1]);
[~,pval] = ttest(mouseMaxSlope(:,1),mouseMaxSlope(:,2));
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); plotPrefs;
title(sprintf('Aggregate Sensitivity\n(n=%d mice)',length(mouseSense)));

% thresholds over time
subplot(6,4,4); hold on
% remove bad fits
I = fitErr < 1 & thresh < 30;
mn = min(days(I));
mx = max(days(I));
xfine = mn:1:mx;
for i = 1:2
    scatter(days(contrastI==i&I),thresh(contrastI==i&I),...
            4,cc{i});
    [b,bint,~,~,stats] = regress(thresh(contrastI==i&I)',...
                                 [ones(size(days(contrastI==i&I)')) ...
                        days(contrastI==i&I)']);
    plot(xfine,[ones(size(xfine)); xfine]' * b,...
         'Color',cc{i},'LineWidth',1);
    axis tight
    [psym,pstr] = pvalStr(stats(3));
    text(.8,.8+.1*(i-1),sprintf('p=%s\n%s',pstr,psym),...
         'Color',cc{i},'units','normalized')
end
xlabel('Task Exposure (days)'); ylabel('Threshold (dB SNR)');
title(sprintf('Thresholds Over Task Exposure\n(n=%d sessions)',sum(I))); ...
    plotPrefs;



%% fixed mean and width targets
% unique target distribution stats over contrast (mean, range)
masterI = [meanI rangeI contCheck'];
uTargD = unique(masterI,'row');

% plot low vs high contrast with the same mean and width
subplot(6,4,5); hold on;
distSelect = [6 7];
mices = [];
plot([-10 30],[.5 .5],'k');
clear sSense sThresh finalVal maxSlope;
for i = 1:length(distSelect)
    
    I = all(masterI == uTargD(distSelect(i),:),2) & ...
        fitErr' > 0;
    
    % unique mice
    uMice = unique(mouseI(I));
    mices = [mices uMice];
    
    % means
    x = snrMat(I,:);
    xm = mean(x);
    y = perfMat(I,:);
    ym = mean(y);
    ye = std(y) ./ sqrt(sum(I));
    %ye = std(y) ./ sqrt(length(uMice));
    
    mFA = mean(faMat(I));
    semFA = std(faMat(I))./sqrt(sum(I));
    
    % fit all the data
    p0 = [min(xm) max(diff(ym))./max(diff(xm))*10 min(ym) 1-max(ym)];
    [prms,mdl,t] = fitLogGrid(x(:),y(:),p0);
    
    % plot
    xfine = linspace(min(xm),max(xm),100);
    e(i) = errorbar(xm,ym,ye,'o','color',cc{i},'MarkerFaceColor', ...
                    cc{i},'linewidth',1,'MarkerSize',4);
    plot([t t],[.5 mdl(prms,t)],ls{i},'Color',cc{i});
    plot(xfine,mdl(prms,xfine),cc{i},'LineWidth',1);
    
    % slope and threshold for each session
    maxSlope{i} = mxSlopes(I);
    sThresh{i} = thresh(I);

    
end

legend(e,sprintf('High (n=%d)',length(maxSlope{1})), ...
       sprintf('Low (n=%d)',length(maxSlope{2})),'location', ...
       'se');
title(sprintf('Fixed Target Mean and Range\n(n=%d unique mice)',...
              length(unique(mices))));
xlabel('Target Volume (dB SNR)'); ylabel('Percent Correct'); plotPrefs;
set(gca,'xtick',[0 5 10 15 20 25])
xlim([-5 30]); ylim([.4  1]);

% changes in threshold
subplot(6,4,6); hold on
barWithError(fliplr(sThresh),{'High Contrast','Low Contrast'},[1 0 0; 0 0 1]);
[~,pval] = ttest2(sThresh{1},sThresh{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel('Threshold (dB SPL)'); plotPrefs;

% changes in slope
subplot(6,4,7); hold on
barWithError(fliplr(maxSlope),{'High Contrast','Low Contrast'},[1 0 0; 0 0 1]);
[~,pval] = ttest2(maxSlope{1},maxSlope{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); plotPrefs;




%% fixed mean and variable width targets in LOW CONTRAST
% *** NOTE: these responses have equiprobable distributions of targets

% select the right subsets of data
distSelect = [4 6];
cont = 1;
ms = {'none',cc{cont}};

subplot(6,4,9); hold on;
plot([-10 30],[.5 .5],'k');
clear fixSlopes fixSense fixThresh;
% for each range
for i = 1:length(distSelect)
    
    % index
    I = all(masterI == uTargD(distSelect(i),:),2) & ...
        fitErr' > 0;
    
    % means
    x = snrMat(I,:);
    y = perfMat(I,:);
    mx = mean(x,1);
    my = mean(y,1);
    yerr =  std(y,[],1) ./ sqrt(sum(I));
    xf = linspace(min(x(:)),max(x(:)),100);
    
    % fit the means
    [prms,mdl,t] = fitLogGrid(x(:),y(:));
    
    % plot
    e(i) = errorbar(mx,my,yerr,...
                    ['o' cc{cont}],...
                    'linewidth',1,...
                    'MarkerFaceColor',ms{i},'MarkerSize',4);
    plot(xf,mdl(prms,xf),cc{cont},'linewidth',1,'linestyle',ls{i});
    plot([t t],[.5 mdl(prms,t)],ls{i},'Color',cc{cont});
    mFA = mean(faMat(I));
    semFA = std(faMat(I))./sqrt(sum(I));
    
    % save out individual fit parameters
    fixSlopes{i} = mxSlopes(I);
    fixSense{i} = sense(I);
    fixThresh{i} = thresh(I);
    
end
legend(e,sprintf('narrow (n=%d)',length(fixSlopes{1})), ...
       sprintf('wide (n=%d)',length(fixSlopes{2})),'location', ...
       'se');
plotPrefs;
xlabel('Target Volume (dB SNR)'); ylabel('Percent Correct');
title(sprintf('%s\nNarrow vs Wide Target Distribution',cl{2}));
set(gca,'xtick',[0 5 10 15 20 25],...
        'xticklabels',{'0','5','10','15','20','25'})
xlim([-5 30]); ylim([.4 1]);

subplot(6,4,10); hold on; clear h;
edges = linspace(min([fixThresh{:}]),max([fixThresh{:}]),15);
h(1) = histogram(fixThresh{1},edges);
h(1).EdgeColor = cc{cont};
h(1).FaceColor = cc{cont};
h(1).FaceAlpha = .25;
h(1).LineStyle = '--';
h(1).LineWidth = 1;
h(2) = histogram(fixThresh{2},edges);
h(2).FaceColor = cc{cont};
%legend(h,{'Narrow','Wide'}); plotPrefs;
xlabel('Threshold (dB SNR)'); ylabel('Session Count');

[h,pv] = ttest2(fixThresh{1},fixThresh{2});
[~,ps] = pvalStr(pv);
text(.1,.9,sprintf('p = %s',ps),'units','normalized');


%  b = barWithError(fixThresh,{'Narrow','Wide'});
%  b(1).EdgeColor = cc{cont};
%  b(1).FaceColor = cc{cont};s
%  b(1).FaceAlpha = .25;
%  b(1).LineStyle = '--';
%  b(1).LineWidth = 1;
%  b(2).FaceColor = cc{cont};
%  [~,pval] = ttest2(fixThresh{1},fixThresh{2});
%  [psym,pstr] = pvalStr(pval);
%  text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
%  ylabel('Threshold (dB SPL)'); plotPrefs;



subplot(6,4,11); hold on; clear h;
edges = linspace(min(vertcat(fixSlopes{:})),max(vertcat(fixSlopes{:})),15);
h(1) = histogram(fixSlopes{1},edges);
h(1).EdgeColor = cc{cont};
h(1).FaceColor = cc{cont};
h(1).FaceAlpha = .25;
h(1).LineStyle = '--';
h(1).LineWidth = 1;
h(2) = histogram(fixSlopes{2},edges);
h(2).FaceColor = cc{cont};
legend(h,{'Narrow','Wide'}); plotPrefs;
xlabel(sprintf('Slope\n(\\Deltap(resp)/\\DeltadBSNR)')); ylabel(['Session ' ...
                    'Count']);

[h,pv] = ttest2(fixSlopes{1},fixSlopes{2});
[~,ps] = pvalStr(pv);
text(.1,.9,sprintf('p = %s',ps),'units','normalized');

%  subplot(6,4,11)
%  b = barWithError(fixSlopes,{'Narrow','Wide'});
%  b(1).EdgeColor = cc{cont};
%  b(1).FaceColor = cc{cont};
%  b(1).FaceAlpha = .25;
%  b(1).LineStyle = '--';
%  b(1).LineWidth = 1;
%  b(2).FaceColor = cc{cont};
%  [~,pval] = ttest2(fixSlopes{1},fixSlopes{2});
%  [psym,pstr] = pvalStr(pval);
%  text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
%  ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); ...
%      plotPrefs;



keyboard



%% fixed mean and variable width targets in HIGH CONTRAST

% select the right subsets of data
distSelect = [5 7];
cont = 2;
ms = {'none',cc{cont}};

subplot(6,4,13); hold on;
plot([-10 30],[.5 .5],'k');
clear fixSlopes fixSense fixThresh;
% for each range
for i = 1:length(distSelect)
    
    % index
    I = all(masterI == uTargD(distSelect(i),:),2) & ...
          fitErr' > 0;
    
    % means
    x = snrMat(I,:);
    y = perfMat(I,:);
    mx = mean(x,1);
    my = mean(y,1);
    yerr =  std(y,[],1) ./ sqrt(sum(I));
    xf = linspace(min(x(:)),max(x(:)),100);
    
    % fit the means
    [prms,mdl] = fitLogGrid(x(:),y(:));
    
    % plot
    e(i) = errorbar(mx,my,yerr,...
                    ['o' cc{cont}],...
                    'linewidth',1,...
                    'MarkerFaceColor',ms{i},'MarkerSize',4);
    plot(xf,mdl(prms,xf),cc{cont},'linewidth',1,'linestyle',ls{i});
    mFA = mean(faMat(I));
    semFA = std(faMat(I))./sqrt(sum(I));
    
    % save out individual fit parameters
    fixSlopes{i} = mxSlopes(I);
    fixSense{i} = sense(I);
    fixThresh{i} = thresh(I);
    
end
legend(e,sprintf('narrow (n=%d)',length(fixSlopes{1})), ...
       sprintf('wide (n=%d)',length(fixSlopes{2})),'location', ...
       'se');
plotPrefs;
xlabel('Target Volume (dB SNR)'); ylabel('Percent Correct');
title(sprintf('%s\nNarrow vs Wide Target Distribution',cl{1}));
set(gca,'xtick',[0 5 10 15 20 25],...
        'xticklabels',{'0','5','10','15','20','25'})
xlim([-5 30]); ylim([.4 1]);


% threshold histograms
subplot(6,4,14); hold on; clear h;
edges = linspace(min([fixThresh{:}]),max([fixThresh{:}]),15);
h(1) = histogram(fixThresh{1},edges);
h(1).EdgeColor = cc{cont};
h(1).FaceColor = cc{cont};
h(1).FaceAlpha = .25;
h(1).LineStyle = '--';
h(1).LineWidth = 1;
h(2) = histogram(fixThresh{2},edges);
h(2).FaceColor = cc{cont};
%legend(h,{'Narrow','Wide'}); plotPrefs;
xlabel('Threshold (dB SNR)'); ylabel('Session Count');

[h,pv] = ttest2(fixThresh{1},fixThresh{2});
[~,ps] = pvalStr(pv);
text(.1,.9,sprintf('p = %s',ps),'units','normalized');


%  b = barWithError(fixThresh,{'Narrow','Wide'});
%  b(1).EdgeColor = cc{cont};
%  b(1).FaceColor = cc{cont};
%  b(1).FaceAlpha = .25;
%  b(1).LineStyle = '--';
%  b(1).LineWidth = 1;
%  b(2).FaceColor = cc{cont};
%  [~,pval] = ttest2(fixThresh{1},fixThresh{2});
%  [psym,pstr] = pvalStr(pval);
%  text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
%  ylabel('Threshold (dB SPL)'); plotPrefs;

subplot(6,4,15); hold on; clear h;
edges = linspace(min(vertcat(fixSlopes{:})),max(vertcat(fixSlopes{:})),15);
h(1) = histogram(fixSlopes{1},edges);
h(1).EdgeColor = cc{cont};
h(1).FaceColor = cc{cont};
h(1).FaceAlpha = .25;
h(1).LineStyle = '--';
h(1).LineWidth = 1;
h(2) = histogram(fixSlopes{2},edges);
h(2).FaceColor = cc{cont};
legend(h,{'Narrow','Wide'}); plotPrefs;
xlabel(sprintf('Slope\n(\\Deltap(resp)/\\DeltadBSNR)')); ylabel(['Session ' ...
                    'Count']);

[h,pv] = ttest2(fixSlopes{1},fixSlopes{2});
[~,ps] = pvalStr(pv);
text(.1,.9,sprintf('p = %s',ps),'units','normalized');


%  b = barWithError(fixSlopes,{'Narrow','Wide'});
%  b(1).EdgeColor = cc{cont};
%  b(1).FaceColor = cc{cont};
%  b(1).FaceAlpha = .25;
%  b(1).LineStyle = '--';
%  b(1).LineWidth = 1;
%  b(2).FaceColor = cc{cont};
%  [~,pval] = ttest2(fixSlopes{1},fixSlopes{2});
%  [psym,pstr] = pvalStr(pval);
%  text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
%  ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); plotPrefs;



%% look at different target probabilities

% make a new index that includes target probabilities
a = diff(dbpI(2:end),1,2);
equiProb = all(diff(dbpI(:,2:end),1,2)==0,2)
mInd = [meanI rangeI contrastI' equiProb];
uSess = unique(mInd,'row');

% select subsets
distSelect = [6 7];
cont = 2;
ms = {'none',cc{cont}};
ls = {':','-'};

subplot(6,4,17); hold on;
clear dbp distSlopes distSense distThresh h e;
for i = 1:length(distSelect)
    
    % index
    I = all(mInd == uSess(distSelect(i),:),2) & ...
          fitErr' > 0;
    
    % dpb mean
    dbp(i,:) = mean(dbpI(I,1:end));
    
    % means
    x = snrMat(I,:);
    y = perfMat(I,:);
    mx = mean(x,1);
    my = mean(y,1);
    yerr =  std(y,[],1) ./ sqrt(sum(I));
    xf = linspace(min(x(:)),max(x(:)),100);
    
    % fit the means
    [prms,mdl] = fitLogGrid(x(:),y(:));
    
    % plot
    h(i) = bar([-5 0 5 10 15 20 25],dbp(i,:));
    h(i).LineStyle = ls{i};
    h(i).FaceAlpha = 0;
    h(i).EdgeColor = cc{cont};
    h(i).LineWidth = 1;
    h(i).EdgeAlpha = .5
    e(i) = errorbar(mx,my,yerr,...
                    ['o' cc{cont}],...
                    'linewidth',1,...
                    'MarkerFaceColor',ms{i},...
                    'MarkerSize',4);
    plot(xf,mdl(prms,xf),cc{cont},'linewidth',1,'linestyle',ls{i});
    mFA = mean(faMat(I));
    semFA = std(faMat(I))./sqrt(sum(I));
    errorbar(-5,mFA,semFA,'o','color',cc{cont},'MarkerFaceColor',ms{i},'linewidth',1,'MarkerSize',4);
    
    % save out individual fit parameters
    distSlopes{i} = mxSlopes(I);
    distSense{i} = sense(I);
    distThresh{i} = thresh(I);

end

legend(e,sprintf('biased (n=%d)',length(distSlopes{1})), ...
       sprintf('equiprob. (n=%d)',length(distSlopes{2})),'location', ...
       'se');
plotPrefs;
xlabel('Target Volume (dB SNR)'); ylabel('p(Respond)');
title(sprintf('%s\nBiased vs Equal Target Distribution',cl{cont}));
set(gca,'xtick',[-5 0 5 10 15 20 25],...
        'xticklabels',{'FA','0','5','10','15','20','25'})
xlim([-10 30]); ylim([0 1]);

subplot(6,4,18)
b = barWithError(distThresh,{'Biased','Equiprobable'});
b(1).EdgeColor = cc{cont};
b(1).FaceColor = cc{cont};
b(1).FaceAlpha = .25;
b(1).LineStyle = '--';
b(1).LineWidth = 1;
b(2).FaceColor = cc{cont};
[~,pval] = ttest2(distThresh{1},distThresh{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel('Threshold (dB SPL)'); plotPrefs;

subplot(6,4,19)
b = barWithError(distSlopes,{'Biased','Equiprobable'});
b(1).EdgeColor = cc{cont};
b(1).FaceColor = cc{cont};
b(1).FaceAlpha = .25;
b(1).LineStyle = '--';
b(1).LineWidth = 1;
b(2).FaceColor = cc{cont};
[~,pval] = ttest2(distSlopes{1},distSlopes{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); plotPrefs;



%% look at different reward contingencies

% make a new index that includes target probabilities and reward
equiProb = all(diff(dbpI(:,2:end),1,2)==0,2)
mInd = [meanI rangeI contrastI' equiProb rewAll'];
uSess = unique(mInd,'row');

for i = 1:size(uSess,1)
    uCount(i,1) = sum(all(mInd == uSess(i,:),2));
end

% select subsets
distSelect = [5 6];
cont = 1;
ms = {'none',cc{cont}};
ls = {'--','-'};

subplot(6,4,21); hold on;
clear dbp rew rewSlopes rewSense rewThresh h e a;
for i = 1:length(distSelect)
    
    % index
    I = all(mInd == uSess(distSelect(i),:),2) & ...
        fitErr' > 0;
    
    % reward labels
    rew(i,:) = mean(rewcI(I,2:end));
    
    % means
    x = snrMat(I,:);
    y = perfMat(I,:);
    mx = mean(x,1);
    my = mean(y,1);
    yerr =  std(y,[],1) ./ sqrt(sum(I));
    xf = linspace(min(x(:)),max(x(:)),100);
    
    % fit the means
    [prms,mdl] = fitLogGrid(x(:),y(:));
    
    % plot
    e(i) = errorbar(mx,my,yerr,...
                    ['o' cc{cont}],...
                    'linewidth',1,...
                    'MarkerFaceColor',ms{i},...
                    'MarkerSize',4);
    plot(xf,mdl(prms,xf),cc{cont},'linewidth',1,'linestyle',ls{i});
    mFA = mean(faMat(I));
    semFA = std(faMat(I))./sqrt(sum(I));
    errorbar(-5,mFA,semFA,'o','color',cc{cont},'MarkerFaceColor',ms{i},'linewidth',1,'MarkerSize',4);
    
    % if not reward all, indicate rewarded targets with arrow
    if uSess(distSelect(i),end) == 0
        xa = mx(rew(i,:)==1);
        ya = my(rew(i,:)==1) - yerr(rew(i,:)==1) -.05;
        a = arrow([xa' ya'-.1],[xa' ya'],...
                  'LineWidth',1,'color',[0 0 0],'Length',5)
    end
    
    % save out individual fit parameters
    rewSlopes{i} = mxSlopes(I);
    rewSense{i} = sense(I);
    rewThresh{i} = thresh(I);
    rewMean{i} = mean(y,2);

end

legend(e,sprintf('Rew. Top (n=%d)',length(rewSlopes{1})), ...
       sprintf('Rew All (n=%d)',length(rewSlopes{2})),'location', ...
       'se');
plotPrefs;
xlabel('Target Volume (dB SNR)'); ylabel('p(Respond)');
title(sprintf('%s\nReward Top vs Reward All Targets',cl{cont}));
set(gca,'xtick',[-5 0 5 10 15 20 25],...
        'xticklabels',{'FA','0','5','10','15','20','25'})
xlim([-10 30]); ylim([0 1]);

subplot(6,4,22)
b = barWithError(rewThresh,{'Rew. Top','Rew All'});
b(1).EdgeColor = cc{cont};
b(1).FaceColor = cc{cont};
b(1).FaceAlpha = .25;
b(1).LineStyle = '--';
b(1).LineWidth = 1;
b(2).FaceColor = cc{cont};
[~,pval] = ttest2(rewThresh{1},rewThresh{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel('Threshold (dB SPL)'); plotPrefs;

subplot(6,4,23)
b = barWithError(rewSlopes,{'Rew. Top','Rew All'});
b(1).EdgeColor = cc{cont};
b(1).FaceColor = cc{cont};
b(1).FaceAlpha = .25;
b(1).LineStyle = '--';
b(1).LineWidth = 1;
b(2).FaceColor = cc{cont};
[~,pval] = ttest2(rewSlopes{1},rewSlopes{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel(sprintf('Sensitivity\n(\\Deltap(resp)/\\DeltadBSNR)')); ...
    plotPrefs;

subplot(6,4,24)
b = barWithError(rewMean,{'Rew. Top','Rew All'});
b(1).EdgeColor = cc{cont};
b(1).FaceColor = cc{cont};
b(1).FaceAlpha = .25;
b(1).LineStyle = '--';
b(1).LineWidth = 1;
b(2).FaceColor = cc{cont};
[~,pval] = ttest2(rewMean{1},rewMean{2});
[psym,pstr] = pvalStr(pval);
text(.6,.9,sprintf('p = %s\n%s',pstr,psym),'units','normalized')
ylabel(sprintf('Mean Response Rate')); plotPrefs;

saveFigPDF(fmain,[900 1000],'./_aggregatePsychPlot_PC.pdf')

keyboard


