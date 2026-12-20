% GLIDER_PAPER_FIGURES_AND_MAPS  Krill density (g m-2), biomass and figures
% for one deployment and one frequency - CSR, AMC
%
% Inputs
%   grid_file  gridded_<deployment>_ABC_<f>kHz.mat written by
%              merge_glider_acoustics (run_merge_example.m). It already
%              holds only the survey window, if one was set there.
%   cf_file    .mat with the CFS table from conversion_factors/calculate_cf_glider
%              (save('CF_Copa_2025_26.mat', 'CFS')). An old file holding a
%              single UFF_Copa value also works.
%
% Biomass method: Jolly, G.M. and Hampton, I. 1990. A stratified random
% transect design for acoustic surveys of fish stocks. Canadian Journal of
% Fisheries and Aquatic Sciences, 47: 1282-1291. Dives are grouped into
% transects (define_transects: NW-SE lines across Bransfield Strait;
% connecting legs left out) and
% the stratum mean and variance come from length-weighted transect means
% (jolly_hampton). A second estimate, the gridded bootstrap of
% WG-ASAM-2025-15 (gridded_bootstrap: dives averaged in 0.2 x 0.1 deg cells,
% cell means bootstrapped), and the per-dive mean are printed beside it.
%
% Optional: m_map (https://www.eoas.ubc.ca/~rich/map.html) with GSHHS and
% ETOPO for the map in Figure 3; it is skipped if m_map is not on the path.

here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'third_party'));                   % colorcet
addpath(here);                                            % freq_label

% ---- settings ----
deployment = 'amlr08-20260415';
out_dir    = 'C:\data\amlr08-20260415\acoustics';         % cfg.out_dir of the run file
freq_khz   = 67.5;
grid_file  = fullfile(out_dir, sprintf('gridded_%s_ABC_%skHz.mat', deployment, freq_label(freq_khz)));
cf_file    = 'C:\data\krill_lengths\CF_Copa_2025_26.mat'; % from calculate_cf_glider
cf_column  = 'Copa';      % LFD column of the CFS table to use
acoustic_units = 'ABC';   % 'ABC' (sa, m2 m-2) or 'NASC' (sA, m2 nmi-2); the CF must be for the same quantity
z_int_max  = 250;         % integrate from the surface to this depth (m)
chl_z_max  = 100;         % chlorophyll integrated/averaged over 0 to this depth (m)
% Survey stratum for biomass: a .csv of the polygon corners (two columns,
% lon and lat, decimal degrees, one vertex per row, no header), kept with
% the season's products so the area is traceable and the same each year.
stratum_file   = fullfile(fileparts(mfilename('fullpath')), 'strata', 'Glider_Bransfield_substratum_v01.csv'); % glider sub-stratum, ~13,070 km2 (see file header); '' = use survey_area_m2
survey_area_m2 = 9.0e9;   % used only when stratum_file is '' (Bransfield 9.0e9; Cape Shirreff 3.3e9; source to document)
zoom_profiles  = [];      % e.g. 150:300 for a close-up echogram in Figure 6; [] = none
% Transects for the Jolly and Hampton (1990) estimate (see define_transects).
% Bransfield: the NW-SE lines across the strait are transects; the
% connecting legs along the strait are left out. line_bearing [] = estimated
% from the track (printed); set it (e.g. -40) if the estimate is off.
tr_opts = struct('line_bearing', [], 'tolerance', 35, 'turn_km', 5, 'min_span_km', 20);
% After checking the transect map, leave out transects by their map
% number (re-check the numbers if you change any other tr_opts setting):
tr_opts.exclude = [];                                     % e.g. [3 11]
% or set the lines by hand:
% tr_opts.windows = [datenum(...) datenum(...); ...];   % one row per transect
flab = sprintf('%g kHz', freq_khz);

load(grid_file);          % gridded_glider_abc
G = gridded_glider_abc;

