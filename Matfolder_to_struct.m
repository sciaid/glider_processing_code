folderPath = 'D:\My Drive\AMLR26-27_ad2_files\amlr08'
matFiles = dir(fullfile(folderPath, '*.mat'));

% Preallocate a struct array
nFiles = length(matFiles);
allData(nFiles) = struct('Filename', '', 'Config', [], 'Data', []);

for k = 1:nFiles
    filePath = fullfile(matFiles(k).folder, matFiles(k).name);

    % Load only Config and Data from the file
    s = load(filePath, 'Config', 'Data');

    allData(k).Filename = matFiles(k).name;
    allData(k).Config   = s.Config;
    allData(k).Data     = s.Data;
end