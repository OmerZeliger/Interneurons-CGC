function thresh = calculateDBThreshold(mouseID, numSessions)

if nargin < 2
    numSessions = 1;
end

addpath(fullfile(pwd, '_analysis'));
directory = fullfile(pwd, filesep, '_data', mouseID);
files = dir(fullfile(directory ,'*_testing.mat'));
[~,order] = sort({files.name}); % latest ones are sorted last alphabetically
lastXSessions = find(order > length(order) - numSessions);

resp = [];
tt = [];
abort = [];
% get the most recent numSessions sessions
for i = 1:numSessions
    currentSession = load(fullfile(directory, files(lastXSessions(i)).name));
    [~,~,~,~,goodIdx] = computePerformanceGoNoGo(currentSession.resp,currentSession.tt(:,1)>0, 1, 5);
    goodIdx = logical(goodIdx);
    resp = horzcat(resp, currentSession.resp(goodIdx));
    tt = vertcat(tt, currentSession.tt(goodIdx,:));
    abort = horzcat(abort, currentSession.abort(goodIdx));
    params = currentSession.params;
end

thresh = plotPsychometric_task(tt,resp,abort,params,0);

end