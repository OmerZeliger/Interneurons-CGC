function [wav] = makeLaserCal(volts,dur,fs,fn)

%range = [0 5];
%step = 20;
%dur = 1;
%fs = 1000;

wav = [];
for i = 1:length(volts)
    wav = [wav; ones(fs*dur,1)*volts(i); zeros(fs*dur,1)];
end




