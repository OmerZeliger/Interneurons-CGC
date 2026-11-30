close all

addpath('D:\GitHub\CGC-gonogo\_task');

outputGain = 11;

% set up the sound card
%device = '2- Lynx E44';

fs = 192e3;


% stimuli
dur = 2;
f = 20;




%%


playbackDevice = 'Speakers (Lynx E44)';
recordingDevice = 'Record 01+02 (2- Lynx E44)';
InitializePsychSound;

devList = PsychPortAudio('GetDevices');
windowsDSIdx = find(cell2mat(cellfun(@(X)~isempty(strfind(X,'MME')),{devList(:).HostAudioAPIName},'UniformOutput',false))); %#ok<STREMP>
windowsDSIdx2 = find(cell2mat(cellfun(@(X)~isempty(strfind(X,'WASAPI')),{devList(:).HostAudioAPIName},'UniformOutput',false))); %#ok<STREMP>

playbackIdx = find(cell2mat(cellfun(@(X)strcmp(X,playbackDevice),{devList(:).DeviceName},'UniformOutput',false)));
recorderIdx = find(cell2mat(cellfun(@(X)strcmp(X,recordingDevice),{devList(:).DeviceName},'UniformOutput',false)));

playbackIdx = intersect(playbackIdx,windowsDSIdx);
recorderIdx = intersect(recorderIdx,windowsDSIdx);

ph.player   = PsychPortAudio('Open',devList(playbackIdx).DeviceIndex,1,3,fs,1);
ph.recorder = PsychPortAudio('Open',devList(recorderIdx).DeviceIndex,2,3,fs,1);





testTone = (cos(2*pi*1000*(1:dur*fs)/fs))/outputGain;


testTone = envelopeKCW(testTone,5,fs);
PsychPortAudio('FillBuffer',ph.player,testTone);







recorderBuffer = 2;
PsychPortAudio('GetAudioData',ph.recorder,dur + recorderBuffer,dur + recorderBuffer);

% Start recording and playback
t.rec  = PsychPortAudio('Start',ph.recorder,1);
t.play = PsychPortAudio('Start',ph.player,1);




tic; WaitSecs(dur + recorderBuffer); toc
[recWhiteNoise,~,~,t.recGet] = PsychPortAudio('GetAudioData',ph.recorder);
PsychPortAudio('Stop',ph.recorder);






plot(recWhiteNoise);
hold on; plot(testTone);

inputGain = 1/max(recWhiteNoise(fs:2*fs));



%%






close('all')
close all