function performanceThreshold = getLatestVolumeThreshold(mouseID,cond,desiredPerformance)
% find the latest psychometric curve for the mouse, and return the target
% db required to reduce mouse performance to that percent of their max hr

if nargin == 1
    desiredPerformance = 0.5;
end
filePath = fullfile(pwd,'_db_thresholds',[mouseID '*' cond '_volumePsychCurve.mat']);
files = dir(filePath);

if isempty(files)
    error(['No ' cond ' performance data found for mouse ' mouseID]);%%ORL54b ', setting threshold to 12.']);
    %performanceThreshold = 12;
else
    fileNames = {files.name}';
    fileParts = cellfun(@(x) split(x,'_'),fileNames,'UniformOutput',false);
    
    fileDates = cellfun(@(x) datetime(x(2),'InputFormat','yyMMdd'),fileParts);
    [~,idx] = sort(fileDates);
    
    fileName = fileNames{idx(end)};
    
    load(fullfile(pwd,'_db_thresholds',fileName));
    
    performanceThreshold = fzero(@(x) curveFunction(x) - ...
        (curveParams(3) + (desiredPerformance * (1- curveParams(4) - curveParams(3)))),...
        curveParams(1)/curveParams(2));
end

end