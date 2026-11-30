function sessionTables = extractSessionsOfType(directory,sessionType)
%% extract all sessions of a particular type from a directory
% if sessionType is not given, will extract all sessions
% returns each session as a table in a cell
% uses extractSession

%% prepare the data
if nargin == 1 || isempty(sessionType)
    sessionType = '';
else
    sessionType = char(sessionType);
end

%% get the paths to all sessions of the given type
files = dir(fullfile(directory ,['*' sessionType '.mat']));
sessionPaths = cellfun(@(path,name) string([path filesep name]),{files.folder}',{files.name}');

if ~isempty(sessionType)
    sessionTypes = @(x) string(sessionType);
else
    sessionTypes = string({files.name})'; 
    sessionTypes = split(sessionTypes,{'_','.'});
    sessionTypes = sessionTypes(:,end-1);
end

sessionTables = cell(length(files),1);
for i = 1:length(files)
    sessionInfo = load(sessionPaths(i));
    if isfield(sessionInfo,'abort')
        sessionTables{i} = extractSession(...
            sessionInfo.params,...
            sessionInfo.tt,...
            sessionInfo.resp,...
            sessionInfo.abort,...
            sessionTypes(i));
    else
        sessionTables{i} = extractSession(...
            sessionInfo.params,...
            sessionInfo.tt,...
            sessionInfo.resp,...
            zeros(size(sessionInfo.resp)),...
            sessionTypes(i));
    end
end
end