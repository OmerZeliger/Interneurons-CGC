function performanceThreshold = getLatestOptoThreshold(mouseID,desiredPerformance)
% find the latest psychometric curve for the mouse, and return the led
% intensity in milliwatts required to reduce mouse performance to that
% percent of their max hit rate

if nargin == 1
    desiredPerformance = 0.5;
end
filePath = fullfile(pwd,'_opto_thresholds');
files = dir(filePath);
files = string({files.name})';

mouseFiles = false(size(files));
for i = 1:length(files)
    [~,name,~] = fileparts(char(files(i)));
    mouseFiles(i) = any(strfind(name,mouseID));
end

dates = nan(sum(mouseFiles),1);

if sum(mouseFiles) == 0
    error(['No performance data found for mouse ' mouseID]);% ', setting threshold to 0.']);
    %performanceThreshold = 0;
else
    mouseFileIndices = find(mouseFiles);
    for i = 1:length(mouseFileIndices)
        trialInfo = split(files(mouseFileIndices(i)),{'_','.'});
        trialDate = datetime(trialInfo(2),'InputFormat','yyMMdd');
        dates(i) = datenum(trialDate);
    end
    
    [~,maxDateIdx] = max(dates);
    load(fullfile(char(filePath),char(files(mouseFileIndices(maxDateIdx)))));
    
    performanceThreshold = fzero(@(x) curveFunction(x) - ...
        (1 - curveParams(4) + (desiredPerformance * (curveParams(3) - (1 - curveParams(4))))),...
        curveParams(1)/curveParams(2));
end
end