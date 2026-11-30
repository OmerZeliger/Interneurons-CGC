clear all; close all;

[data,fs] = audioread('clicksWithLaser_0-5V_20pow_10reps_power_test.wav');

s = daq.createSession('ni');
s.Rate = fs;

s.addAnalogInputChannel('Dev1',0,'Voltage');
s.addAnalogOutputChannel('Dev1',[0 1 2],'Voltage');
s.Channels(1).InputType = 'SingleEnded';

nreps = 10;
max_volt = 2; % volts
range = 10; % mW



for i = 1:nreps
    fprintf('%d/%d\n',i,nreps)
    s.queueOutputData(data*10);
    [dat(i,:),times(i,:)] = s.startForeground();
end

md = mean(dat/max_volt*range);
mt = mean(times);

% get the mean power for every other second
tI = 0:2:38;
for i = 1:length(tI)
    I = mt > tI(i)+.1 & mt < tI(i)+1;
    mpow(i) = mean(md(I));
end

figure(1); clf;
subplot(1,3,1:2)
plot(mt,md); xlabel('time'); ylabel('power (mw)')
subplot(1,3,3)
plot(linspace(0,5,20),mpow);
xlabel('Control Voltage'); ylabel('power (mw)');
axis tight;
print


