function T = define_transects(time, lat, lon, opts)
% DEFINE_TRANSECTS  Split glider dives into transect lines for a Jolly and
% Hampton (1990) estimate. Transects are the legs that cross the strait;
% connecting legs along the strait, turns and transits are left out.
%
% T = define_transects(time, lat, lon)
% T = define_transects(time, lat, lon, opts)
%
% time, lat, lon  one value per dive (gridded_glider_abc.avg_time_gd,
%                 avg_lat_gd, avg_lon_gd), in time order
%
% How it works (method 'turns', the default)
%   A glider line is rarely straight: currents push it sideways and its
%   heading wanders, so its course from one dive to the next is a poor
%   guide. What does not wander is its progress ACROSS the strait.
%   1. Each dive's position is projected onto the line direction: s (km)
%      is its distance across the strait. The line direction is the
%      perpendicular to the long axis of the dive positions (principal
%      axis), unless opts.line_bearing is given.
%   2. s is smoothed (running median) and its turning points are found:
%      a turn is where s has reversed by more than turn_km from its last
%      maximum or minimum (a zig-zag filter), so wiggles smaller than
%      turn_km do not split a line.
%   3. Each leg between two turns is a candidate transect. The ends of the
%      leg are trimmed until the local course stays within tolerance of
%      the line direction for smooth+1 dives in a row, which removes the
%      connecting leg and the turn.
%   4. A leg is kept if it crosses at least min_span_km of the strait and
%      its net direction is within tolerance of the line direction (so
%      along-strait transits are rejected).
%   Method 'course' is the earlier rule (each dive classified by its own
%   course); it splits lines wherever the course wanders, so it is kept
%   only for comparison.
%
% opts fields (defaults)
%   method        'turns' or 'course' ('turns')
%   line_bearing  bearing of the transect lines, degrees true (0 = N-S,
%                 -45 = NW-SE). [] = estimated (see above); the value used
%                 is printed and returned in T.line_bearing
%   tolerance     degrees off the line direction still counted as on a
%                 line (35)
%   smooth        dives either side for the running median of s and the
%                 local course (3)
%   turn_km       reversal in s that marks a turn (5)
%   min_span_km   shortest distance across the strait for a transect (20)
%   line_gap_km   transects whose mid-points are closer than this along
%                 the strait are counted as passes of the same line (8)
%   windows       n x 2 datenum [start end] per transect: use these
%                 instead of the automatic split (e.g. after checking the
%                 map, to fix a line)
%   exclude       transect numbers (as on the map) to leave out of the
%                 analysis, e.g. [3 7]. They keep their numbers and are
%                 drawn as black dashed lines marked x. The numbers belong
%                 to one set of settings: if you change any other option,
%                 check the map again before reusing them
%   plot          true: map of the transects, numbered
%
% T.id         transect number per dive (0 = not on a transect, or
%              excluded); pass to jolly_hampton
% T.id_all     the same before opts.exclude
% T.used       true for each transect used (false = excluded)
% T.n          number of transects
% T.length_km  length of each transect along the line direction (its span
%              across the strait); use as the Jolly-Hampton weight, so a
%              line that wanders is not given extra weight
% T.track_km   along-track distance of each transect (for reference)
% T.t_start, T.t_end  per transect (datenum)
% T.n_dives    dives per transect
% T.windows    [t_start t_end], to paste into opts.windows
% T.s          across-strait position of every dive (km)
% T.u_mid      along-strait position of each transect's mid-point (km)
% T.line       line number of each transect (west to east); repeat passes
%              of the same line share a number
%
% Each pass along a line is its own transect, including repeat passes of
% the same line on later days.

def = struct('method', 'turns', 'line_bearing', [], 'tolerance', 35, 'smooth', 3, ...
    'turn_km', 5, 'min_span_km', 20, 'line_gap_km', 8, 'exclude', [], 'min_length_km', 10, 'windows', [], 'plot', true);
if nargin < 4, opts = struct(); end
fn = fieldnames(opts);
for k = 1:numel(fn), def.(fn{k}) = opts.(fn{k}); end
opts = def;

time = time(:); lat = lat(:); lon = lon(:);
n = numel(time);
ok = isfinite(time) & isfinite(lat) & isfinite(lon);

