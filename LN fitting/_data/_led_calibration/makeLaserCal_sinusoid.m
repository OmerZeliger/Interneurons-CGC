function [wav,volts] = makeLaserCal_sinusoid(volts,dur,fs,hz,ramp)

%range = [0 5];
%step = 20;
%dur = 1;
%fs = 1000;

%volts = linspace(range(1),range(2),step);

t = (0:1/fs:dur-1/fs);
x = cos(2*pi*hz*t+pi)'; % phase-shift by pi to get 0 at 1s intervals

wav = [];
for i = 1:length(volts)
    
    X = normalize(x,'range',[0 volts(i)]);
    
    if exist('ramp','var') & ~isempty(ramp)
        r = [ones(length(x)-ramp*fs,1); linspace(1,0,ramp*fs)'];
        X = X .* r;
    end

    wav = [wav; X; zeros(size(x))];
end





