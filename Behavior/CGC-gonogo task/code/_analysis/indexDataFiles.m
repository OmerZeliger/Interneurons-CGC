function [fileList fileInd p] = indexDataFiles(dataDir)

files = dir([dataDir filesep '*.mat']);

% make a file list and index
n = 100;
cnt = 1;
for i = 1:length(files)
    load([dataDir filesep files(i).name]);
    % if there are enough trials
    [mn mi] = min([length(tt) length(resp)]);
    if mn >= n
        % add to file list
        fileList{cnt} = [dataDir filesep files(i).name];
        % classify by behavioral task type
        if params.sd(1) < params.sd(2)
            fileInd(cnt,1) = 1;
        else
            fileInd(cnt,1) = 2;
        end
        
        % classify by behavior task
        if contains(files(i).name,'_training')
            fileInd(cnt,2) = 1;
        elseif contains(files(i).name,'_testing')
            fileInd(cnt,2) = 2;
        elseif contains(files(i).name,'_offsetTesting')
            fileInd(cnt,2) = 3;
        elseif contains(files(i).name,'_optoTesting')
            fileInd(cnt,2) = 4;
        elseif contains(files(i).name,'threshold-opto')
            fileInd(cnt,2) = 5;
        end
        if sum(resp) == 0 % no responses
            fileInd(cnt,2) = 0;
        end
        
        % for sessions where statistics switched
        if size(params.targetDBShift,1) == 2
            fileInd(cnt,2) = 6;
        end
        
        % extract dates
        tmp = strfind(fileList{cnt},'_');
        dateStr = str2num(fileList{cnt}(tmp(2)+1:tmp(3)-1));
        fileInd(cnt,3) = floor(dateStr/10000);
        
        % add number of trials
        fileInd(cnt,4) = mn;
        
        % was it a recording session?
        fileInd(cnt,5) = contains(params.boothID,'rec');
        
        % add the full dateStr to the end
        fileInd(cnt,6) = dateStr;
        
        % save out params
        p{cnt} = params;
        
        cnt = cnt + 1;
    end
end




