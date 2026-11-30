% load the data
load('D:\GitHub\CGC-gonogo\_data\OZ019\OZ019_2306081351_training_opto_psych.mat');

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
plot(find(tt(:,4) > 0),pc_all(find(tt(:,4) > 0)),'bo');
plot([find(goodTrials==0,1,'first') find(goodTrials==0,1,'first')],...
     [0 1],'r');
axis tight; 
plot(xlim,[.5 .5],'k--');
ylabel('Percent Correct');
xlabel('Trials');

nr = zeros(2,length(params.laserIntensities));
nt = zeros(2,length(params.laserIntensities));
pc = zeros(2,length(params.laserIntensities));
% for each trial type and laser condition
for i = 1:2
    for j = 1:length(params.laserIntensities)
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

bar(7,pc(1,3),'FaceColor','b','FaceAlpha',.5);
bar(8,pc(2,3),'FaceColor','b');
bar(10,pc(1,4),'FaceColor','b','FaceAlpha',.5);
bar(11,pc(2,4),'FaceColor','b');
bar(13,pc(1,5),'FaceColor','b','FaceAlpha',.5);
bar(14,pc(2,5),'FaceColor','b');
bar(16,pc(1,6),'FaceColor','b','FaceAlpha',.5);
bar(17,pc(2,6),'FaceColor','b');
set(gca,'xtick',[1 4 7 10 13 16],...
        'xticklabels',{'FA/HR_{off}','FA/HR_{20%}'...
        ,'FA/HR_{40%}','FA/HR_{60%}'...
        ,'FA/HR_{80%}','FA/HR_{100%}'});
ylabel('Response Rate');
ylim([0 1]);

%if ~isempty(strfind(params.note,'thorlabs'))
    load('D:\GitHub\CGC-gonogo\led_calibration\220323_led-calibration_thorlabs-blue-470nm-led_prizmatix-500um-50cm-cable.mat');
%else
%    load('D:\GitHub\gain-gonogo-oz\led_calibration\220323_led-calibration_prizmatix-dual-blue-460nm-led_prizmatix-500um-50cm-cable');
%end
figure(2);
plot(polyval(ledCalibrationResults.curve,params.laserIntensities),pc(2,:));
ylim([0 1]);
xlabel('Laser intensity (mW)');
ylabel('Hit rate');

figure(3);
plot(polyval(ledCalibrationResults.curve,params.laserIntensities),pc(1,:));
ylim([0 1]);
xlabel('Laser intensity (mW)');
ylabel('False alarm rate');

% for each LED trial, grab trials preceding and after to see if
% there is a prolonged effect
lI = find(tt(:,4) > 0);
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
