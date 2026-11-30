function prep_all_cells()

homebase = fileparts(fileparts(fileparts(which('prep_all_cells'))));

dataPath = fullfile(homebase,'_data');
files = {dir(dataPath).name};
dataFiles = files(endsWith(files,'.mat'));
processed_path = fullfile(homebase,'_results');
processedFiles = {dir(processed_path).name};
doneFiles = processedFiles(endsWith(processedFiles,'_LED.mat'));

for i = 1:length(dataFiles)
    fprintf('Now running %s (%d/%d)\n',dataFiles{i},i,length(dataFiles));
    if ~any(contains(doneFiles,dataFiles{i}(1:end-4)))
        try
            prep_cell(dataFiles{i}(1:end-4));
        catch
        end
    end
end

end