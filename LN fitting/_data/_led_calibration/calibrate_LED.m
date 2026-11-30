clear all; close all;

%% inputs
diam = .105;    % fiber diameter, in mm
vrange = [0 5]; % voltage range
device = sprintf('thorlabsBlueLED');
fn = sprintf('laserCal_%s_%dum_%d-%dmV',...
    device,diam*1000,vrange(1)*1000,vrange(2)*1000);
step = 40;      % number of voltage steps
meter_range = 1; % meter range in milliwatts


%% setup
fs = 1000;
s = daq.createSession('ni');
s.Rate = fs;
s.addAnalogInputChannel('Dev1',0,'Voltage');
s.addAnalogOutputChannel('Dev1',[0 1 2],'Voltage');
s.Channels(1).InputType = 'SingleEnded';


%% make square stim
% volts = [0 logspace(log10(vrange(1)+.01),log10(vrange(2)),step-1)];
volts = linspace(vrange(1),vrange(2),step);
dur = 1;
nreps = 1;
meter_maxv = 2; % volts
wav = makeLaserCal(volts,dur,fs);
data = [zeros(size(wav)) zeros(size(wav)) wav/10];

% play and record
[mp,mt,mpow] = laserCal(s,fs,data,fn,nreps,volts,dur,meter_range,meter_maxv);

% interpolate
volts_interp = linspace(min(volts),max(volts),1000);
pow_interp = interp1(volts,mpow,volts_interp,'pchip');

fh = figure;
subplot(2,1,1)
yyaxis right; hold on;
off = range(volts) * .05;
plot(volts,mpow,'ok')
plot(volts_interp+off,pow_interp,'r-');
axis tight
ylabel('Power (mW)');
yyaxis left; hold on;
plot(volts_interp-off,power2powerArea(pow_interp,diam),'b-');
plot(volts_interp,power2powerArea(pow_interp,diam),'k-','linewidth',1.5);
axis tight;
xlabel('Voltage'); ylabel('Power (mW/mm2)');
title(fn,'interpreter','none');
legend('mw/mm2','mw/mm2','data','mw','location','nw')

%% make sinusoid stim
fn2 = [fn '_sinusoid'];
hz = 40;
ramp = .100;
wav = makeLaserCal_sinusoid(volts,dur,fs,hz,ramp);
data = [zeros(size(wav)) zeros(size(wav)) wav/10];

% play and record
[mp,mt,mpow] = laserCal(s,fs,data,fn2,nreps,volts,dur,meter_range,meter_maxv);

% interpolate
volts_interp = linspace(min(volts),max(volts),1000);
pow_interp = interp1(volts,mpow,volts_interp,'pchip');


subplot(2,1,2);
yyaxis right; hold on;
off = range(volts) * .05;
plot(volts,mpow,'ok')
plot(volts_interp+off,pow_interp,'r-');
axis tight
ylabel('Power (mW)');
yyaxis left; hold on;
plot(volts_interp-off,power2powerArea(pow_interp,diam),'b-');
plot(volts_interp,power2powerArea(pow_interp,diam),'k-','linewidth',1.5);
axis tight;
xlabel('Voltage'); ylabel('Power (mW/mm2)');
title(fn2,'interpreter','none');
legend('mw/mm2','mw/mm2','data','mw','location','nw')
saveas(fh,fn)