% Depth rows from the bin edges, so the code works for any bin size.
% zbins_gd are bin edges; row i spans zbins_gd(i) to zbins_gd(i+1).
nrow  = size(G.ABC, 1);
z_top = G.zbins_gd(1:nrow);   z_top = z_top(:);
z_bot = G.zbins_gd(2:nrow+1); z_bot = z_bot(:);
z_mid = (z_top + z_bot) / 2;
int_rows   = z_bot <= z_int_max;   % rows fully within 0 to z_int_max
chl_rows   = z_bot <= chl_z_max;
nprof = size(G.ABC, 2);
prof_x = 1:nprof;
t_prof   = G.avg_time_gd(:)';           % per-profile time, lat, lon as rows
lat_prof = G.avg_lat_gd(:)';
lon_prof = G.avg_lon_gd(:)';

%% bad data
% Spikes, missed bottom and surface bubbles are found with glider_qc and
% excluded in Echoview (Bad Data regions), then the merge is re-run, so
% no ABC is removed here. (The old deep-spike filter, ABC > 1e-7 below
% 245 m, is replaced by glider_qc.)
clean = G.ABC;

%% glider variables on the acoustic depth rows
% grid_glider_abc stores glider_<var> as glider-depth x profile; the glider
% grid may have a different number of depth bins, so match rows by depth.
temp = glider_on_acoustic_rows(G, 'glider_temperature', z_top, z_bot);
sal  = glider_on_acoustic_rows(G, 'glider_salinity', z_top, z_bot);
chl  = glider_on_acoustic_rows(G, 'glider_chlorophyll', z_top, z_bot);

%% conversion factor
S = load(cf_file);
if isfield(S, 'CFS')
    if ~isempty(S.CFS.Properties.UserData) && ~strcmpi(S.CFS.Properties.UserData, acoustic_units)
        error('The CF table is per %s but acoustic_units is %s.', S.CFS.Properties.UserData, acoustic_units);
    end
    r = abs(S.CFS.freq - freq_khz) < 0.01;
    if ~any(r), error('No CF for %g kHz in %s.', freq_khz, cf_file); end
    CF = S.CFS{r, cf_column};
elseif isfield(S, 'UFF_Copa')
    CF = S.UFF_Copa;
    if ~isscalar(CF)
        error('UFF_Copa holds %d values; make a CFS table with calculate_cf_glider and set cf_column.', numel(CF));
    end
else
    error('%s holds neither a CFS table nor UFF_Copa.', cf_file);
end
% For krill, a CF per ABC is of order 1e7 g m-2 per (m2 m-2); a CF per NASC
% is 4*pi*1852^2 (about 4.3e7) times smaller, of order 1.
switch upper(acoustic_units)
    case 'ABC'
        if CF < 1e3, error('CF looks like it is per NASC, but acoustic_units is ABC. Rebuild it with calculate_cf_glider(LF, ''ABC'').'); end
    case 'NASC'
        if CF > 1e3, error('CF looks like it is per ABC, but acoustic_units is NASC. Rebuild it with calculate_cf_glider(LF, ''NASC'').'); end
    otherwise
        error('acoustic_units must be ''ABC'' or ''NASC''.');
end
fprintf('CF = %.4g g m-2 per %s at %s (%s)\n', CF, upper(acoustic_units), flab, cf_column);

%% survey stratum and its area
if ~isempty(stratum_file)
    stratum = load(stratum_file);              % [lon lat]
    survey_area_m2 = polygon_area_m2(stratum(:, 1), stratum(:, 2));
    fprintf('Stratum %s: %.0f km2\n', stratum_file, survey_area_m2 / 1e6);
else
    stratum = [];
    warning('No stratum_file: using the fixed survey_area_m2 = %.3g m2.', survey_area_m2);
end

