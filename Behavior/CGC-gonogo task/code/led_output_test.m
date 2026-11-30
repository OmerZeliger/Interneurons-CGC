channel = [1 2 3 4];
% device = 'Lynx E44';     % Booth 1
device = '2- Lynx E44';  % Booth 2
fs = 192000;
sound = zeros(fs,4);
sound(:,3) = 1;

[s,fs] = setupSoundOutput(fs,device,channel);

queueOutput(s,sound,device);
startOutput(s,device);

% stop(s);

close('all')
close all
clear all