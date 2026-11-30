function plotOffsets(dat,faCutoff,lineColor);

% reformat data into a session-based stucture
cnt = 1;
for i = 1:length(dat)
    
    % date list
    dt = datetime(num2str(dat(i).offset.date'),'InputFormat', ...
                  'yyMMdd');
    
    % subtract 25ms from offsets made before July 16, 2018
    % (a bug caused the target to be moved one time bin before)
    
    % offsets (stimuli made before July 16, 2018 started 25ms
    % BEFORE the event)
    if dt < datetime(2018,07,17)
        % offsets come 25ms early
        offsets = dat(i).offset.offsets - .025;
        
    else
        % offsets come on time
        offsets = dat(i).offset.offsets;
        
    end
    
    for j = 1:length(dt)
        if ~isempty(dat(i).offset.date)
            off(cnt).date = dat(i).offset.date(j);
            off(cnt).dp = dat(i).offset.dprime(:,:,j+1); % +1 b/c
                                                         % first is zeros?
            off(cnt).hr = dat(i).offset.hr(:,:,j+1);
            off(cnt).fa = dat(i).offset.fa(:,j);
            off(cnt).contrast = dat(i).offset.contrast(j);
            off(cnt).offsets = round(offsets(:,j),3);
            off(cnt).mouse = i;
            cnt = cnt + 1;
        end
    end
end

% unique offset times
alloffs = vertcat(off.offsets);
uOffs = unique(alloffs(~isnan(alloffs)));

% extract dp and rate into variables containing all possible offsets
% preallocate some variables
dp = nan(length(off),length(uOffs),2);
rate = nan(length(off),length(uOffs),3);

% for each session
for i = 1:length(off)
    
    % offset index
    offI = ismember(uOffs,off(i).offsets);
    
    % nan index
    nanI = ~isnan(off(i).offsets);
    
    dp(i,offI,:) = off(i).dp(:,nanI)';
    rate(i,offI,1) = off(i).fa(nanI);
    rate(i,offI,2:3) = off(i).hr(:,nanI)';
    
    contrast(i) = off(i).contrast;
    
    mouse(i) = off(i).mouse;
    
end

% average each pair of columns
for i = 1:size(dp,2)/2
    I = [2*(i-1)+1 i*2];
    
    dpm(:,i,:) = squeeze(nanmean(dp(:,I,:),2));
    ratem(:,i,:) = squeeze(nanmean(rate(:,I,:),2));
    offs(i) = mean(uOffs(I));
end


% average per mouse
uM = unique(mouse);
mdp = nan(length(uM),2,length(offs),2);
mr = nan(length(uM),2,length(offs),3);
prms = nan(length(uM),2,3);
tau = nan(length(uM),2);
for m = 1:length(uM)
    for i = 1:2
        
        I = contrast == i & mouse == uM(m);
        
        mdp(m,i,:,:) = nanmean(dpm(I,:,:));
        mr(m,i,:,:) = nanmean(ratem(I,:,:));
        
%          % fit dprime at threshold with an exponential
%          y = squeeze(dpm(I,:,1));
%          if ~isempty(y) & ~any(isnan(y))
%              x = repmat(offs,size(y,1),1);
%              [prms(m,i,:),mdl,tau(m,i)] = fitExp(x(:),y(:));
%              f = fit(mean(x)',mean(y)','exp2');
%              FIT(m,i,:) = coeffvalues(f);
%          end

    end
end

% compute slope between first two points
dt1 = abs((mdp(:,1,1,1) - mdp(:,1,2,1)) ./ (offs(1)-offs(2)));
dt2 = abs((mdp(:,2,1,1) - mdp(:,2,2,1)) ./ (offs(1)-offs(2)));


% bootstrapped exponential fits
fprintf('Bootstrapped exp fits... ');
xfit = linspace(min(offs),max(offs),100);
samps = nan(1000,2,5);
clear prms tau;
for i = 1:1000
    
    if ~mod(i,100)
        fprintf('%d%% ',i/10);
    end
    % sample with replacement
    rs = randsample(size(mdp,1),size(mdp,1),true);
    
    % fit each contrast
    for j = 1:2
        
        % sample mean
        sm = squeeze(nanmean(mdp(rs,j,:,1)));
        samps(i,j,:) = sm;
        
        % sample fit
        if j == 2
            m1 = 2;
            m2 = -1;
        else
            m1 = 1;
            m2 = 1;
        end
        p0 = [m1*min(sm(1:end-1)) m2*range(sm(1:end-1)) .1];
        [prms(i,j,:),mdl,tau(i,j)] = fitExp(offs(1:end-1)',sm(1:end-1),p0);
        
        if any(tau(i,j) == 0 )
            f22 = figure(22); clf; hold on
            plot(offs',sm,'.');
            plot(xfit,mdl(prms(i,j,:),xfit),'r');
            plot(xfit,mdl(p0,xfit),'k');
            disp(i);
            
            hold

            keyboard
        end
        
    end
    
end

%dm = mahal(tau,repmat(median(tau),length(tau),1))

% remove outliers
stdExcl = 3;
out = any([tau(:,1) > mean(tau(:,1)) + stdExcl*std(tau(:,1)) ...
           tau(:,1) < mean(tau(:,1)) - stdExcl*std(tau(:,1)) ...
           tau(:,2) > mean(tau(:,2)) + stdExcl*std(tau(:,2)) ...
           tau(:,2) < mean(tau(:,2)) - stdExcl*std(tau(:,2))],2);



% compute ns
for i = 1:2
    
    n(i) = min(squeeze(sum(~isnan(mdp(:,i,:,1)))));
    
end

% plot average dprime (threshold)
f3 = figure(31); clf;
clear p;
subplot(4,4,[1 2]); hold on
for i = 1:2
    p(i) = errorbar(offs,squeeze(nanmean(mdp(:,i,:,1))),...
                    squeeze(nanstd(mdp(:,i,:,1))) ./ sqrt(n(i)),...
                    'o-','Color',lineColor(i,:),'LineWidth',1,...
                    'MarkerSize',4,'MarkerFaceColor',lineColor(i,:));
    text(.07,.85+((i-1)*.05),sprintf('n = %d',n(i)),...
         'Color',lineColor(i,:),'units','normalized');
end
xlim([-0.05 1.05]);
ylim([0 3])
plot([0 0],ylim,'k--');
set(gca,'XTick',[0 offs]);
set(gca,'XTickLabelRotation',45)
title('Threshold SNR');
xlabel('Time (s)');
ylabel('d''');
legend(p,'Low-to-High','High-to-Low','location','ne');
plotPrefs;
hold off

% plot average dprime (high SNR)
clear p;
subplot(4,4,[3 4]); hold on
for i = 1:2
    p(i) = errorbar(offs,squeeze(nanmean(mdp(:,i,:,2))),...
                    squeeze(nanstd(mdp(:,i,:,2))) ./ sqrt(n(i)),...
                    'o-','Color',lineColor(i,:),'LineWidth',1,...
                    'MarkerSize',4,'MarkerFaceColor',lineColor(i,:));
end
xlim([-0.05 1.05]);
plot([0 0],ylim,'k--');
set(gca,'XTick',[0 offs]);
set(gca,'XTickLabelRotation',45)
title('Highest SNR');
xlabel('Time (s)');
ylabel('d''');
legend(p,'Low-to-High','High-to-Low','location','ne');
plotPrefs;
hold off

% threshold hit rate
subplot(4,4,[5 6]); hold on
linestyles = {'--','-'};
plotI = [1 2];
cnt = 0;
for i = 1:2
    markFill = {'none',lineColor(i,:)};
    for j = 1:2
        cnt = cnt + 1;
        p(cnt) = errorbar(offs,squeeze(nanmean(mr(:,i,:,plotI(j)))),...
                          squeeze(nanstd(mr(:,i,:,plotI(j)))) ./ sqrt(n(i)),...
                          'o','Color',lineColor(i,:),'LineWidth',1,...
                          'MarkerSize',4,'LineStyle',linestyles{j},...
                          'MarkerFaceColor',markFill{j});
        text(.070,.85+((i-1)*.05),sprintf('n = %d',n(i)),...
             'Color',lineColor(i,:),'units','normalized');
        
    end
end
xlim([-0.05 1.05]); ylim([0 1]);
plot([0 0],ylim,'k--');
set(gca,'XTick',[0 offs]);
set(gca,'XTickLabelRotation',45)
legend(p,'Low-to-High (FA)','Low-to-High (HIT)',...
       'High-to-Low (FA)','High-to-Low (HIT)',...
       'location','ne');
xlabel('Time (s)');
ylabel('p(respond)');
plotPrefs;
hold off


subplot(4,4,[7 8]); hold on
plotI = [1 3];
cnt = 0;
for i = 1:2
    for j = 1:2
        cnt = cnt + 1;
        p(cnt) = errorbar(offs,squeeze(nanmean(mr(:,i,:,plotI(j)))),...
                          squeeze(nanstd(mr(:,i,:,plotI(j)))) ./ sqrt(n(i)),...
                          'o','Color',lineColor(i,:),'LineWidth',1,...
                          'MarkerSize',4,'LineStyle',linestyles{j});
        
    end
end
xlim([-0.05 1.05]); ylim([0 1]);
plot([0 0],ylim,'k--');
set(gca,'XTick',[0 offs]);
set(gca,'XTickLabelRotation',45)
legend(p,'Low-to-High (FA)','Low-to-High (HIT)',...
       'High-to-Low (FA)','High-to-Low (HIT)',...
       'location','ne');
ylabel('p(respond)');
plotPrefs;
hold off

subplot(4,4,13); hold on
scatter(offs,squeeze(samps(end-10,1,:)),20,'r','filled')
plot(xfit,mdl(prms(end-10,1,:),xfit),'r','LineWidth',1)
scatter(offs,squeeze(samps(end-10,2,:)),20,'b','filled')
plot(xfit,mdl(prms(end-10,2,:),xfit),'b','LineWidth',1)
set(gca,'xtick',[0 offs])
set(gca,'XTickLabelRotation',45)
xlabel('Target Offset (s)');
ylabel('Sample d''');
plotPrefs;
title(sprintf('Sample exponential fits\n(1 bootstrap)'))

subplot(4,4,14); hold on
errorbar(1,mean(tau(~out,1)),...
                    prctile(tau(~out,1),2.5) - mean(tau(~out,1)),...
                    prctile(tau(~out,1),97.5) - mean(tau(~out,1)),...
         'ro','LineWidth',1);
errorbar(2,mean(tau(~out,2)),...
                    prctile(tau(~out,2),2.5) - mean(tau(~out,2)),...
                    prctile(tau(~out,2),97.5) - mean(tau(~out,2)),...
         'bo','LineWidth',1);
xlim([.5 2.5])
set(gca,'xtick',[1 2]);
set(gca,'xticklabels',{'High Contrast','Low Contrast'})
ylabel('Time Constant (s)')
title(sprintf('Low and high contrast time constants\n(mean+-95%%CI,1000 bootstraps)'));
plotPrefs;

subplot(4,4,15); hold on
scatter(log(tau(:,1)),log(tau(:,2)), ...
        10,'k','filled')
scatter(log(tau(out,1)),log(tau(out,2)),10,'xr');
legend('original data','outliers','location','se');
title('Bootstrapped tau and outliers');
xlabel('log(tau) high');ylabel('log(tau) low'); plotPrefs;

subplot(4,4,16); hold on
edges = 0:.005:.25;
histogram(tau(~out,2),edges);
histogram(tau(~out,1),edges);
legend('low contrast','high contrast');
title('Tau distributions');
xlabel('tau'); ylabel('count'); plotPrefs;

saveFigPDF(f3,[800 500],'./_offsetSummary.pdf');

keyboard

