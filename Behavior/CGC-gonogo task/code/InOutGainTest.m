close all

addpath('D:\GitHub\CGC-gonogo\_task');



% 
% if false
%     outputGain = 10;
%     device = '2- Lynx E44';
%     %device = 'Lynx E44';
%     channel = [1 2 3 4];
%     FS = 192e3;
%     [s,fs] = setupSoundOutput(FS,device,channel);
%     
%     
%     dur = 2;
%     ch1 = (cos(2*pi*10000*(1:dur*fs)/fs))/outputGain;
%     ch2 = zeros(1,dur*fs);
%     stim = [ch1' ch2' ch2' ch2'];
%     
%      % queue the sound
%     queueOutput(s,stim,device);
%     
%     % play the sound
%     startOutput(s,device);
% 
%     
%     
%     close('all')
%     close all
%     clear
%     
% end


% outputGain = 11;
outputGain = 1;
toneAmp = .1;

% set up the sound card
%device = '2- Lynx E44';

fs = 192e3;


% stimuli
dur = 10;
f = 20;
freq = 10000;

play = false;
playBehav = false;
playBehavCodeWithScaling = true;
reset = true;




%%

if play
    playbackDevice = 'Speakers (2- Lynx E44)';
end
recordingDevice = 'Record 01+02 (2- Lynx E44)';
InitializePsychSound;

devList = PsychPortAudio('GetDevices');
windowsDSIdx = find(cell2mat(cellfun(@(X)~isempty(strfind(X,'MME')),{devList(:).HostAudioAPIName},'UniformOutput',false))); %#ok<STREMP>
windowsDSIdx2 = find(cell2mat(cellfun(@(X)~isempty(strfind(X,'WASAPI')),{devList(:).HostAudioAPIName},'UniformOutput',false))); %#ok<STREMP>

if play
    playbackIdx = find(cell2mat(cellfun(@(X)strcmp(X,playbackDevice),{devList(:).DeviceName},'UniformOutput',false)));
end
recorderIdx = find(cell2mat(cellfun(@(X)strcmp(X,recordingDevice),{devList(:).DeviceName},'UniformOutput',false)));

if play
    playbackIdx = intersect(playbackIdx,windowsDSIdx);
end
recorderIdx = intersect(recorderIdx,windowsDSIdx);

if play
    ph.player   = PsychPortAudio('Open',devList(playbackIdx).DeviceIndex,1,3,fs,1);
end
ph.recorder = PsychPortAudio('Open',devList(recorderIdx).DeviceIndex,2,3,fs,1);


if playBehav
    device = '2- Lynx E44';
    channel = [1 2];
    FS = 192e3;
    [s,fs] = setupSoundOutput(FS,device,channel);
end

if playBehavCodeWithScaling
    device = '2- Lynx E44';
    channel = [1 2];
    FS = 192e3;
    [s,fs] = setupSoundOutput(FS,device,channel);
    sound = [stimf{1,1,1} * params.ampF; ...
        zeros(size(stimf{1,1,1}))]';
    queueOutput(s,sound,device);
end


testTone = toneAmp*(cos(2*pi*freq*(1:dur*fs)/fs))/outputGain;
%testTone = stimf{1,1,1,1};

if play
    testTone = envelopeKCW(testTone,5,fs);
    PsychPortAudio('FillBuffer',ph.player,testTone);
end

if playBehav
    ch1 = testTone;
    ch2 = zeros(size(testTone));
    stim = [ch1' ch2'];
    
    % queue the sound
    queueOutput(s,stim,device);
end






recorderBuffer = 2;
PsychPortAudio('GetAudioData',ph.recorder,dur + recorderBuffer,dur + recorderBuffer);

% Start recording and playback
t.rec  = PsychPortAudio('Start',ph.recorder,1);
if play
    t.play = PsychPortAudio('Start',ph.player,1);
end


if playBehav
    % play the sound
    startOutput(s,device);
end

if playBehavCodeWithScaling
    startOutput(s,device);
end



tic; WaitSecs(dur + recorderBuffer); toc
[recWhiteNoise,~,~,t.recGet] = PsychPortAudio('GetAudioData',ph.recorder);
PsychPortAudio('Stop',ph.recorder);






plot(recWhiteNoise);

%inputGain = 1/max(recWhiteNoise(fs:2*fs));



%%


%20*log10(std(11*calibrated94dB)/((20e-6)*.316))


if reset
    close('all')
    close all
end