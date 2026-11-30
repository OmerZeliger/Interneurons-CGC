% setup
resultsDir = fullfile(fileparts(fileparts(which('CSD_visualization'))),'_data');
load(fullfile(resultsDir,'session_LFP.mat'));

badChannels = 25;

for i = 1:length(results)
    rawLFP = results(i).MeanLFP;

    for j = 1:length(badChannels)
        rawLFP(badChannels(j),:) = mean(rawLFP([badChannels(j)-2 badChannels(j)+2],:),1);
    end

    figure;
    subplot(1,2,1);
    surf(flip(smoothdata(downsample(smoothdata(rawLFP,2,'gaussian',50)',15)',1,'gaussian',3),1));
    lims = clim;
    clim([lims(1) 0]);
    colorbar;

    subplot(1,2,2);
    surf(flip(diff(smoothdata(downsample(smoothdata(rawLFP,2,'gaussian',50)',15)',1,'gaussian',10),2,1),1));
    lims = clim;
    clim([lims(1) 0]);
    colorbar;
end

%%
% manual labeling - first granular layer channel (from the top) to last granular layer channel
granularLayer = {[13 18],[20 24],[24 28],[12 16],[16 19],...
    [25 28],[24 28],[24 27],[17 21],[2 5],...
    [18 23],[13 16],[28 31],[24 27],[16 22],...
    [14 18],[12 15],[11 15],[26 30],[24 28],...
    [24 27],[23 27],[21 26]};
sessionID = {results.Session};

save(fullfile(resultsDir,'session_layers.mat'),"granularLayer","sessionID");