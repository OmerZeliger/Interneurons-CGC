function prep_data(infile,outfile,w,cvfolds,version)
%% setup
% if on CUBIC login or lab computer, addpath
if contains(ops.hostname,'login') || contains(ops.hostname,'gefen')
    addpath(genpath('./_functions/'));
end

% set default file
default_input = '/cbica/home/angelonc/comp_space/_data/K184_2021-04-21_13-48-12_009_025_mu.mat';
if contains(ops.hostname,'gefen')
    default_input = '~/data/gain_opto/K184_2021-04-21_13-48-12_009_025_mu.mat';
end

%% argument handling
if nargin < 1
    infile = default_input;
end
if nargin < 2
    outfile = 'test.mat';
end
if nargin < 3
    w = .3;
end
if nargin < 4
    cvfolds = 10;
end
ops.infile = infile;
ops.outfile = outfile;
ops.w = w;
ops.cvfolds = cvfolds;

% check numeric inputs for string values
inputs2check = {'w','cvfolds'};
for i = 1:length(inputs2check)
    if isstr(ops.(inputs2check{i}))
        ops.(inputs2check{i}) = str2num(ops.(inputs2check{i}));
    end
end

%% load the data for this neuron
load(ops.infile);

%% parameters
ops.period = stimInfo.chordDuration;
ops.fs = 1/ops.period;
ops.t = 0:ops.period:ops.w-ops.period;
ops.f = stimInfo.freqs;
ops.stimInfo = stimInfo;
ops.contrast = stimInfo.sd;
ops.mean_contrast = 1/((ops.contrast(1)+ops.contrast(2))/(2*ops.contrast(1)*ops.contrast(2)));

% add block length/chord length
ops.blockLength = stimInfo.baseNoiseD;

%% stimulus formatting

% duplicate spectrogram and order
spec_r = repmat(spec',nreps,1) - mean(spec(:));
order_r = repmat(order,nreps,1);

% index the contrast,laser,scene for the whole timecourse
contrast = cleanResample(order_r(:,1)',stimInfo.baseNoiseD,stimInfo.chordDuration)';
scene = cleanResample(order_r(:,2)',stimInfo.baseNoiseD,stimInfo.chordDuration)';

% set up contrast with the true values, then normalized by its
% harmonic mean
c = contrast;

% include all times and add trial order
leds = repmat(s.block.stimInfo.allCond(:,2),nreps,1);
ledTrials = logical(cleanResample(leds',stimInfo.baseNoiseD,stimInfo.chordDuration))';

if ~exist('version','var') || isempty(version) || version == 0 % default, include everything
    ops.include = true(size(c));
elseif version == 1 % opto-off trials
    ops.include = ~ledTrials;
elseif version == 2 % opto trials
    ops.include = ledTrials;
else
    % last two contrast blocks of each led block
    ledStartStop = find(diff([~ledTrials(1);ledTrials;~ledTrials(end)]));
    contrastSwitchStart = find(diff([~contrast(1);contrast;~contrast(end)]));
    lastTwoContrasts = false(size(contrast));

    for i = 2:length(ledStartStop)
        startIndex = find(contrastSwitchStart == ledStartStop(i)) - 2;
        lastTwoContrasts(contrastSwitchStart(startIndex):ledStartStop(i) - 1) = true;
    end

    ops.STRFinclude = lastTwoContrasts;

    if version == 3 % 2nd half of opto-off trials
        ops.include = lastTwoContrasts & ~ledTrials;
    elseif version == 4 % 2nd half of opto trials
        ops.include = lastTwoContrasts & ledTrials;
    end

end

ops.order_r = order_r;

% get spikes and make a histogram
spikes = u.spikes;
edges = 0:stimInfo.chordDuration:length(spec_r) * stimInfo.chordDuration;
y = histcounts(spikes,edges)';


%% results structure
res.y = y;
res.c = c;
res.scene = scene;
res.nr = nr;
res.cellID = u.cellID;
if isfield(u, 'sessionID')
    res.sessionID = u.sessionID;
elseif isfield(u, 'sessID')
    res.sessionID = u.sessID;
else
    error('session ID not found in u');
end

% add options
ops.dataFile = ops.infile;

% save out the data
save(ops.outfile,'res','ops','u','s','spec','order','nreps');

