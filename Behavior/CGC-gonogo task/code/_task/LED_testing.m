% set up the sound card
device = '2- Lynx E44';
% device = 'Lynx E44';
channel = [1 2 3 4];
FS = 192e3;
[s,fs] = setupSoundOutput(FS,device,channel);

% stimuli
dur = 10 * fs;
t = 0:1/fs:dur/fs-(1/fs);
f = 20;
ch1 = randn(1,dur) * 10/11 / 20; %zeros(1,dur);
ch2 = zeros(1,dur);
ch3 = abs(sin(f*t*pi)) * 5 / 11;
ch4 = ch3;
stim = [ch1' ch2' ch3' ch4'];

% queue the sound
queueOutput(s,stim,device);

% play the sound
startOutput(s,device);


