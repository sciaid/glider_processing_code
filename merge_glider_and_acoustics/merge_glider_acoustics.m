function [gridded, details] = merge_glider_acoustics(cfg)
% MERGE_GLIDER_ACOUSTICS  Merge Echoview ABC cell exports with esdglider
% glider data, for any set of frequencies (AZFP 38/67.5/125 kHz, Nortek
% 70/120 kHz).
%
% [gridded, details] = merge_glider_acoustics(cfg)
%
% Required cfg fields
%   deployment   e.g. 'amlr08-20260415'
%   sci_nc       <deployment>-delayed-sci.nc   (glider processed-L1)
%   grid_nc      <deployment>_grid-delayed-5m.nc (glider processed-L3)
%   freqs        struct array with fields
%                  khz  frequency in kHz (e.g. 67.5)
%                  dir  folder of Echoview cell exports for that frequency
%                  ecs  (optional) deployment .ecs used, written to the NetCDF
%                  ev   (optional) EV file used, written to the NetCDF
% Optional cfg fields (defaults)
%   out_dir             folder for outputs (pwd)
%   zbins               depth bin edges, m (0:5:1100); bin size must match
%                       the Echoview cell height and the glider grid
%   max_gap_s           max seconds from an Echoview interval to a glider
%                       dive sample (60; Inf = old behaviour)
%   min_cells           min cells per Echoview interval (2)
%   survey_window       [start end] datenum ([] = whole deployment)
%   bottom_check_depth  m (400); see grid_glider_abc
%   write_nc            write <grid>-acoustics.nc copy (true)
%   write_sv            also write mean Sv per bin to the NetCDF (true)
%   save_mat            save gridded_<deployment>_ABC_<f>kHz.mat (true)
%   plot                quick-look figures (false)
%   instrument          'azfp' or 'echosounder' ([] = from the grid file's
%                       esdglider global attributes)
%   serial_number       echosounder serial ([] = from the instrument_<key>
%                       variable esdglider writes, in the grid or sci file)
%
% Outputs
%   gridded   cell array, one gridded_glider_abc struct per frequency (the
%             input to Glider_paper_figures_and_maps.m)
%   details   per-frequency intermediate results (binned intervals B and
%             profile averages P) for checking
%
% Example: see run_merge_example.m

cfg = fill_defaults(cfg);
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'third_party'), fileparts(here));   % helpers; repo root (epoch2datenum)

% ---- glider data ----
glider_time = epoch2datenum(double(ncread(cfg.sci_nc, 'time')));
glider_profile = double(ncread(cfg.sci_nc, 'profile_index'));
data_gridded = read_nc_struct(cfg.grid_nc);

nf = numel(cfg.freqs);
gridded = cell(1, nf);
details = struct('khz', cell(1, nf), 'B', [], 'P', []);
for i = 1:nf
    f = cfg.freqs(i);
    t0 = tic;
    data = f_merge_acoustic_abc(f.dir);
    B = bin_echoview_cells(data(:,1), data(:,4), data(:,5), data(:,6), data(:,2), data(:,3), ...
        cfg.zbins, cfg.min_cells);
    P = cells_to_profiles(B, glider_time, glider_profile, cfg.max_gap_s);
    fprintf('[%g kHz] %d intervals, %d profiles; %d intervals had no dive sample within %g s\n', ...
        f.khz, numel(B.t), numel(P.avg_profile_num), P.n_unmatched, cfg.max_gap_s);

    if ~isempty(cfg.survey_window)
        s = P.avg_time >= cfg.survey_window(1) & P.avg_time <= cfg.survey_window(2);
        P.prfl_abc = P.prfl_abc(:, s);  P.prfl_sv = P.prfl_sv(:, s);
        for fn = {'num_pings_profil','avg_profile_num','avg_time','avg_lat','avg_lon'}
            P.(fn{1}) = P.(fn{1})(s);
        end
    end

    G = grid_glider_abc(P, data_gridded, cfg.bottom_check_depth);
    G.frequency_khz = f.khz;
    G.settings = rmfield(cfg, 'freqs');
    G.settings.echoview_dir = f.dir;
    G.settings.run_date = datestr(now, 31);
    gridded{i} = G;
    details(i).khz = f.khz; details(i).B = B; details(i).P = P;

    if cfg.save_mat
        gridded_glider_abc = G; %#ok<NASGU>  name expected by the figure script
        save(fullfile(cfg.out_dir, sprintf('gridded_%s_ABC_%skHz.mat', cfg.deployment, freq_label(f.khz))), ...
            'gridded_glider_abc');
    end
    fprintf('[%g kHz] done in %.1f s\n', f.khz, toc(t0));
