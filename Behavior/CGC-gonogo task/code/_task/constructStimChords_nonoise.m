function [stimf, events, target, targetF] = constructStimChords_nonoise(params)
offset = params.noiseD;

% Samples in ramps and chords
rs = params.rampD * params.fs;
cs = (params.chordDuration - params.rampD) * params.fs;

if ~exist(params.stim,'file')
    fprintf('Building stimuli...\n');
    % make the target chord
    [target, targetF] = makeTargetChord(params);
    
    % make stim
    for i = 1:params.nNoiseExemplars
        for j = 1:length(offset)
            for k = 1:length(params.attenuation)
            
                fprintf('Noise patt %02d, offset %1.2f, level %05.2f... ',i,offset(j) - params.baseNoiseD,params.attenuation(k));
                tic
                
                % make the amplitudes
                rng(i); % this ensures a fixed noise pattern for each exemplar
                blockSamps = round([params.baseNoiseD params.noiseD(j) - params.baseNoiseD + params.postTargetTime] ...
                    / params.chordDuration);
                [amps, db] = makeDRCAmps(length(blockSamps),params.mu,params.sd,params.nTones,...
                    blockSamps,params.amp70);
                
                % set all target noise backgrounds to zero, except the
                % target index
                ind = round((offset(j)+params.chordDuration) / params.chordDuration);
                switchInd = params.baseNoiseD / params.chordDuration;
                amps(:,switchInd+1:ind-1) = 0;
                amps(:,ind+1:end) = 0;
                db(:,switchInd+1:ind-1) = 0;
                db(:,ind+1:end) = 0;
                
                % noise amps
                ampsN = amps; ampsN(:,switchInd+1:end) = 0;
                dbN = db; dbN(:,switchInd+1:end) = 0;
                                
                % make noise only
                stim = makeContrastBlocks(params.fs,rs,cs,...
                    sum(blockSamps)*params.chordDuration,params.freqs,ampsN);
                stimf{1,j,i,k} = conv(stim,params.filt,'same');
                DB{1,j,i,k} = dbN;
                AMPS{1,j,i,k} = ampsN;
                                
                % add target to noise
                chordoff = params.amp70 .* ...
                    10 .^ ((params.targetDBShift(1)+params.mu-70)./20);
                ampsT = amps;
                ampsT(:,ind) = amps(:,ind) + (target' .* chordoff);
                
                % attenuate the target chord
                ampsT(:,ind) = ampsT(:,ind) .* 10^(params.attenuation(k)/20);
                dbT = db;
                dbT(:,ind) = db(:,ind) .* params.attenuation(k);
                
                % make target stim
                stim = makeContrastBlocks(params.fs,rs,cs,...
                    sum(blockSamps)*params.chordDuration,params.freqs,ampsT);
                stimf{2,j,i,k} = conv(stim,params.filt,'same');
                DB{2,j,i,k} = dbT;
                AMPS{2,j,i,k} = ampsT;
                
                
%                 if k == 6
%                     %ts = (1:length(stimf{2,j,i,k}))/params.fs;
%                     %plot(ts,stimf{2,j,i,k})
%                     subplot(3,1,1)
%                     spectrogram(stimf{2,j,i,k},2048,512,params.freqs,params.fs,'yaxis')
%                     subplot(3,1,2)
%                     imagesc(ampsT)
%                     colorbar
%                     subplot(3,1,3)
%                     ts = (1:length(stimf{2,j,i,k}))/params.fs;
%                     plot(ts,stimf{2,j,i,k})
%                     keyboard
%                 end
                toc
            end
        end
    end
    fprintf('Saving stimuli as %s\n', params.stim);
    save(params.stim,'params','stimf','target','targetF','DB','AMPS');
else
    % load it
    fprintf('Loading %s...', params.stim);
    load(params.stim);
    clear a;
    fprintf(' done\n');
end

% make events
pulseWidth = params.rampD;
for i = 1:size(stimf,2)
    tmp = zeros(1,length(stimf{1,i,1}));
    tEnd = round((offset(i)) * params.fs);
    tmp(1:pulseWidth*params.fs) = .5;
    tmp(tEnd:tEnd+(pulseWidth*2*params.fs)) = .5;
    events{i} = tmp;
    %figure;
    %plot([stimf{2,i,1,6};events{i}]');
    %keyboard
end