%% density and biomass
A = clean(int_rows, :);
abc_int = sum(A, 1, 'omitnan');            % surface to z_int_max
abc_int(~any(isfinite(A), 1)) = NaN;       % no acoustic data: NaN, not 0 g m-2
gm2 = abc_int * CF;
n_dives  = sum(isfinite(gm2));
mean_gm2 = mean(gm2, 'omitnan');
gm2_std  = std(gm2, 'omitnan');
gm2_ste  = gm2_std / sqrt(n_dives);        % dives are not independent: use the bootstrap for the CV
biomass_t = mean_gm2 * survey_area_m2 / 1e6;
fprintf(['%s, %s, 0-%g m: %d dives, mean %.2f g m-2 (SD %.2f, SE %.2f), ' ...
    'biomass %.0f t over %.2g km2\n'], deployment, flab, z_int_max, n_dives, ...
    mean_gm2, gm2_std, gm2_ste, biomass_t, survey_area_m2 / 1e6);

%% Jolly and Hampton (1990): transects as sampling units, one stratum
% The per-dive mean above weights every dive equally and its SE treats
% dives as independent. Report this and/or the gridded bootstrap below.
T  = define_transects(t_prof, lat_prof, lon_prof, tr_opts);   % map: check the lines
JH = jolly_hampton(gm2, T.id, T.length_km);
biomass_JH_t = JH.mean * survey_area_m2 / 1e6;
fprintf(['Jolly & Hampton: %d transects, mean %.2f g m-2, SE %.2f, CV %.1f%%; ' ...
    'biomass %.0f t (95%% CI +- %.0f t)\n'], JH.n_transects, JH.mean, JH.se, 100 * JH.cv, ...
    biomass_JH_t, 1.96 * JH.se * survey_area_m2 / 1e6);
disp(table((1:T.n)', T.used, T.line, cellstr(datestr(T.t_start, 'yyyy-mm-dd HH:MM')), ...
    cellstr(datestr(T.t_end, 'yyyy-mm-dd HH:MM')), T.length_km, T.track_km, T.n_dives, ...
    'VariableNames', {'transect', 'used', 'line', 'start_utc', 'end_utc', 'length_km', 'track_km', 'dives'}));

%% Gridded bootstrap (WG-ASAM-2025-15): dives averaged in 0.2 x 0.1 deg
% cells, cell means bootstrapped, so oversampled areas do not dominate
GB = gridded_bootstrap(gm2, lat_prof, lon_prof, struct('n_boot', 1000, 'seed', 1));
fprintf(['Gridded bootstrap: %d cells (%d dives), mean %.2f g m-2, 95%% CI %.2f-%.2f (%s), ' ...
    'CV %.1f%%; biomass %.0f t (CI %.0f-%.0f t)\n'], GB.n_cells, GB.n_dives, GB.mean, GB.ci, ...
    GB.ci_method, 100 * GB.cv, GB.mean * survey_area_m2 / 1e6, GB.ci * survey_area_m2 / 1e6);

%% Coverage of the stratum (a check, not used in the biomass)
% Biomass = mean density x stratum area, so it assumes the sampled water
% represents the whole stratum. These numbers show how much of it was sampled.
R = 6371007.2;
cl = GB.cells(:, 1); ct = GB.cells(:, 2);
cell_m2 = R^2 * deg2rad(GB.dlon) * abs(sind(ct + GB.dlat / 2) - sind(ct - GB.dlat / 2));
on_tr = T.id > 0 & isfinite(lat_prof(:)) & isfinite(lon_prof(:));
hull_m2 = NaN; hk = [];
if nnz(on_tr) >= 3
    hx = lon_prof(on_tr); hy = lat_prof(on_tr);
    try   % fails if all transect dives lie on one straight line
        hk = convhull(hx(:), hy(:));
        hull_m2 = polygon_area_m2(hx(hk), hy(hk));
    catch
        hk = [];
    end
end
if ~isempty(stratum)
    in_dive = inpolygon(lon_prof, lat_prof, stratum(:, 1), stratum(:, 2));
    in_cell = inpolygon(cl, ct, stratum(:, 1), stratum(:, 2));
    fprintf(['Coverage: %d of %d dives inside the stratum; %d grid cells sampled inside it ' ...
        '(%.0f km2, %.0f%% of the stratum); transect hull %.0f km2 (%.0f%%)\n'], ...
        nnz(in_dive & isfinite(gm2)), nnz(isfinite(gm2)), nnz(in_cell), sum(cell_m2(in_cell)) / 1e6, ...
        100 * sum(cell_m2(in_cell)) / survey_area_m2, hull_m2 / 1e6, 100 * hull_m2 / survey_area_m2);
