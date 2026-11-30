close all
% set up the sound card
%device = '2- Lynx E44';
device = 'Lynx E44';
boothID = 'booth5';
channel = [1 2 3 4];
FS = 192e3;
[s,fs] = setupSoundOutput(FS,device,channel);

%TODO: change directory to the led_testing folder, OR manually make sure
%you're in the right folder

% LED type
led = 'thorlabs-blue-470nm-led';
% splitter cable type
cable = 'prizmatix-500um-50cm-cable';

% stimuli
dur = 2 * fs;
t = 0:1/fs:dur/fs-(1/fs);
f = 20;
ch1 = zeros(1,dur);
ch2 = zeros(1,dur);
ch4 = ch1;

laserStim = constructRampedLaserStimulus(dur/fs,fs,40,0.1,0.1);
laserStim(1:end) = 0.1; % for testing full power

intensities = horzcat(0.1:0.1:0.9,1:0.2:5);
%intensities(intensities == 0.1) = 0.105;

reportedBrightness = nan(size(intensities));

prompt = {'Enter background brightness'};
backgroundBrightness = str2double(inputdlg(prompt));

i = 1;
while i <= length(intensities)
    
    ch3 = laserStim * (10/11) * intensities(i);
    stim = [ch1' ch2' ch3' ch4'];
    
    disp(['playing ' num2str(intensities(i)) 'V stimulus. Press any key to continue']);
    pause;
    
    % queue the sound
    queueOutput(s,stim,device);
    
    % play the sound
    startOutput(s,device);
    
    prompt = {['Enter brightness for ' num2str(intensities(i)) 'V in mW']};
    tempBrightness = str2double(inputdlg(prompt)) - backgroundBrightness;
    if ~isnan(tempBrightness)
        reportedBrightness(i) = tempBrightness;
        i = i+1;
    end
end

p = polyfit(intensities,reportedBrightness,2);
x = 0:0.01:max(intensities);
yhat = polyval(p,x);

hold on
scatter(intensities,reportedBrightness);
xlim([0,max(intensities)])
ylim([0,max(reportedBrightness)])
plot(x,yhat);
xlabel('Laser power (V)');
ylabel('Laser brightness (mW)');
hold off

fn = [boothID '_' datestr(datetime('today'),'yymmdd') '_led-calibration_' led '_' cable];
output = pwd;

print(fullfile(output,[fn '_plot']),'-dpng','-r300');

ledCalibrationResults.volts = intensities;
ledCalibrationResults.brightness = reportedBrightness;
ledCalibrationResults.curve = p;
save(fullfile(output,fn),'ledCalibrationResults');

close('all')
close all