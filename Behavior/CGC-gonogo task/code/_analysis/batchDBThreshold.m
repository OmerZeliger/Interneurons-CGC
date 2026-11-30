function batchDBThreshold(miceID, numSessions)
% miceID assumed to be a column of strings
dbThresholds = zeros(length(miceID),1);
performanceLevel = .5*ones(size(dbThresholds));
for i = 1:length(miceID)
    dbThresholds(i) = calculateDBThreshold(char(miceID(i)), numSessions);
end

thresholdsByMouse.mouseOrder = miceID;
thresholdsByMouse.dbThresholds = dbThresholds;
thresholdsByMouse.performanceLevel = performanceLevel;
save(fullfile(pwd, '_db_thresholds', [datestr(datetime("today"),'yymmdd') '_miceDbThresholds']), 'thresholdsByMouse');
end