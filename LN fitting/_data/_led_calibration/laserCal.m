function [mp,mt,mpow] = laserCal(s,fs,data,fn,nreps,volts,dur,meter_range,meter_maxv)

%% play and record
fprintf('CALIBRATING LASER\n')
for i = 1:nreps
    fprintf('rep %d/%d\n',i,nreps)
    s.queueOutputData(data*10);
    [dat(i,:),times(i,:)] = s.startForeground();
end

% HPF average
%[B,A] = butter(5,100/fs/2,'low');
%md = filtfilt(B,A,mean(dat/meter_maxv*meter_range,1));

% average
mp = mean(dat/meter_maxv*meter_range,1);
mt = mean(times,1);

% get the mean power for every other second
tI = 0:(dur*2):(dur*2*length(volts))-(dur*2);
for i = 1:length(tI)
    I = mt > tI(i)+.1 & mt < tI(i)+1;
    mpow(i) = mean(mp(I));
end

if (2+2) == 5
    f1 = figure(1); clf;
    subplot(1,3,1:2)
    plot(mt,mp); xlabel('time'); ylabel('power (mw)')
    subplot(1,3,3)
    plot(volts,mpow);
    xlabel('Control Voltage'); ylabel('power (mw)');
    axis tight;
end

save([fn '.mat'],'dur','meter_range','meter_maxv',...
    'mp','mt','volts','mpow','fs');



