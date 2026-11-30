function fileName = getLatestLEDCalibration(boothID)
ledDir = fullfile('led_calibration',[boothID '*.mat']);
files = dir(ledDir);
fileNames = {files.name}';
fileParts = cellfun(@(x) split(x,'_'),fileNames,'UniformOutput',false);

fileDates = cellfun(@(x) datetime(x(2),'InputFormat','yyMMdd'),fileParts);
[~,idx] = sort(fileDates);

fileName = fileNames{idx(end)};
end