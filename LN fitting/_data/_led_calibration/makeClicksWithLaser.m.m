function makeClicksWithLaser(vrange,step,shape,ramp,hz)

%% make the noise
dur = .5; % time in secs of click train
duty = .25; % percentage of time the click will be on during rate cycle
rate = 10; % number of times a click will play per second
ISI = .5; % time in secs between click trains
reps = 2; % number of click trains per event
fs = 200e3;
seed = 1989;
rng(seed);

load('D:\GitHub\filters\20210616_OpenEphys_3k-50k_fs200k_kcw');

noise = randn(1,fs*duty/rate);
noise = noise - mean(noise);
noise = envelopeKCW(noise,5,fs) .*10 ^ (-(10/20));
noise = conv(noise,FILT,'same');
noise = [noise zeros(1,round(fs*(1/rate*(1-duty))))];
noise = [repmat(noise,1,dur*rate) zeros(1,ISI*fs)];


%% make the laser stimulus
vrange = [0 5]; % volts
step = 20;
% volts = [0 logspace(log10(vrange(1)+.01),log10(vrange(2)),step-1)];
volts = linspace(vrange(1),vrange(2),step);
fn = sprintf('clicksWithLaser_%d-%dmV_%dpowers_%s',...
    vrange(1)*1000,vrange(2)*1000,step,shape)

if strcmp(shape,'square')
    pulse = ones(1,fs*.6);
    
elseif strcmp(shape,'sinusoid')
    ramp = .1;
    hz = 40;
    t = (0:1/fs:0.6-1/fs);
    x = cos(2*pi*hz*t+pi)'; % phase-shift by pi to get 0 at 1s intervals
    x = normalize(x,'range');
    r = [ones(length(x)-ramp*fs,1); linspace(1,0,ramp*fs)'];
    pulse =  x .* r;
    
end

%% construct the sound
clicks = [noise noise];
event = [ones(1,.005*fs)*.5 zeros(1,length(clicks)-.005*fs)];
laser = [zeros(1,fs*.9) pulse zeros(1,fs*.5)];
order = 1:length(volts);

sound = zeros(length(order)*length(event),3);
for i = 1:length(order) 
    I = (i-1)*length(event) + 1 : i*length(event);
    
    sound(I,:) = [clicks' event' laser'.*volts(order(i))];
end

powers = volts;

audiowrite([fn '.wav'],sound,fs);
save([fn '_stimInfo.mat'],'fs','order','powers','FILT');