function H = dsv_histogram(B_hi, B_lo, khz, opts)
% DSV_HISTOGRAM  Distribution of the dB difference Sv(high f) - Sv(low f)
% for matched Echoview cells, to see what a krill dB-difference window
% would keep before one is applied in Echoview.
%
% H = dsv_histogram(B_hi, B_lo, khz, opts)
%
%   B_hi, B_lo  bin_echoview_cells output for the higher and lower
%               frequency (one column per Echoview interval, 5 m rows)
%   khz         [high low], e.g. [125 67.5]
%   opts fields (defaults)
%     max_dt_s   intervals of the two frequencies are paired when their
%                start times are within this many seconds (10)
%     min_sv     both Sv must be above this, dB (-80; Reiss et al. 2021
%                set MVBS below -80 dB to zero), so empty water and noise
%                do not swamp the histogram
%     zmax       only bins shallower than this, m (250, the integration depth)
%     window     [] or [min max] dB, drawn on the plot with the share inside
%     t_window   [] or [start end] datenum (survey window)
%     plot       true
%     title      plot title prefix ('')
%
%   H.dsv     dB difference per matched 5 m bin
%   H.depth   bin mid depth (m)
%   H.edges, H.counts  histogram (0.5 dB bins)
%   H.n_pairs  matched intervals; H.frac_in_window (NaN without a window)
%
% Each value is from linear-mean Sv in one 5 m bin of one Echoview interval
% (the cell grid exported from Echoview), not from profile averages, so a
% krill bin is not diluted by the water around it.

def = struct('max_dt_s', 10, 'min_sv', -80, 'zmax', 250, 'window', [], ...
    't_window', [], 'plot', true, 'title', '');
if nargin < 4, opts = struct(); end
fn = fieldnames(opts);
for k = 1:numel(fn), def.(fn{k}) = opts.(fn{k}); end
opts = def;

% pair intervals by nearest start time
th = B_hi.t(:); tl = B_lo.t(:);
if isempty(th) || isempty(tl), error('dsv_histogram:empty', 'No intervals.'); end
il = round(interp1(tl, 1:numel(tl), th, 'nearest', 'extrap'));
il = min(max(il, 1), numel(tl));
ok = abs(tl(il) - th) * 86400 <= opts.max_dt_s;
if ~isempty(opts.t_window)
    ok = ok & th >= opts.t_window(1) & th <= opts.t_window(2);
end
ih = find(ok); il = il(ok);

edges_z = B_hi.edges(:);
zmid = (edges_z(1:end-1) + edges_z(2:end)) / 2;
rows = find(edges_z(2:end) <= opts.zmax);

sh = B_hi.sv_lin(rows, ih);
sl = B_lo.sv_lin(rows, il);
thr = 10^(opts.min_sv / 10);
use = isfinite(sh) & isfinite(sl) & sh > thr & sl > thr;
d = 10 * log10(sh(use) ./ sl(use));
Z = repmat(zmid(rows), 1, numel(ih));

H.dsv = d(:);
H.depth = Z(use);
H.edges = -20:0.5:30;
H.counts = histc_(H.dsv, H.edges);
H.n_pairs = numel(ih);
H.khz = khz;
H.frac_in_window = NaN;
if ~isempty(opts.window)
    H.frac_in_window = mean(H.dsv >= opts.window(1) & H.dsv <= opts.window(2));
end
fprintf(['[dSv %g-%g kHz] %d paired intervals, %d bins with Sv > %g dB at both, 0-%g m; ' ...
    'median %.1f dB, 5-95%% %.1f to %.1f dB\n'], khz(1), khz(2), H.n_pairs, numel(H.dsv), ...
    opts.min_sv, opts.zmax, median_(H.dsv), pct_(H.dsv, 5), pct_(H.dsv, 95));
if numel(B_hi.t) > 0 && H.n_pairs < 0.5 * numel(B_hi.t)
    warning('dsv_histogram:pairing', ['Only %d of %d %g kHz intervals were paired with a %g kHz interval ' ...
        'within %g s; check that both frequencies were exported on the same cell grid.'], ...
        H.n_pairs, numel(B_hi.t), khz(1), khz(2), opts.max_dt_s);
end

if opts.plot && ~isempty(H.dsv)
    figure('Color', 'w');
    subplot(1, 2, 1)
    bar(H.edges(1:end-1) + 0.25, H.counts(1:end-1), 1, 'FaceColor', [0.5 0.5 0.5], 'EdgeColor', 'none');
    hold on
    xlabel(sprintf('Sv(%g) - Sv(%g) (dB)', khz(1), khz(2))); ylabel('Number of 5 m bins');
    t = sprintf('0-%g m, Sv > %g dB', opts.zmax, opts.min_sv);
    if ~isempty(opts.window)
        yl = ylim;
        plot(opts.window([1 1]), yl, 'r-', opts.window([2 2]), yl, 'r-');
        t = sprintf('%s; %.0f%% in [%g %g] dB', t, 100 * H.frac_in_window, opts.window);
    end
    title({opts.title, t}, 'Interpreter', 'none'); xlim(H.edges([1 end]));
    subplot(1, 2, 2)   % depth structure of the difference
    plot(H.dsv, H.depth, 'k.', 'MarkerSize', 3);
    set(gca, 'YDir', 'reverse'); hold on
    if ~isempty(opts.window)
        plot(opts.window([1 1]), [0 opts.zmax], 'r-', opts.window([2 2]), [0 opts.zmax], 'r-');
    end
    xlabel(sprintf('Sv(%g) - Sv(%g) (dB)', khz(1), khz(2))); ylabel('Depth (m)');
    xlim(H.edges([1 end])); ylim([0 opts.zmax]);
end
end

function c = histc_(x, e)
c = zeros(1, numel(e));
k = x >= e(1) & x < e(end);
i = floor((x(k) - e(1)) / (e(2) - e(1))) + 1;
c(1:numel(e)) = accumarray(i(:), 1, [numel(e) 1])';
end

function m = median_(x)
if isempty(x), m = NaN; else, m = pct_(x, 50); end
end

function q = pct_(x, p)
x = sort(x(:)); n = numel(x);
if n == 0, q = NaN; return, end
r = 1 + (n - 1) * p / 100; lo = floor(r); hi = min(lo + 1, n);
q = x(lo) + (r - lo) * (x(hi) - x(lo));
end
