% RUN_MERGE_GLIDER_ACOUSTICS  Glider + Echoview ABC merge, all frequencies.
%
% Replaces scr_load_glider_and_acoustic_data_nc_two_freq.m and
% scr_merge_gridded_glider_and_acoustic_data.m (now in archive/).
% Steps, per frequency:
%   1. f_merge_acoustic_abc   read and filter the Echoview cell exports
%   2. bin_echoview_cells     depth-bin each Echoview interval
%   3. cells_to_profiles      assign intervals to glider dives, average
%   4. grid_glider_abc        bottom check, attach glider grid variables
% then save one .mat per frequency and, optionally, a copy of the glider
% grid file with abc_<freq> added (append_nc_with_acoustics).
%
% Output .mat files hold gridded_glider_abc, the input to
% Glider_paper_figures_and_maps.m.

clear
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'third_party'), fileparts(here));   % third-party helpers; repo root for epoch2datenum

%% ---- settings ----
deployment = 'amlr08-20260415';
sci_nc  = '';   % <deployment>-delayed-sci.nc  (glider processed-L1); '' = pick
grid_nc = '';   % <deployment>_grid-delayed-5m.nc (glider processed-L3); '' = pick
freqs = struct('label', {'70', '120'}, 'dir', {'', ''});   % Echoview export folders; '' = pick
zbins = 0:5:1100;          % depth bin edges (m); must match the Echoview cell height
max_gap_s = 60;            % max time from an Echoview interval to a glider dive sample (Inf = old behaviour)
survey_window = [];        % e.g. [datenum(2022,12,6,16,0,0) datenum(2023,1,11,10,44,0)]; [] = whole deployment
bottom_check_depth = 400;  % m; see grid_glider_abc
out_dir = pwd;
write_nc = true;           % write <grid>-acoustics.nc copy with abc_<freq>

%% ---- glider data ----
if isempty(sci_nc)
    [f, p] = uigetfile('*.nc', 'Select pyglider delayed-sci.nc'); sci_nc = fullfile(p, f);
end
if isempty(grid_nc)
    [f, p] = uigetfile('*.nc', 'Select pyglider grid-delayed-5m.nc'); grid_nc = fullfile(p, f);
end
glider_time = epoch2datenum(ncread(sci_nc, 'time'));
glider_profile = ncread(sci_nc, 'profile_index');
data_gridded = read_nc_struct(grid_nc);

%% ---- each frequency ----
gridded = cell(1, numel(freqs));
for i = 1:numel(freqs)
    if isempty(freqs(i).dir)
        freqs(i).dir = uigetdir(pwd, ['Pick Echoview ' freqs(i).label ' kHz export folder']);
    end
    tic
    data = f_merge_acoustic_abc(freqs(i).dir);
    B = bin_echoview_cells(data(:,1), data(:,4), data(:,5), data(:,6), data(:,2), data(:,3), zbins);
    P = cells_to_profiles(B, glider_time, glider_profile, max_gap_s);
    fprintf('[%s kHz] %d intervals, %d profiles, %d intervals with no glider dive sample within %g s\n', ...
        freqs(i).label, numel(B.t), numel(P.avg_profile_num), P.n_unmatched, max_gap_s);

    if ~isempty(survey_window)
        s = P.avg_time >= survey_window(1) & P.avg_time <= survey_window(2);
        for fn = {'prfl_abc','prfl_sv'}, P.(fn{1}) = P.(fn{1})(:, s); end
        for fn = {'num_pings_profil','avg_profile_num','avg_time','avg_lat','avg_lon'}, P.(fn{1}) = P.(fn{1})(s); end
    end

    gridded_glider_abc = grid_glider_abc(P, data_gridded, bottom_check_depth);
    gridded_glider_abc.settings = struct('deployment', deployment, 'sci_nc', sci_nc, 'grid_nc', grid_nc, ...
        'echoview_dir', freqs(i).dir, 'zbins', zbins, 'max_gap_s', max_gap_s, ...
        'survey_window', survey_window, 'bottom_check_depth', bottom_check_depth, 'run_date', datestr(now, 31));
    gridded{i} = gridded_glider_abc;
    save(fullfile(out_dir, sprintf('gridded_%s_ABC_%skHz.mat', deployment, freqs(i).label)), 'gridded_glider_abc');
    toc
end

%% ---- NetCDF copy with acoustics ----
if write_nc
    [~, base] = fileparts(grid_nc);
    out_nc = fullfile(out_dir, [base '-acoustics.nc']);
    append_nc_with_acoustics(grid_nc, out_nc, gridded, {freqs.label});
end

%% ---- quick look ----
for i = 1:numel(gridded)
    G = gridded{i};
    figure(i); clf
    pcolor(1:numel(G.avg_profile_num_gd), -G.zbins_gd(2:end), log10(G.ABC)); shading flat
    colorbar; xlabel('Profile number'); ylabel('Depth (m)');
    title(sprintf('%s kHz log10 ABC', freqs(i).label))
end
