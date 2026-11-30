% data were recorded on open ephys gui version 0.4.6

% setup
dataDir = fullfile(fileparts(fileparts(which('currentSourceDensity_analysis.m'))),'_data');
addpath(genpath(fullfile(fileparts(which('currentSourceDensity_analysis.m')),'read_oephys')));

% get LFP data
allFiles = dir(dataDir);
rawLFPFiles = allFiles([allFiles.isdir] & cellfun(@(X) ~isempty(X),regexp({allFiles.name},'[A-Z][A-Z][0-9][0-9]')));

% iterate over each LFP file
clear results; results = struct(); results(1) = [];
for i = 1:length(rawLFPFiles)
    fprintf('\nRunning %d out of %d\n',i,length(rawLFPFiles))
    recordings = dir(fullfile(dataDir,rawLFPFiles(i).name));
    recordings = recordings(cellfun(@(X) ~isempty(X),regexp({recordings.name},'20[0-9][0-9]-')));
    for j = 1:length(recordings)
        sampleUnit = find(contains({allFiles.name},[rawLFPFiles(i).name '_' recordings(j).name]));
        if isscalar(sampleUnit)
            % load session data
            sessionPath = fullfile(dataDir,rawLFPFiles(i).name,recordings(j).name);
            sess = Session(sessionPath);
            % continuousData.timestamps represents sample index, not actual time
            continuousData = sess.recordNodes{1, 1}.recordings{1, 1}.continuous('Rhythm_FPGA-100.0');
            fs = sess.recordNodes{1, 1}.recordings{1, 1}.info.continuous.sample_rate;
            events = sess.recordNodes{1, 1}.recordings{1, 1}.ttlEvents('Rhythm_FPGA-100.0');
            soundEvents = find(events.line==1 & events.state==true);
            eventLength = double(diff(events.timestamp(soundEvents)))./fs;
            blockStart = find(abs(eventLength-5)<0.01);


            % load in sample unit from this recording
            load(fullfile(dataDir,allFiles(sampleUnit).name));

            % find led calibration with clicks stimulus's block number
            ledCalibrationBlockIdx = find(contains({s.block.name},'clicksWithLaser'),1,'first');
            if ~isscalar(ledCalibrationBlockIdx)
                break
            end

            % sort channels by depth
            [~,channelDepthIdx] = sort(s.chanMap.ycoords);

            % find recording timestamp corresponding to led clicks block start
            k = ledCalibrationBlockIdx;
            if length(blockStart) > length(s.block)
                foundit = false;
                while ~foundit
                    if k < length(blockStart)
                        endidx = blockStart(k+1)-2;
                    else
                        endidx = length(eventLength);
                    end
                    foundit = length(diff(s.block(ledCalibrationBlockIdx).stimOn)) == length(eventLength(blockStart(k)+1:endidx))...
                        && all(abs(diff(s.block(ledCalibrationBlockIdx).stimOn) - eventLength(blockStart(k)+1:endidx)) < 0.01);
                    if ~foundit
                        k = k+1;
                    end
                end
            end

            % when click start happens (all trials)
            startTimestamp = events.timestamp(soundEvents(blockStart(k)+1:blockStart(k)+length(s.block(ledCalibrationBlockIdx).stimOn)));

            startIdx = nan(size(startTimestamp));
            for k = 1:length(startTimestamp)
                startIdx(k) = find(continuousData.timestamps == startTimestamp(k),1,'first');
            end

            sampleWindow = 0.05 * fs;
            sampleMask = [];
            for k = 1:length(startIdx)
                sampleMask = [sampleMask startIdx(k):startIdx(k)+sampleWindow-1];
            end

            clickLFP = cell(1,32);
            filteredLFP = cell(1,32);
            for k = 1:32
                clickLFP{k} = double(reshape(continuousData.samples(k,sampleMask),sampleWindow,[]));
                % filter data between .5 and 150 Hz?
                filteredLFP{k} = lowpass(clickLFP{k},150,fs);
            end
            clickLFP = clickLFP(channelDepthIdx);
            filteredLFP = filteredLFP(channelDepthIdx);
            
            % downsample to ~1000 Hz?

            %y = bandpass(x,fpass,fs) specifies that x has been sampled at a rate of fs hertz. The two-element vector fpass specifies the passband frequency range of the filter in hertz.

            meanLFP = nan(32,size(filteredLFP{k},1));
            for k = 1:32
                meanLFP(k,:) = mean(filteredLFP{k},2);
            end

            % normalize by statistics of LFP in silence
            baselineRange = startIdx(1)-(4.5*fs):startIdx(1)-1;
            baselineMean = nan(32,1);
            baselineStd = nan(32,1);
            for k = 1:32
                baselineMean(k) = mean(double(continuousData.samples(k,baselineRange)));
                baselineStd(k) = std(double(continuousData.samples(k,baselineRange)));
            end
            baselineMean = baselineMean(channelDepthIdx);
            baselineStd = baselineStd(channelDepthIdx);

            %zscoredLFP = (meanLFP-baselineMean)./baselineStd;
            % to do: is normalizing this way correct? starndard deviation seems to
            % correlate to depth and may be affected by layer identity
            %
            % hold on;
            % for i = 1:32
            %     plot(zscoredLFP(i,:));
            %     pause(.1);
            % end
            % hold off;

            %%%%%%%%%%%%%%%%%%%%%%% 3. Compute CSD %%%%%%%%%%%%%%%%%%%%%%%
            

            
            %zscoredLFP = meanLFP;

            % badChannels = [25];
            % for k = 1:length(badChannels)
            %     meanLFP(badChannels(k),:) = mean([meanLFP(badChannels(k)-2,:);meanLFP(badChannels(k)+2,:)],1);
            % end

            % take second spatial derivative across channels in each column across all timepoints
            CSD = nan(size(meanLFP,1)-4,size(meanLFP,2));
            for t = 1:size(meanLFP,2)
                CSD(:,t) = conv(meanLFP(:,t),[1 0 -2 0 1],'valid');
            end
            %imagesc(CSD);






            %CSD = CSD - CSD(:,1);

            %CSD = diff(meanLFP,2,1);
            %CSD = CSD - mean(CSD,2);





            % allFiltered = cat(3,filteredLFP{:});
            % filter = cat(3,1,0,-2,0,1);
            % trialCSD = convn(allFiltered,filter,'valid');
            % CSD = squeeze(mean(trialCSD,2))';
            % imagesc(CSD(1:20,:)-mean(CSD(1:20,:),2));
            % this doesn't seem to look very different from the other method



            % save results
            results(end+1).Session = [rawLFPFiles(i).name '_' recordings(j).name];
            results(end).baselineMean = baselineMean;
            results(end).baselineStd = baselineStd;
            results(end).RawLFP = clickLFP;
            results(end).FilteredLFP = filteredLFP;
            results(end).MeanLFP = meanLFP;
            results(end).CSD = CSD;
        end
    end
end

save(fullfile(fileparts(dataDir),'session_LFP.mat'),"results","-v7.3");