function [p,soundResponsiveEffectSize,nullDist,halfSTAdist] = STRF_shuffleTest(ops,nShuffle)
% divide stimulus into minute-long chunks
% calculate STRF from each chunk
% randomly select pairs of chunks and calculate correlation coefficient between STRFs from each chunk
% repeat nShuffle times (try for at least 200)
% then, repeat with the stimulus shuffled
% is the real correlation significantly higher than the shuffled correlation?
% if so, the unit has a reliable STRF
% method from escabi et al (2014)

addpath(fullfile(fileparts(which("STRF_shuffleTest.m")),'_functions'));

% load data
load(ops.infile);
% seed rng for consistent results
rng(1997);

%% stimulus formatting:
% duplicate spectrogram and order
spec_r = repmat(spec',nreps,1) - mean(spec(:));
X = lagDesignMatrix(spec_r,length(ops.t))';

% get spikes and make a histogram
spikes = u.spikes;
edges = 0:stimInfo.chordDuration:length(spec_r) * stimInfo.chordDuration;
[~,~,spkTime] = histcounts(spikes,edges);

% create mask for transition timing
tmp = [ones(1,ops.fs) zeros(1,ops.fs*(ops.blockLength-1))];
trans = logical(repmat(tmp,1,length(ops.include)/length(tmp))');

% if selected, create mask for led transition times
% (first two contrast blocks after led on or off)
if ~ops.includeLEDtrans
    tmp = [ones(1,ops.fs*(2*ops.blockLength)) zeros(1,ops.fs*(2*ops.blockLength))];
    ledtrans = repmat(tmp,1,length(ops.include)/length(tmp))';
    trans = trans | ledtrans;
end

steadyStateTimes = find(~trans);
steadyStateSpikes = intersect(spkTime,steadyStateTimes);

edges = 0:80*ops.fs:length(ops.include); % divide session into blocks of 80 seconds
[~,~,bins] = histcounts(steadyStateSpikes,edges);

corrs = nan(1,nShuffle);
% calculate STA correlation nShuffle times
for i = 1:length(corrs)
    chunks = randi(length(edges)-1,[1 2]);
    while diff(mod(chunks,(length(edges)-1)/nreps))==0
        chunks = randi(length(edges)-1,[1 2]);
    end
    corrs(i) = corr(mean(X(steadyStateSpikes(bins==chunks(1)),:),1)',mean(X(steadyStateSpikes(bins==chunks(2)),:),1)');
end

corrsNull = nan(1,nShuffle);
% calculate expected correlation due to stimulus autocorrelation
for i = 1:length(corrsNull)
    chunks = randi(length(edges)-1,[1 2]);
    while diff(chunks)==0
        chunks = randi(length(edges)-1,[1 2]);
    end
    % offset spike timing by a random amount (but still preserve location within block)
    offset = (randi((length(order)/8)-1) + ((length(order)/8)*(randi(nreps)-1)))*8*ops.blockLength*ops.fs;
    chunk1idx = steadyStateSpikes(bins==chunks(1)) + offset; chunk1idx = mod(chunk1idx,length(X)); chunk1idx(chunk1idx==0) = length(X);
    chunk2idx = steadyStateSpikes(bins==chunks(2)) + offset; chunk2idx = mod(chunk2idx,length(X)); chunk2idx(chunk2idx==0) = length(X);
    corrsNull(i) = corr(mean(X(chunk1idx,:),1)',mean(X(chunk2idx,:),1)');
end

[~,p,~,stats] = ttest2(corrs,corrsNull,'Vartype','unequal');
soundResponsiveEffectSize = (mean(corrs) - mean(corrsNull))/sqrt(mean(stats.sd.^2));
nullDist = corrsNull;
halfSTAdist = corrs;

end