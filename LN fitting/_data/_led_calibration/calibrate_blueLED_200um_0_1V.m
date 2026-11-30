clear all; close all;

%% setup
fs = 1000;
s = daq.createSession('ni');
s.Rate = fs;
s.addAnalogInputChannel('Dev1',0,'Voltage');
s.addAnalogOutputChannel('Dev1',[0 1 2],'Voltage');
s.Channels(1).InputType = 'SingleEnded';


%% make square stim
fn = 'laserCal_blueLED_200um_0-1V';
vrange = [0 1]; % volts
step = 20;
dur = 1;
nreps = 1;
meter_range = 10; % milliwatts
meter_maxv = 2; % volts
[wav,volts] = makeLaserCal(vrange,step,dur,fs);
data = [zeros(size(wav)) zeros(size(wav)) wav/10];

% play and record
[mp,mt,mpow] = laserCal(s,fs,data,fn,nreps,volts,dur,step,meter_range,meter_maxv);

% interpolate
volts_interp = linspace(min(volts),max(volts),1000);
pow_interp = interp1(volts,mpow,volts_interp,'pchip');

fh = figure; hold on;
plot(volts,mpow,'ok')
plot(volts_interp,pow_interp,'r');
xlabel('Voltage'); ylabel('Power (mW)');
title(fn,'interpreter','none');
saveas(fh,fn)

%% make sinusoid stim
fn = 'laserCal_blueLED_200um_0-1V_sinusoid';
hz = 40;
ramp = .100;
[wav,volts] = makeLaserCal_sinusoid(vrange,step,dur,fs,hz,ramp);
data = [zeros(size(wav)) zeros(size(wav)) wav/10];

% play and record
[mp,mt,mpow] = laserCal(s,fs,data,fn,nreps,volts,dur,step,meter_range,meter_maxv);

% interpolate
volts_interp = linspace(min(volts),max(volts),1000);
pow_interp = interp1(volts,mpow,volts_interp,'pchip');

fh = figure; hold on;
plot(volts,mpow,'ok')
plot(volts_interp,pow_interp,'r');
xlabel('Voltage'); ylabel('Power (mW)');
title(fn,'interpreter','none');
saveas(fh,fn)