end

if cfg.write_nc
    [~, base] = fileparts(cfg.grid_nc);
    out_nc = fullfile(cfg.out_dir, [base '-acoustics.nc']);
    meta = struct('instrument', cfg.instrument, 'serial_number', cfg.serial_number, ...
        'ecs', {get_opt(cfg.freqs, 'ecs')}, 'ev_file', {get_opt(cfg.freqs, 'ev')}, ...
        'settings', rmfield(cfg, 'freqs'), 'search_files', {{cfg.sci_nc}});
    append_nc_with_acoustics(cfg.grid_nc, out_nc, gridded, [cfg.freqs.khz], cfg.write_sv, meta);
end

if cfg.plot
    for i = 1:nf
        G = gridded{i};
        figure; pcolor(1:numel(G.avg_profile_num_gd), -G.zbins_gd(2:end), log10(G.ABC)); shading flat
        colorbar; xlabel('Profile number'); ylabel('Depth (m)');
        title(sprintf('%s %g kHz log10 ABC', cfg.deployment, G.frequency_khz))
    end
end
end

% ------------------------------------------------------------------
function cfg = fill_defaults(cfg)
req = {'deployment', 'sci_nc', 'grid_nc', 'freqs'};
for k = 1:numel(req)
    if ~isfield(cfg, req{k}) || isempty(cfg.(req{k}))
        error('merge_glider_acoustics:missing', 'cfg.%s is required.', req{k});
    end
end
if ~all(isfield(cfg.freqs, {'khz', 'dir'})) || ~isempty(setdiff(fieldnames(cfg.freqs), {'khz','dir','ecs','ev'}))
    error('merge_glider_acoustics:freqs', 'cfg.freqs needs fields khz and dir (optional: ecs, ev).');
end
def = struct('out_dir', pwd, 'zbins', 0:5:1100, 'max_gap_s', 60, 'min_cells', 2, ...
    'survey_window', [], 'bottom_check_depth', 400, 'write_nc', true, 'write_sv', true, ...
    'save_mat', true, 'plot', false, 'instrument', [], 'serial_number', []);
known = [req fieldnames(def)'];
extra = setdiff(fieldnames(cfg), known);
if ~isempty(extra)
    error('merge_glider_acoustics:unknown', 'Unknown cfg field(s): %s', strjoin(extra, ', '));
end
fn = fieldnames(def);
for k = 1:numel(fn)
    if ~isfield(cfg, fn{k}) || isempty(cfg.(fn{k})), cfg.(fn{k}) = def.(fn{k}); end
end
for k = 1:numel(cfg.freqs)
    if ~isfolder(cfg.freqs(k).dir)
        error('merge_glider_acoustics:dir', 'Echoview folder not found for %g kHz: %s', cfg.freqs(k).khz, cfg.freqs(k).dir);
    end
end
if ~isfile(cfg.sci_nc),  error('merge_glider_acoustics:file', 'sci_nc not found: %s', cfg.sci_nc); end
if ~isfile(cfg.grid_nc), error('merge_glider_acoustics:file', 'grid_nc not found: %s', cfg.grid_nc); end
end

function c = get_opt(freqs, name)
% per-frequency optional field as a cell array ('' where missing)
c = repmat({''}, 1, numel(freqs));
if isfield(freqs, name)
    for k = 1:numel(freqs), if ~isempty(freqs(k).(name)), c{k} = freqs(k).(name); end, end
end
end