% local x/y (km) and along-track distance
lat0 = mean(lat(ok));
x = (lon - mean(lon(ok))) * 111.32 * cosd(lat0);
y = (lat - lat0) * 110.57;
step = [0; hypot(diff(x), diff(y))];
step(~isfinite(step)) = 0;
dist = cumsum(step);

% local course over ground from positions +-smooth dives apart
sm = opts.smooth;
i1 = max((1:n)' - sm, 1); i2 = min((1:n)' + sm, n);
crs = atan2d(x(i2) - x(i1), y(i2) - y(i1));              % degrees from north

if isempty(opts.line_bearing) && isempty(opts.windows)
    if strcmp(opts.method, 'turns')
        % lines are perpendicular to the long axis of the surveyed area
        C = cov([x(ok) y(ok)]);
        [V, L] = eig(C);
        [~, imax] = max(diag(L));
        long_axis = atan2d(V(1, imax), V(2, imax));
        opts.line_bearing = wrap90(long_axis + 90);
    else
        % main direction travelled: distance-weighted mean of doubled
        % course angles, so outbound and return legs add up
        g = isfinite(crs) & step > 0;
        a = sum(step(g) .* exp(2i * deg2rad(crs(g))));
        opts.line_bearing = rad2deg(angle(a)) / 2;
    end
end
b = opts.line_bearing;
if isempty(b), b = 0; end
s = x * sind(b) + y * cosd(b);                           % across-strait position, km
d = mod(crs - b + 180, 360) - 180;                       % course relative to the line
online = ok & (abs(d) <= opts.tolerance | abs(d) >= 180 - opts.tolerance);

id = zeros(n, 1);
if ~isempty(opts.windows)
    for k = 1:size(opts.windows, 1)
        id(ok & time >= opts.windows(k, 1) & time <= opts.windows(k, 2)) = k;
    end
elseif strcmp(opts.method, 'turns')
    iv = find(ok);
    ss = running_median(s(iv), sm);
    piv = turning_points(ss, opts.turn_km);              % indices into iv
    u = x * cosd(b) - y * sind(b);                       % along-strait position
    k = 0;
    for j = 1:numel(piv) - 1
        a1 = iv(piv(j)); a2 = iv(piv(j + 1));
        % trim the connecting leg / turn off both ends
        % (stop only at smooth+1 on-line dives in a row, so one stray
        % dive on the connecting leg does not end the trim)
        nr = sm + 1;
        while a1 + nr - 1 <= a2 && ~all(online(a1:a1 + nr - 1)), a1 = a1 + 1; end
        while a2 - nr + 1 >= a1 && ~all(online(a2 - nr + 1:a2)), a2 = a2 - 1; end
        if a2 - a1 + 1 < nr, continue; end
        span = abs(s(a2) - s(a1));
        drift = abs(u(a2) - u(a1));
        if span >= opts.min_span_km && atan2d(drift, span) <= opts.tolerance
            k = k + 1;
            m = (1:n)' >= a1 & (1:n)' <= a2 & ok & id == 0;
            id(m) = k;
        end
    end
else
    % 'course': runs of on-line dives going the same way
    dirn = sign(cosd(d));
    k = 0; prev = false; pdir = 0;
    for i = 1:n
        if online(i)
            if ~prev || dirn(i) ~= pdir, k = k + 1; end
            id(i) = k; pdir = dirn(i);
        end
        prev = online(i);
    end
    for j = 1:k
        m = id == j;
        if ~any(m) || dist(find(m, 1, 'last')) - dist(find(m, 1)) < opts.min_length_km
            id(m) = 0;
        end
    end
end
% renumber 1..n in time order
u = unique(id(id > 0));
[~, id(id > 0)] = ismember(id(id > 0), u);

T.id_all = id;
T.n = numel(u);
T.used = true(T.n, 1);
bad = opts.exclude(:);
if any(bad < 1 | bad > T.n | bad ~= round(bad))
    error('define_transects: exclude must be transect numbers 1..%d', T.n);
end
T.used(bad) = false;
id(ismember(id, bad)) = 0;
T.id = id;
T.line_bearing = b;
T.s = s;
T.length_km = zeros(T.n, 1); T.track_km = zeros(T.n, 1);
T.t_start = zeros(T.n, 1); T.t_end = zeros(T.n, 1); T.n_dives = zeros(T.n, 1);
for j = 1:T.n
    m = find(T.id_all == j);
    T.length_km(j) = abs(s(m(end)) - s(m(1)));
    T.track_km(j) = dist(m(end)) - dist(m(1));
    T.t_start(j) = time(m(1)); T.t_end(j) = time(m(end)); T.n_dives(j) = numel(m);