else
    fprintf(['Coverage: %d grid cells sampled (%.0f km2, %.0f%% of survey_area_m2); ' ...
        'transect hull %.0f km2 (%.0f%%)\n'], numel(cl), sum(cell_m2) / 1e6, ...
        100 * sum(cell_m2) / survey_area_m2, hull_m2 / 1e6, 100 * hull_m2 / survey_area_m2);
end

%% Figure 8 - stratum, sampled cells and transect hull
figure(8); clf; hold on
for k = 1:numel(cl)
    rectangle('Position', [cl(k) - GB.dlon / 2, ct(k) - GB.dlat / 2, GB.dlon, GB.dlat], ...
        'FaceColor', [0.85 0.9 1], 'EdgeColor', [0.6 0.7 0.9]);
end
plot(lon_prof, lat_prof, 'k.', 'MarkerSize', 3);
if ~isempty(hk), plot(hx(hk), hy(hk), 'b-', 'LineWidth', 1); end
if ~isempty(stratum)
    plot(stratum([1:end 1], 1), stratum([1:end 1], 2), 'r-', 'LineWidth', 1.5);
end
set(gca, 'DataAspectRatio', [1, cosd(mean(lat_prof, 'omitnan')), 1]); grid on
xlabel('Longitude'); ylabel('Latitude');
title('Stratum (red), sampled grid cells (blue squares), transect hull (blue line)')

%% Figure 1 - log10 ABC, all profiles
figure(1); clf
imagesc(prof_x, z_mid, log10(clean));
colorcet('BWRA'); f = colorbar; f.Label.String = 'log10 ABC';
title([flab ' ABC']); xlabel('Profile number'); ylabel('Depth (m)')

%% Figure 2 - bubble plot of density
figure(2); clf
ok = isfinite(gm2) & isfinite(lat_prof) & isfinite(lon_prof);
geobubble(lat_prof(ok), lon_prof(ok), gm2(ok), 'SizeLimits', [0, 20]);
title(['Krill density (g m^{-2}), ' flab])

%% Figure 3 - map of density (m_map)
if exist('m_proj', 'file')
    figure(3); clf
    lon = lon_prof; lat = lat_prof;
    m_proj('lambert', 'longitudes', [min(lon) max(lon)] + [-0.5 0.5], ...
        'latitudes', [min(lat) max(lat)] + [-0.25 0.25]);
    m_grid('box', 'on');
    m_tbase('contour', [-500 -1000 -3000], 'edgecolor', 'k');
    m_gshhs_h('patch', [.7 .7 .7], 'edgecolor', 'k');
    hold on
    m_plot(lon, lat, 'k');
    m_scatter(lon(ok), lat(ok), 5 + 10 * sqrt(gm2(ok)), gm2(ok), 'filled');
    colorcet('BWG'); f = colorbar; f.Label.String = 'g m^{-2}';
    title(['Integrated krill density (g m^{-2}), ' flab])
end

%% Figure 4 - T-S colored by density per depth bin, and by chlorophyll
figure(4); clf
subplot(1, 2, 1)
scatter(sal(:), temp(:), 6, log10(clean(:) * CF), 'filled')
colorcet('BWG'); f = colorbar; f.Label.String = ['log10 g m^{-2} per depth bin, ' flab];
ylabel('Temperature (C)'); xlabel('Salinity')
subplot(1, 2, 2)
scatter(sal(:), temp(:), 6, log10(chl(:)), 'filled')
colorcet('BWG'); f = colorbar; f.Label.String = 'log10 chlorophyll-a';
ylabel('Temperature (C)'); xlabel('Salinity')

