function gridded_glider_abc = grid_glider_abc(P, data_gridded, bottom_check_depth, bottom_log10_abc)
% GRID_GLIDER_ABC  Build the gridded_glider_abc struct used by
% Glider_paper_figures_and_maps.m, and attach the glider grid variables
% for the same profiles. Replaces scr_merge_gridded_glider_and_acoustic_data.m
% and merge_gridded_glider_and_acoustic_data.m.
%
% gridded_glider_abc = grid_glider_abc(P, data_gridded, bottom_check_depth, bottom_log10_abc)
%
%   P                  output of cells_to_profiles
%   data_gridded       struct of the pyglider grid file (read_nc_struct),
%                      arrays are profiles x depth as read by ncread
%   bottom_check_depth possible bottom integration: in any profile whose
%                      max log10(ABC) at or below this depth exceeds
%                      bottom_log10_abc, those bins are set to NaN.
%                      Default 400 m (the old code used row 400, i.e.
%                      400 m on a 1 m grid; on a 5 m grid that row did not
%                      exist, so the check was silently off).
%   bottom_log10_abc   default -5
%
% Glider profiles are matched by profile number (exact), not by nearest time.

if nargin < 3 || isempty(bottom_check_depth), bottom_check_depth = 400; end
if nargin < 4 || isempty(bottom_log10_abc), bottom_log10_abc = -5; end

whole = mod(P.avg_profile_num, 1) == 0;
g = struct();
g.gd_prfl_abc = P.prfl_abc(:, whole);
g.gd_prfl_sv = P.prfl_sv(:, whole);
g.num_pings_profil_gd = P.num_pings_profil(whole);
g.avg_profile_num_gd = P.avg_profile_num(whole);
g.avg_time_gd = P.avg_time(whole);
g.avg_lat_gd = P.avg_lat(whole);
g.avg_lon_gd = P.avg_lon(whole);
g.zbins_gd = P.zbins;

% possible bottom integration
z_top = P.zbins(1:end-1);
deep = z_top >= bottom_check_depth;
abc = g.gd_prfl_abc;
if any(deep)
    bad = max(log10(abc(deep, :)), [], 1) > bottom_log10_abc;
    abc(deep, bad) = NaN;
end
g.ABC = abc;

% glider grid variables for the same profiles
if isfield(data_gridded, 'profile')
    gprof = data_gridded.profile(:);
else
    gprof = data_gridded.profile_index(:);
end
[found, k] = ismember(g.avg_profile_num_gd(:), gprof);
nP = numel(g.avg_profile_num_gd);
np_grid = numel(gprof);
fprintf('[grid_glider_abc] %d of %d acoustic profiles found in the glider grid.\n', sum(found), nP);

g.glider_depth = data_gridded.depth;
vars = fieldnames(data_gridded);
for v = 1:numel(vars)
    x = data_gridded.(vars{v});
    if isvector(x) && numel(x) == np_grid && ~strcmp(vars{v}, 'depth')
        y = nan(1, nP);
        y(found) = x(k(found));
        g.(['glider_' vars{v}]) = y;
    elseif ismatrix(x) && size(x, 1) == np_grid && size(x, 2) == numel(data_gridded.depth)
        y = nan(size(x, 2), nP);       % depth x profile, as before
        y(:, found) = x(k(found), :)';
        g.(['glider_' vars{v}]) = y;
    end
end
% old field names
if isfield(g, 'glider_profile'), g.glider_prf_index = g.glider_profile; end
gridded_glider_abc = g;
end
