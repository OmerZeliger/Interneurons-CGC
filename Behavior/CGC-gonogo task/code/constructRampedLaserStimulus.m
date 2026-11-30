function laserStim = constructRampedLaserStimulus(duration,samplingRate,freq,amp,ramp)

% duration in seconds
% sampling rate in hz
% freq = stimulus frequency in hz
% amp = amplitude in mv(?)
% ramp = ramp length in seconds

% duration = 2;
% samplingRate = 100;
% freq = 5;
% amp = 3;
% ramp = 1;

amp = amp/2;
laserStim = -cos(2*pi*freq*(1:duration*samplingRate)/samplingRate);
scaleFactor = horzcat(amp*ones(1,length(laserStim)-ramp*samplingRate),...
    interp1([1 ramp*samplingRate],[amp 0],1:ramp*samplingRate));

laserStim = (laserStim.*scaleFactor)+scaleFactor;



end