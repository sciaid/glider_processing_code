function T = define_transects(time, lat, lon, opts)
% DEFINE_TRANSECTS  Split glider dives into transect lines for a Jolly and
% Hampton (1990) estimate: runs of dives along the main line direction
% (estimated from the track, or given) are transects; connecting legs (east-west) and
% turns are left out.
%
% T = define_transects(time, lat, lon)
% T = define_transects(time, lat, lon, opts)
%
% time, lat, lon  one value per dive (gridded_glider_abc.avg_time_gd,
%                 avg_lat_gd, avg_lon_gd)
% opts fields (defaults)
%   line_bearing  bearing of the transect lines, degrees true (0 = N-S,
%                 -45 = NW-SE). [] (default) = estimated from the track as
%                 the direction the glider covered the most distance in;
%                 the value used is printed and returned in T.line_bearing
%   tolerance     a dive's course within this many degrees of the line
%                 bearing (either way along it) counts as on a line (35)
%   smooth        course from positions this many dives either side (3),
%                 so short zig-zags from currents do not split a line
%   min_length_km runs shorter than this are dropped (10)
%   windows       n x 2 datenum [start end] per transect: use these
%                 instead of the automatic split (e.g. after checking the
%                 map, to fix a line)
%   plot          true: map of the transects, numbered
%
% T.id        transect number per dive (0 = not on a transect)
% T.n         number of transects
% T.length_km along-track length of each transect
% T.t_start, T.t_end  per transect (datenum)
% T.n_dives   dives per transect
% T.windows   [t_start t_end], to paste into opts.windows
%
% Each pass along a line is its own transect, including repeat passes of
% the same line on later days.

def = struct('line_bearing', [], 'tolerance', 35, 'smooth', 3, 'min_length_km', 10, ...
    'windows', [], 'plot', true);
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

id = zeros(n, 1);
if ~isempty(opts.windows)
    for k = 1:size(opts.windows, 1)
        id(ok & time >= opts.windows(k, 1) & time <= opts.windows(k, 2)) = k;
    end
else
    % course over ground from positions +-smooth dives apart
    s = opts.smooth;
    i1 = max((1:n)' - s, 1); i2 = min((1:n)' + s, n);
    crs = atan2d(x(i2) - x(i1), y(i2) - y(i1));          % degrees from north
    if isempty(opts.line_bearing)
        % main axis: distance-weighted mean of doubled course angles, so
        % that outbound and return legs (180 deg apart) add up
        g = isfinite(crs) & step > 0;
        a = sum(step(g) .* exp(2i * deg2rad(crs(g))));
        opts.line_bearing = rad2deg(angle(a)) / 2;       % -90..90
    end
    d = mod(crs - opts.line_bearing + 180, 360) - 180;   % -180..180 from the line
    on = ok & (abs(d) <= opts.tolerance | abs(d) >= 180 - opts.tolerance);
    dirn = sign(cosd(d));                                % +1 along the bearing, -1 back
    % runs of on-line dives going the same way
    k = 0; prev = false; pdir = 0;
    for i = 1:n
        if on(i)
            if ~prev || dirn(i) ~= pdir, k = k + 1; end
            id(i) = k; pdir = dirn(i);
        end
        prev = on(i);
    end
    % drop short runs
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

T.id = id;
T.n = numel(u);
T.line_bearing = opts.line_bearing;
T.length_km = zeros(T.n, 1); T.t_start = zeros(T.n, 1); T.t_end = zeros(T.n, 1); T.n_dives = zeros(T.n, 1);
for j = 1:T.n
    m = find(id == j);
    T.length_km(j) = dist(m(end)) - dist(m(1));
    T.t_start(j) = time(m(1)); T.t_end(j) = time(m(end)); T.n_dives(j) = numel(m);
end
T.windows = [T.t_start T.t_end];
if isempty(opts.windows)
    fprintf('[define_transects] line bearing %.0f deg (%s), tolerance +-%g deg\n', ...
        T.line_bearing, axis_name(T.line_bearing), opts.tolerance);
end
fprintf('[define_transects] %d transects, %.0f km in total; %d of %d dives on transects\n', ...
    T.n, sum(T.length_km), nnz(id), n);

if opts.plot
    figure('Color', 'w'); hold on
    plot(lon, lat, '-', 'Color', [0.75 0.75 0.75]);
    c = lines(max(T.n, 1));
    for j = 1:T.n
        m = id == j;
        plot(lon(m), lat(m), '.-', 'Color', c(mod(j - 1, size(c, 1)) + 1, :), 'MarkerSize', 8);
        im = find(m); im = im(ceil(end / 2));
        text(lon(im), lat(im), sprintf(' %d', j), 'FontWeight', 'bold');
    end
    set(gca, 'DataAspectRatio', [1, cosd(lat0), 1]); grid on
    xlabel('Longitude'); ylabel('Latitude');
    title(sprintf('%d transects (grey: connecting legs, turns and short runs, not used)', T.n));
end
end

function s = axis_name(b)
b = mod(b, 180);                       % 0..180, axis only
names = {'N-S', 'NNE-SSW', 'NE-SW', 'ENE-WSW', 'E-W', 'ESE-WNW', 'SE-NW', 'SSE-NNW', 'N-S'};
s = names{round(b / 22.5) + 1};
end
