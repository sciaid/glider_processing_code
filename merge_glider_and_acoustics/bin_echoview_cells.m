function out = bin_echoview_cells(t_cell, depth, abc_cell, sv_cell, lat, lon, edges, min_cells, sv_floor)
% BIN_ECHOVIEW_CELLS  Put Echoview cell exports onto a fixed depth grid,
% one column per Echoview interval (unique cell time). Replaces
% eview_2_matlab.m + binit.m with a single accumarray pass.
%
% out = bin_echoview_cells(t_cell, depth, abc_cell, sv_cell, lat, lon, edges, min_cells, sv_floor)
%
%   t_cell    cell start time (datenum), one per exported cell
%   depth     cell mean depth (m)
%   abc_cell  ABC (m2 m-2)
%   sv_cell   Sv_mean (dB re 1 m-1); -999 = no backscatter in the cell
%   lat, lon  cell start position
%   edges     depth bin edges (m), e.g. 0:5:1100
%   min_cells intervals with fewer cells than this are left NaN (default 2,
%             as in eview_2_matlab.m)
%   sv_floor  cells whose Sv_mean is below this (dB) are set to zero
%             backscatter (ABC = 0, sv = 0), as Reiss et al. (2021) set MVBS
%             < -80 dB to zero. Default -80; [] or -Inf turns it off. If the
%             same threshold is already applied in Echoview this changes
%             nothing.
%
%   out.t       1 x nT  interval times, sorted
%   out.abc     nZ x nT mean ABC per depth bin (NaN where no cells)
%   out.sv_lin  nZ x nT mean linear sv per depth bin (0 where cells had -999)
%   out.n       nZ x nT number of cells averaged
%   out.lat, out.lon  1 x nT mean position per interval
%   out.edges   the bin edges
%
% Sv is averaged in the linear domain (sv = 10^(Sv/10), -999 -> 0), so it
% stays consistent with ABC. The old code averaged dB values and mixed
% -999 with real Sv inside a bin.

if nargin < 8 || isempty(min_cells), min_cells = 2; end
if nargin < 9, sv_floor = -80; end
if isempty(sv_floor), sv_floor = -Inf; end

t_cell = t_cell(:); depth = depth(:); abc_cell = abc_cell(:);
sv_cell = sv_cell(:); lat = lat(:); lon = lon(:); edges = edges(:)';

[t, ~, it] = unique(t_cell);            % sorted interval times
nT = numel(t);
nZ = numel(edges) - 1;

% depth bin: edges(k) <= depth < edges(k+1), as histc in binit.m
iz = discretize_left(depth, edges);
ok = ~isnan(iz) & ~isnan(abc_cell);

% MVBS floor: cells below sv_floor count as no backscatter
low = sv_cell > -999 & sv_cell < sv_floor;
abc_cell(low & ~isnan(abc_cell)) = 0;

sv_lin = 10.^(sv_cell/10);
sv_lin(sv_cell <= -999 | low) = 0;      % empty or below floor: no backscatter
sv_ok = ok & ~isnan(sv_lin);

sz = [nZ nT];
n     = accumarray([iz(ok) it(ok)], 1, sz);
s_abc = accumarray([iz(ok) it(ok)], abc_cell(ok), sz);
n_sv  = accumarray([iz(sv_ok) it(sv_ok)], 1, sz);
s_sv  = accumarray([iz(sv_ok) it(sv_ok)], sv_lin(sv_ok), sz);

abc = s_abc ./ n;  abc(n == 0) = NaN;
svm = s_sv ./ n_sv; svm(n_sv == 0) = NaN;

% intervals with too few cells (old behaviour: < 2 cells -> NaN column)
n_int = accumarray(it, 1, [nT 1]);
few = n_int' < min_cells;
abc(:, few) = NaN;
svm(:, few) = NaN;

out.t = t(:)';
out.abc = abc;
out.sv_lin = svm;
out.n = n;
out.lat = (accumarray(it, lat, [nT 1]) ./ n_int)';
out.lon = (accumarray(it, lon, [nT 1]) ./ n_int)';
out.edges = edges;
out.sv_floor = sv_floor;
out.n_below_floor = nnz(low & ok);
end

function iz = discretize_left(x, edges)
% bin index with left-closed bins; values at the last edge go in the last
% bin (as histc puts them in their own bin, which binit ignored).
iz = nan(size(x));
k = x >= edges(1) & x < edges(end);
% edges are increasing; interp1 with 'previous' gives the left edge index
iz(k) = interp1(edges, 1:numel(edges), x(k), 'previous');
end