end
T.windows = [T.t_start T.t_end];
% group repeat passes into lines by their along-strait position
u = x * cosd(b) - y * sind(b);
T.u_mid = zeros(T.n, 1);
for j = 1:T.n, T.u_mid(j) = median(u(T.id_all == j)); end
T.line = zeros(T.n, 1);
if T.n > 0
    [us, o] = sort(T.u_mid);
    T.line(o) = cumsum([1; diff(us) > opts.line_gap_km]);
end
if isempty(opts.windows)
    fprintf('[define_transects] method %s, line bearing %.0f deg (%s), tolerance +-%g deg\n', ...
        opts.method, b, axis_name(b), opts.tolerance);
end
fprintf(['[define_transects] %d transects, %.0f km across the strait in total ' ...
    '(%.0f km along track); %d of %d dives on transects\n'], ...
    T.n, sum(T.length_km), sum(T.track_km), nnz(id), n);
if any(~T.used)
    fprintf('[define_transects] excluded: %s; %d transects used, %.0f km\n', ...
        mat2str(find(~T.used)'), nnz(T.used), sum(T.length_km(T.used)));
end
if T.n > 0 && max(T.line) < T.n
    fprintf('[define_transects] %d distinct lines; repeat passes: T.line\n', max(T.line));
end

if opts.plot
    figure('Color', 'w'); hold on
    plot(lon, lat, '.-', 'Color', [0.7 0.7 0.7], 'MarkerSize', 4);
    c = lines(max(T.n, 1));
    for j = 1:T.n
        m = T.id_all == j;
        im = find(m); im = im(ceil(end / 2));
        if T.used(j)
            plot(lon(m), lat(m), '.-', 'Color', c(mod(j - 1, size(c, 1)) + 1, :), 'MarkerSize', 8);
            text(lon(im), lat(im), sprintf(' %d', j), 'FontWeight', 'bold');
        else
            plot(lon(m), lat(m), 'k--', 'LineWidth', 1);
            text(lon(im), lat(im), sprintf(' x%d', j), 'Color', 'k');
        end
    end
    set(gca, 'DataAspectRatio', [1, cosd(lat0), 1]); grid on
    xlabel('Longitude'); ylabel('Latitude');
    title(sprintf('%d transects, %d used (gray: connecting legs, turns, transits; x: excluded)', ...
        T.n, nnz(T.used)));
end
end

function piv = turning_points(s, turn)
% zig-zag filter: indices of the start, each confirmed max/min, and the end
n = numel(s); piv = 1;
if n < 2, piv = [1; n]; return; end
hi = 1; lo = 1; dirn = 0; ext = 1;
for i = 2:n
    if dirn == 0
        if s(i) > s(hi), hi = i; end
        if s(i) < s(lo), lo = i; end
        if s(hi) - s(lo) >= turn
            if hi > lo, dirn = 1; ext = hi; if lo > 1, piv(end + 1) = lo; end
            else, dirn = -1; ext = lo; if hi > 1, piv(end + 1) = hi; end
            end
        end
    elseif dirn == 1
        if s(i) >= s(ext), ext = i;
        elseif s(ext) - s(i) >= turn, piv(end + 1) = ext; dirn = -1; ext = i;
        end
    else
        if s(i) <= s(ext), ext = i;
        elseif s(i) - s(ext) >= turn, piv(end + 1) = ext; dirn = 1; ext = i;
        end
    end
end
if ext ~= piv(end), piv(end + 1) = ext; end
if piv(end) ~= n, piv(end + 1) = n; end
piv = piv(:);
end

function y = running_median(x, h)
n = numel(x); y = x;
for i = 1:n
    y(i) = median(x(max(i - h, 1):min(i + h, n)));
end
end

function b = wrap90(b)
b = mod(b + 90, 180) - 90;              % -90..90 (an axis, not a direction)
end

function s = axis_name(b)
b = mod(b, 180);                       % 0..180, axis only
names = {'N-S', 'NNE-SSW', 'NE-SW', 'ENE-WSW', 'E-W', 'ESE-WNW', 'SE-NW', 'SSE-NNW', 'N-S'};
s = names{round(b / 22.5) + 1};
end
