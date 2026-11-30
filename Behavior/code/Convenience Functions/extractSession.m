function sessionData = extractSession(params,tt,resp,abort,sessionType)
%extractSession Prepare individual session data for analysis
%   Detailed explanation goes here

if nargin < 5
    sessionType = "";
end
sessionType = string(sessionType);

% tt(1) = target presence
% tt(2) = offset timing
% tt(3) = noise pattern
% tt(4) = opto (if it exists)
% resp = response during response window

% standardize data to the right shape
resp = reshape(resp, [], 1);
abort = reshape(abort, [], 1);
if numel(abort) < numel(resp)
    abort(end+1) = false;
end

% get trial info
mouseID = params.IDstr;
hilo = any(strfind(params.stim, 'hilo')) || any(strfind(params.stim, 'HiLo'));
targetDelay = params.noiseD - params.baseNoiseD;
targetVolume = [0 params.targetDBShift];
idComponents = strsplit(params.IDsess, '_');
sessionDate = datetime(idComponents{2},'InputFormat','yyMMddHHmm');

% find point where mouse gives up
%TODO: offload this to a separate function? Make this optional?
goodTrials = false(size(resp));
goodTrials(1:(length(resp) - find(cumsum(flipud(resp)) == 7,1,'first'))) = true;
if isempty(goodTrials)
    sessionData = table();
    return
end
if exist('abort','var')
    goodTrials = goodTrials & ~abort;
end
%goodTrials = goodTrialsTemp;

% fill in info table
sessionData = table();

sessionData.Response = resp(goodTrials);
sessionData.TargetLevel = tt(goodTrials,1);
sessionData.TargetDB = targetVolume(tt(goodTrials,1)+1)';
if size(tt,2) > 3
    sessionData.Opto = tt(goodTrials,4);
    try
        load(fullfile(pwd,'led_calibration',params.ledCalibration));
        sessionData.OptoMW = polyval(ledCalibrationResults.curve, ...
            params.laserIntensities(sessionData.Opto + 1))';
        sessionData.OptoMW(sessionData.Opto == 0) = 0;
        sessionData.OptoMW(sessionData.OptoMW < 0) = 0;
    catch
        sessionData.OptoMW = nan(size(resp(goodTrials)));
        %%TODO: warn about missing led calibration file
    end
else
    sessionData.Opto = zeros(size(resp(goodTrials)));
    sessionData.OptoMW = zeros(size(resp(goodTrials)));
end
sessionData.Offset = targetDelay(tt(goodTrials,2))';
sessionData.MouseID(:) = string(mouseID);
if hilo
    contrastSwitch = "hilo";
else
    contrastSwitch = "lohi";
end
sessionData.ContrastSwitch(:) = contrastSwitch;
sessionData.Date(:) = sessionDate;
sessionData.SessionType(:) = sessionType;
sessionData.Note(:) = {params.note};
end