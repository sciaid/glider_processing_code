function E = gridded_bootstrap(density, lat, lon, opts)
% GRIDDED_BOOTSTRAP  Mean density and 95% CI from a fixed spatial grid, so
% areas the glider oversampled (held by currents, or revisited) do not
% dominate: dives are averaged within each grid cell, and the cell means
% are bootstrapped (WG-ASAM-2025-15; C. Reiss, A. Cossio).
%
% E = gridded_bootstrap(density, lat, lon)
% E = gridded_bootstrap(density, lat, lon, opts)
%
% density   per dive, e.g. g m-2 (NaN = no data, ignored)
% lat, lon  per dive
% opts fields (defaults)
%   llgrid, ltgrid  grid nodes (-62:0.2:-56.8, -64:0.1:-62): 0.2 x 0.1 deg,
%                   about 10 x 11 km at 63 S, near the Rossby radius
%   n_boot          bootstrap resamples (1000)
%   seed            random seed, for repeatable CIs (1)
%   plot            map of the cells (BOOSTRP_SPATIAL_GLIDER_ESTIMATES; m_map) (false)
%
% E.cells      [lon lat mean var n] per occupied cell (lon, lat = cell centre)
% E.dlon, E.dlat  cell size, degrees
% E.n_cells, E.n_dives
% E.mean       mean of the cell means (every cell weighted equally)
% E.boot_mean  mean of the bootstrap means (close to E.mean)
% E.ci         95% CI: bootci (BCa) if the Statistics Toolbox is there,
%              else the percentile interval; E.ci_method says which
% E.se, E.cv   bootstrap SE and CV
%
% The CI treats cells as independent. Neighbouring cells along the track
% can still be correlated, so it may be somewhat narrow.

def = struct('llgrid', -62:0.2:-56.8, 'ltgrid', -64:0.1:-62, 'n_boot', 1000, 'seed', 1, 'plot', false);
if nargin < 4, opts = struct(); end
fn = fieldnames(opts);
for k = 1:numel(fn), def.(fn{k}) = opts.(fn{k}); end
opts = def;

cells = BOOSTRP_SPATIAL_GLIDER_ESTIMATES(lat(:), lon(:), density(:), double(opts.plot), ...
    opts.llgrid, opts.ltgrid);
m = cells(:, 3);
nc = numel(m);
E.cells = cells;
E.dlon = opts.llgrid(2) - opts.llgrid(1);
E.dlat = opts.ltgrid(2) - opts.ltgrid(1);
E.n_cells = nc;
E.n_dives = sum(cells(:, 5));
E.mean = mean(m);

seed_rng(opts.seed);
idx = randi(nc, nc, opts.n_boot);                 % nc x n_boot resamples
bm = mean(m(idx), 1);
E.boot_mean = mean(bm);
E.se = std(bm);
E.cv = E.se / E.mean;
if exist('bootci', 'file')
    seed_rng(opts.seed);
    E.ci = bootci(opts.n_boot, @mean, m)';
    E.ci_method = 'BCa (bootci)';
else
    b = sort(bm);
    E.ci = [b(max(1, round(0.025 * opts.n_boot))) b(round(0.975 * opts.n_boot))];
    E.ci_method = 'percentile';
end
end

function seed_rng(seed)
if exist('rng', 'file') || exist('rng', 'builtin'), rng(seed, 'twister');
else, rand('twister', seed); end %#ok<RAND>
end
