function [dp, criterion] = dPrime(hits,targetTrials,falseAlarms,noTargetTrials)
%% calculate d-prime, corrected by number of trials
% d-prime corrected so min/max values are constrained by N
% inputs:
%   hits: number of hits
%   targetTrials: number of trials where target was presented
%   falseAlarms: number of false alarms
%   noTargetTrials: number of trials where target was not presented
% alternative inputs:
%   hits: trials that had targets in them, formatted as a logical
%   targetTrials: trials where the mouse repsonded, formatted as a logical
% criterion represented as z-score above no-target distribution

% extract hit rate and fa rate if using the alternative input strategy
if nargin == 2
    targs = hits;
    resps = targetTrials;
    hits = sum(targs & resps);
    targetTrials = sum(targs);
    falseAlarms = sum(~targs & resps);
    noTargetTrials = sum(~targs);
end

% calculate hit rate and fa rate
hitRate = max(1/targetTrials, hits/targetTrials);
hitRate = min(hitRate, (targetTrials-1)/targetTrials);

falseAlarmRate = max(1/noTargetTrials, falseAlarms/noTargetTrials);
falseAlarmRate = min(falseAlarmRate, (noTargetTrials-1)/noTargetTrials);

dp = norminv(hitRate) - norminv(falseAlarmRate);

criterion = -norminv(falseAlarmRate);

%TODO: confidence intervals using maximum likelihood estimation?
% or estimate SEM using bootstrapping???
% https://github.com/kaplanas/D-Prime-Confidence-Intervals/blob/master/MLE.int.R
end