%% Figure 5 - density against chlorophyll, temperature and salinity (per dive)
chl_int  = sum(chl(chl_rows, :), 1, 'omitnan');
temp_avg = mean(temp(chl_rows, :), 1, 'omitnan');
chl_avg  = mean(chl(chl_rows, :), 1, 'omitnan');
sal_avg  = mean(sal(chl_rows, :), 1, 'omitnan');
lg = log10(gm2);
zl = sprintf('0-%g m', chl_z_max);
figure(5); clf
subplot(2, 2, 1); plot(chl_int, lg, '.')
ylabel(['log10 g m^{-2}, ' flab]); xlabel(['Chlorophyll-a, summed ' zl])
subplot(2, 2, 2); plot(temp_avg, chl_avg, '.')
ylabel(['Chlorophyll-a, mean ' zl]); xlabel(['Temperature (C), mean ' zl])
subplot(2, 2, 3); plot(temp_avg, lg, '.')
ylabel(['log10 g m^{-2}, ' flab]); xlabel(['Temperature (C), mean ' zl])
subplot(2, 2, 4); plot(sal_avg, lg, '.')
ylabel(['log10 g m^{-2}, ' flab]); xlabel(['Salinity, mean ' zl])

%% Figure 6 - close-up echogram
if ~isempty(zoom_profiles)
    figure(6); clf
    imagesc(zoom_profiles, z_mid, log10(clean(:, zoom_profiles)));
    colorcet('BWRA'); f = colorbar; f.Label.String = 'log10 ABC';
    title(sprintf('%s ABC, profiles %d-%d', flab, zoom_profiles(1), zoom_profiles(end)))
    xlabel('Profile number'); ylabel('Depth (m)')
end

%% Figure 7 - density and chlorophyll by local solar hour
% Local solar hour from longitude (UTC + lon/15), so the diel pattern is not
% shifted by the time zone. Means are of g m-2, not log10 (zeros would be -Inf).
hr = floor(mod(24 * mod(t_prof, 1) + lon_prof / 15, 24)) + 1;
[m_d, se_d] = hourly(hr, gm2);
[m_c, se_c] = hourly(hr, chl_avg);
figure(7); clf
subplot(2, 1, 1); errorbar(0:23, m_d, se_d, '.-')
ylabel(['g m^{-2}, ' flab]); xlim([-0.5 23.5])
subplot(2, 1, 2); errorbar(0:23, m_c, se_c, '.-')
ylabel(['Chlorophyll-a, mean ' zl]); xlabel('Local solar hour'); xlim([-0.5 23.5])

%% ---- local functions ----
function y = glider_on_acoustic_rows(G, name, z_top, z_bot)
% glider variable (glider depth x profile) on the acoustic depth rows,
% matched by bin; NaN where the glider grid has no bin or no variable.
y = nan(numel(z_top), numel(G.avg_profile_num_gd));
if ~isfield(G, name), return, end
x = G.(name);
gd = G.glider_depth(:);
dz = z_bot(1) - z_top(1);
r = floor((gd - z_top(1)) / dz) + 1;      % works for bins labeled 2.5, 7.5, ... or 0.5, 5.5, ...
if abs(median(diff(gd)) - dz) > 1e-6
    warning('Glider grid bin size (%g m) differs from the acoustic bins (%g m); %s left as NaN.', ...
        median(diff(gd)), dz, name);
    return
end
ok = r >= 1 & r <= numel(z_top);
y(r(ok), :) = x(ok, :);
end

function [m, se] = hourly(hr, v)
hr = hr(:); v = v(:);
ok = isfinite(v) & hr >= 1 & hr <= 24;
n = accumarray(hr(ok), 1, [24 1]);
s = accumarray(hr(ok), v(ok), [24 1]);
s2 = accumarray(hr(ok), v(ok).^2, [24 1]);
m = s ./ n;
sd = sqrt(max(s2 ./ n - m.^2, 0) .* n ./ max(n - 1, 1));
se = sd ./ sqrt(n);
m(n == 0) = NaN; se(n == 0) = NaN;
end
