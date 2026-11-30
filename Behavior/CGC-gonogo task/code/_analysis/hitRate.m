function hr = hitRate(targets,responses)
%Calculate the false alarm rate
%   Detailed explanation goes here
targetTrials = logical(targets);
hr = sum(responses(targetTrials)) / sum(targetTrials);
end
