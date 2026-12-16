function [data] = f_merge_acoustic_abc(path)
% F_MERGE_ACOUSTIC_ABC  Read all Echoview cell-export .csv files in a folder,
% drop invalid rows, and return
%   data = [datenum, Lat_S, Lon_S, Depth_mean, ABC, Sv_mean]
% Rows are sorted by time, so the result does not depend on file-name order.
% Anthony Cossio (edited for performance and clarity)
% 12/2026: import options built once and only the needed columns read;
%          time parsed without datevec string parsing; rows sorted by time.

files = dir(fullfile(path, '*.csv'));
if isempty(files)
    error('No .csv files in %s', path);
end
need = {'Interval','Date_S','Time_S','Lat_S','Lon_S','Depth_mean','ABC','Sv_mean'};
opts = detectImportOptions(fullfile(files(1).folder, files(1).name), 'FileType', 'text');
opts.SelectedVariableNames = need;
opts = setvartype(opts, 'Time_S', 'string');
opts = setvartype(opts, setdiff(need, {'Time_S'}), 'double');

allTables = cell(numel(files), 1);
for i = 1:numel(files)
    T = readtable(fullfile(files(i).folder, files(i).name), opts);
    valid = T.Interval ~= 0 & T.Depth_mean ~= 0 & T.ABC ~= -9999 & T.Lon_S ~= 999;
    allTables{i} = T(valid, :);
end
alldata = vertcat(allTables{:});

% Date_S is yyyymmdd; Time_S is HH:MM:SS.FFFF
d = alldata.Date_S;
day0 = datenum(floor(d/1e4), mod(floor(d/100), 100), mod(d, 100));
hms = double(split(strtrim(alldata.Time_S), ':'));
if size(hms, 2) ~= 3, hms = reshape(hms, [], 3); end
acousticdtnum = day0 + (hms(:,1)*3600 + hms(:,2)*60 + hms(:,3)) / 86400;

data = [acousticdtnum, alldata.Lat_S, alldata.Lon_S, alldata.Depth_mean, alldata.ABC, alldata.Sv_mean];
data = sortrows(data, 1);
end
