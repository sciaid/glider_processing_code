% MATFOLDER_TO_STRUCT  Load the Config and Data variables from every .mat
% file in a folder (for example .ad2 files converted to .mat in MIDAS) into
% one struct array, one element per file, so a deployment can be browsed in
% one variable.
%
% Set folderPath and run. Result: allData(k).Filename, .Config, .Data, in
% the order dir() lists the files (alphabetical). Files without Config or
% Data get an empty field and a warning.
% For telemetry echograms joined across files and calibrated, use
% f_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA.m instead.

folderPath = 'D:\My Drive\AMLR26-27_ad2_files\amlr08';   % folder of converted .mat files
matFiles = dir(fullfile(folderPath, '*.mat'));

nFiles = numel(matFiles);
allData = repmat(struct('Filename', '', 'Config', [], 'Data', []), nFiles, 1);  % preallocate

for k = 1:nFiles
    filePath = fullfile(matFiles(k).folder, matFiles(k).name);
    s = load(filePath, 'Config', 'Data');      % only these two variables
    allData(k).Filename = matFiles(k).name;
    if isfield(s, 'Config'), allData(k).Config = s.Config; end
    if isfield(s, 'Data'),   allData(k).Data   = s.Data;   end
    if ~isfield(s, 'Config') || ~isfield(s, 'Data')
        warning('Matfolder_to_struct:missing', '%s has no Config or Data.', matFiles(k).name);
    end
end
fprintf('Loaded %d files from %s\n', nFiles, folderPath);
