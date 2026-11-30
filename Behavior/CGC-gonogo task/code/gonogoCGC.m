function gonogoCGC(ID,STAGE,paramFile,condition,note)
close all
clearvars -except ID STAGE paramFile condition note
delete(instrfindall)
dbstop if error
DisableKeysForKbCheck(133);

if ~exist('note','var') || isempty(note)
    note = [];
end
if nargin < 4 || ~exist('condition','var')
    condition = 'hilo'; % other input is 'lohi'
end
if nargin < 3 || ~exist('paramFile','var')
    paramFile = 'booth1-params.txt';
end
if nargin < 2 || ~exist('STAGE','var')
    STAGE = 0;
end
if nargin < 1 || ~exist('ID','var')
    ID = 'OZ999';
end

addpath(genpath('_analysis'));
addpath(genpath('_task'));

%% SETUP
% load parameter file for this computer
[params, fs] = loadParameters(fullfile('_params',paramFile));

% set up four channels - [sound events opto zeros]
params.channel = [1 2 3 4];


% setup sound output device
[s,params.fs] = setupSoundOutput(fs,params.device,params.channel);

% directory stuff:
params.IDstr    = ID;
params.base     = pwd;
params.data     = [pwd filesep '_data' filesep params.IDstr];
params.hex      = [pwd filesep '_hex'];
params.stage    = STAGE;
params.note     = note;
params.filtdir  = 'D:\GitHub\filters';
if ~exist(params.data,'dir')
    mkdir(params.data);
end
if ~exist(params.filtdir,'dir')
    error('Filter directory not found, pull from GitHub.');
end

%% PARAMETERS
% stimulus parameters
%%TODO: add opto parameters as well
params.seed         = 1997;
params.filt         = load([params.filtdir filesep params.filtFile]);
params.filt         = params.filt.FILT;
params.toneF        = 15e3;
params.baseNoiseD   = 3;
params.amp70        = .1;
params.rampD        = .005;
%params.nTones       = 34;
%params.freqs        = 4e3 * (2 .^ (([0:params.nTones-1])/10)); % this is n freqs spaced 1/6 octave apart
params.nTones       = 33;
params.freqs        = 4e3 * (2 .^ ((0:params.nTones-1)/8));
params.mu           = 50;
if strcmp(condition,'lohi')
    params.sd = [5 15];
elseif strcmp(condition,'hilo')
    params.sd = [15 5];
end
params.contrastCondition = condition;
params.stimVersion = '240528'; % stim version - update to create new stimuli
params.chordDuration = .025;
params.nNoiseExemplars = 5;
params.postTargetTime = 1; % duration of opto after final possible target presentation

% task parameters
params.holdD    = 1.5;
params.respD    = 1.2;
params.timeoutD = 10.0;

% setting target timing and likelihood
params.noiseD = params.baseNoiseD + [.05 .1 .25 .5 1];
params.offsetP = [.2 .2 .2 .2 .2]; % timing probability

% set the seed
params.initialRNGState = rng(params.seed);

% go into task sequence
cnt = 1;
while cnt <= length(STAGE)
    switch STAGE(cnt)
        case -1
            disp('RUNNING LICK TUBE PRIMING')
            prime(params);
            
        case 0
            disp('RUNNING HABITUATION');
            habituation(params);
            
        case 1
            disp('RUNNING TRAINING');            
            params.targetDBShift = 25;
            params.stimLabel = 'training';
            
            training(s,params); 
            
        case 1.1
            disp('RUNNING TRAINING W. ABORT');
            params.targetDBShift = 25;
            params.stimLabel = 'training';
            
            training_abort(s,params);
            
        case 1.01
            disp('RUNNING TRAINING W. OPTO');
            params.targetDBShift = 25;
            params.stimLabel = 'training_opto';
            params.opto = true;
            
            training_opto(s,params);
            
        case 1.02
            disp('RUNNING PSYCHOMETRIC CURVE TRAINING W. OPTO');
            % get right level of opto per mouse
            minOpto = .1;
            maxOpto = .5;
            params.targetDBShift = 25;
            params.stimLabel = 'training_opto';
            params.opto = true;
            params.laserIntensities = [0 linspace(minOpto,maxOpto,5)]; 
            
            training_opto_psych(s,params);
            
        case 2.01
            disp('RUNNING OFFSET TESTING WITH OPTO');
            offsets_opto(s,params);
            
        case 2.02
            disp('RUNNING PSYCH - MIDDLE DB (REWARD ALL) WITH OPTO');
            params.targetDBShift = [linspace(6.8,25,5)]; % target volumes
            params.dbP = [.5 .1 .1 .1 .1 .1];      % target volume probabilities
            params.rewCont = [0 1 1 1 1 1];        % reward contingency (0=timeout,1=reward,2=noreward)
            params.stimLabel = 'testingWide';
            
            opto_targetdb_psych(s,params);
         
        case 2.03
            disp('RUNNING PSYCH - LOW DB (REWARD ALL) WITH OPTO');
            params.targetDBShift = [linspace(3,25,5)]; % target volumes
            params.dbP = [.5 .1 .1 .1 .1 .1];      % target volume probabilities
            params.rewCont = [0 1 1 1 1 1];        % reward contingency (0=timeout,1=reward,2=noreward)
            params.stimLabel = 'testingQuiet';
            
            opto_targetdb_psych(s,params);
            
        case 2.04
            disp('RUNNING PSYCH - HIGH DB (REWARD ALL) WITH OPTO');
            params.targetDBShift = [linspace(6.8,35,5)]; % target volumes
            params.dbP = [.5 .1 .1 .1 .1 .1];      % target volume probabilities
            params.rewCont = [0 1 1 1 1 1];        % reward contingency (0=timeout,1=reward,2=noreward)
            params.stimLabel = 'testingLoud';
            
            opto_targetdb_psych(s,params);
    end
    cnt = cnt + 1;
end

close('all')
close all
clear all