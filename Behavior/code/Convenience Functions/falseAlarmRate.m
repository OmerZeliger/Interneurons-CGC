function fr = falseAlarmRate(targets,responses)
%Calculate the false alarm rate
%   Detailed explanation goes here
noTargetTrials = targets == 0;
fr = sum(responses(noTargetTrials)) / sum(noTargetTrials);
end

