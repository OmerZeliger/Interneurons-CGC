% load the data
%load OZ005_2203141435_training_opto.mat
load('D:\GitHub\gain-gonogo-oz\_data\OZ002\OZ002_2203241157_training_opto_psych.mat');

% remove trials where the mouse gave up
ntrials = min([length(tt) length(resp)]);
tt = tt(1:ntrials,:); resp = resp(1:ntrials)';
goodTrials = zeros(size(resp));
goodTrials(1:(length(resp) - find(cumsum(flipud(resp)) == 7,1,'first'))) ...
    = 1;

% compute percent correct with a moving average of 30 trials
pc_all = movmean(resp == tt(:,1) > 0, 30);

figure; 
subplot(1,4,[1 2]); hold on;
plot(pc_all,'k-');
plot(find(tt(:,4) == 1),pc_all(find(tt(:,4) == 1)),'bo');
plot([find(goodTrials==0,1,'first') find(goodTrials==0,1,'first')],...
     [0 1],'r');
axis tight; 
plot(xlim,[.5 .5],'k--');
ylabel('Percent Correct');
xlabel('Trials');

% for each trial type and laser condition
for i = 1:2
    for j = 1:2
        I = tt(:,1) == (i-1) & tt(:,4) == (j-1) & goodTrials;
        nr(i,j) = sum(resp(I));
        nt(i,j) = sum(I);
        pc(i,j) = nr(i,j) / nt(i,j);
    end
end

subplot(1,4,3); hold on;
bar(1,pc(1,1),'FaceColor','k','FaceAlpha',.5);
bar(2,pc(2,1),'FaceColor','k');
bar(4,pc(1,2),'FaceColor','b','FaceAlpha',.5);
bar(5,pc(2,2),'FaceColor','b');
set(gca,'xtick',[1 2 4 5],...
        'xticklabels',{'FA_{off}','HR_{off}','FA_{on}','HR_{on}'});
ylabel('Response Rate');
ylim([0 1]);



% for each LED trial, grab trials preceding and after to see if
% there is a prolonged effect
lI = find(tt(:,4) == 1);
npre = 10; npost = 10;
l_avg = nan(length(lI),length(-npre:npost));
for i = 1:length(lI)
    
    startI = max(1,lI(i)-npre);
    endI = min(lI(i)+npost,length(tt));
    
    l_avg(i,1:(endI-startI+1)) = resp(startI:endI);
    
end

subplot(1,4,4);
errorbar(-npre:npost,nanmean(l_avg),nanstd(l_avg) ./ ...
         sqrt(size(l_avg,2)));
ylabel('Response Rate'); xlabel('Trials from LED presentation');
