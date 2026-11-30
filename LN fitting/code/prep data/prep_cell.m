function prep_cell(fileName)
addpath(genpath('./_functions/'))

homebase = fileparts(fileparts(fileparts(which('prep_cell'))));

dataPath = fullfile(homebase,'_data');
resultsPath = fullfile(homebase,'_results');
file = fullfile(dataPath, fileName);

% options
outfileNOLED = fullfile(resultsPath, [fileName '_noLED.mat']);
outfileLED = fullfile(resultsPath, [fileName '_LED.mat']);
w = 0.3;
cv = 10;

% no led, last two contrasts only
prep_data(file, outfileNOLED, w, cv, 3)
% led only, last two contrasts only
prep_data(file, outfileLED, w, cv, 4)
end