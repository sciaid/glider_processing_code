function flags = glider_qc(acoustics_nc, opts)
% GLIDER_QC  Find suspect Sv cells in the merged glider acoustics grid, for
% checking in Echoview. Replaces Glider_QC.m (now in archive/).
%
% flags = glider_qc(acoustics_nc)
% flags = glider_qc(acoustics_nc, opts)
%
% acoustics_nc  <deployment>_grid-delayed-5m-acoustics.nc written by
%               merge_glider_acoustics (profile x 5 m grid with sv_<f>)
%
% Nothing is removed. The output lists cells to look at in the EV file;
% anything that is bad is excluded there with a Bad Data region and the
% merge is re-run, so the EV file stays the record of what was excluded.
%
% Three checks, per frequency:
%   bottom   The deepest valid bins of each dive (opts.bottom_bins) are
%            flagged if their Sv is more than opts.bottom_jump_db above the
%            median of the opts.ref_bins bins just above them. esdglider
%            has no seabed depth, and the seabed, when it is in range, is
%            in the last bins of the dive.
%   surface  In the top opts.surface_depth m, cells more than
%            opts.surface_jump_db above the deployment median of their
%            depth bin that form an unbroken run from the shallowest
%            valid bin downward, i.e. joined to the surface like bubble
%            plumes. Krill patches usually have water between them and the
%            surface. If two frequencies are present and opts.db_window is
%            set, each flagged cell is also labelled 'krill?' (dB
%            difference inside the window) or 'bubbles?' (outside).
%   high     Any other cell whose Sv is above the opts.high_pct percentile
%            of all cells in the same depth bin (deployment-wide). Most
%            will be krill; the list is for eyeballing.
%
% opts fields (defaults)
%   bottom_bins     2       deepest valid bins checked per dive
%   ref_bins        4       bins above those used as the reference
%   bottom_jump_db  10      dB above the reference median to flag
%   surface_depth   50      m
%   surface_jump_db 10      dB above the depth-bin median to count as high
%   high_pct        99      percentile per depth bin defining "high"
%   db_window       []      [min max] dB, Sv(high f) - Sv(low f) for krill;
%                           [] = krill_db_window of the two frequencies
%                           (-3.4 to 8.98 dB for 125-67.5 kHz, Reiss et
%                           al. 2021; 120-70 kHz is a placeholder, so no
%                           krill/bubble label until it is set)
%   survey_window   []      [start end] datenum; [] = all profiles
%   out_csv         ''      write the flags to this .csv
%   plot            true    echogram of each frequency with the flags
%
% flags  struct array, one element per flagged cell and frequency, with
%        fields check, freq_khz, profile, time (datenum), lat, lon,
%        depth_m, sv_db, dsv_db, label. In MATLAB, struct2table(flags)
%        gives a sortable table.

if nargin < 2, opts = struct(); end
def = struct('bottom_bins', 2, 'ref_bins', 4, 'bottom_jump_db', 10, ...
    'surface_depth', 50, 'surface_jump_db', 10, 'high_pct', 99, 'db_window', [], ...
    'survey_window', [], 'out_csv', '', 'plot', true);
fn = fieldnames(opts);
bad = setdiff(fn, fieldnames(def));
if ~isempty(bad)
    error('glider_qc:opts', 'Unknown option(s): %s', strjoin(bad', ', '));
end
for k = 1:numel(fn), def.(fn{k}) = opts.(fn{k}); end
opts = def;

here = fileparts(mfilename('fullpath'));
addpath(fileparts(here));   % repo root (epoch2datenum)

% ---- read ---------------------------------------------------------------
info = ncinfo(acoustics_nc);
vn = {info.Variables.Name};
depth = double(ncread(acoustics_nc, 'depth')); depth = depth(:);
if any(strcmp(vn, 'profile')), prof = double(ncread(acoustics_nc, 'profile'));
else, prof = double(ncread(acoustics_nc, 'profile_index')); end
prof = prof(:);
np = numel(prof);
t = nan(np, 1);
if any(strcmp(vn, 'time'))
    t = epoch2datenum(double(ncread(acoustics_nc, 'time'))); t = t(:);
end
lat = double(ncread(acoustics_nc, 'latitude')); lat = lat(:);
lon = double(ncread(acoustics_nc, 'longitude')); lon = lon(:);

svv = vn(~cellfun(@isempty, regexp(vn, '^sv_\d+$', 'once')));
if isempty(svv)
    error('glider_qc:nosv', 'No sv_<f> variables in %s (run the merge with write_sv = true).', acoustics_nc);
end
nf = numel(svv);
khz = zeros(1, nf);
SV = cell(1, nf);
for f = 1:nf
    a = info.Variables(strcmp(vn, svv{f})).Attributes;
    i = strcmp({a.Name}, 'frequency');
    if any(i), khz(f) = double(a(i).Value);
    else, khz(f) = str2double(svv{f}(4:end)); end
    x = double(ncread(acoustics_nc, svv{f}));
    if size(x, 1) ~= np, x = x.'; end            % -> profiles x depth
    x(x <= -900) = NaN;                           % -999 = no data
    SV{f} = x;
end
[khz, o] = sort(khz); SV = SV(o);

keep = true(np, 1);
if ~isempty(opts.survey_window)
    keep = t >= opts.survey_window(1) & t <= opts.survey_window(2);
end

% dB difference, high minus low frequency
dSV = [];
if nf >= 2
    dSV = SV{end} - SV{1};
    if isempty(opts.db_window), opts.db_window = krill_db_window([khz(end) khz(1)]); end
end

% ---- checks -------------------------------------------------------------
flags = struct('check', {}, 'freq_khz', {}, 'profile', {}, 'time', {}, ...
    'lat', {}, 'lon', {}, 'depth_m', {}, 'sv_db', {}, 'dsv_db', {}, 'label', {});
surf = depth <= opts.surface_depth;
masks = cell(1, nf);

for f = 1:nf
    S = SV{f};
    S(~keep, :) = NaN;
    m = zeros(size(S));            % 1 bottom, 2 surface, 3 high

    % percentile threshold per depth bin
    % per-depth-bin percentile and median (deployment-wide)
    thr = nan(1, numel(depth)); med = thr;
    for j = 1:numel(depth)
        v = S(:, j); v = v(isfinite(v));
        if numel(v) >= 20
            thr(j) = prctile_(v, opts.high_pct);
            med(j) = prctile_(v, 50);
        end
    end
    high = S > thr;                              % NaN thr -> false
    surfhigh = S > med + opts.surface_jump_db;

    for p = find(keep)'
        ok = find(isfinite(S(p, :)));
        if isempty(ok), continue, end

        % bottom: deepest bins against the bins above them
        nb = min(opts.bottom_bins, numel(ok));
        last = ok(end-nb+1:end);
        ref = ok(max(1, end-nb-opts.ref_bins+1):end-nb);
        if ~isempty(ref)
            refmed = median(S(p, ref));
            hit = last(S(p, last) - refmed > opts.bottom_jump_db);
            m(p, hit) = 1;
        end

        % surface: unbroken run of high cells from the shallowest valid bin
        j = ok(1);
        while j <= numel(depth) && surf(j) && surfhigh(p, j)
            if m(p, j) == 0, m(p, j) = 2; end
            j = j + 1;
        end
    end
    m(m == 0 & high) = 3;
    masks{f} = m;

    [pp, jj] = find(m > 0);
    names = {'bottom', 'surface', 'high'};
    for k = 1:numel(pp)
        p = pp(k); j = jj(k);
        d = NaN; if ~isempty(dSV), d = dSV(p, j); end
        lab = '';
        if m(p, j) == 2 && ~isempty(opts.db_window) && isfinite(d)
            if d >= opts.db_window(1) && d <= opts.db_window(2), lab = 'krill?';
            else, lab = 'bubbles?'; end
        end
        flags(end+1) = struct('check', names{m(p, j)}, 'freq_khz', khz(f), ...
            'profile', prof(p), 'time', t(p), 'lat', lat(p), 'lon', lon(p), ...
            'depth_m', depth(j), 'sv_db', S(p, j), 'dsv_db', d, 'label', lab); %#ok<AGROW>
    end
end

if ~isempty(flags)
    [~, o] = sortrows([[flags.profile]', [flags.depth_m]', [flags.freq_khz]']);
    flags = flags(o);
end

% ---- report -------------------------------------------------------------
c = {flags.check};
fprintf('\nglider_qc: %d profiles checked, %s kHz\n', nnz(keep), mat2str(khz));
fprintf('  bottom  %5d cells in %d profiles\n', nnz(strcmp(c, 'bottom')), ...
    numel(unique([flags(strcmp(c, 'bottom')).profile])));
fprintf('  surface %5d cells in %d profiles', nnz(strcmp(c, 'surface')), ...
    numel(unique([flags(strcmp(c, 'surface')).profile])));
if ~isempty(opts.db_window)
    l = {flags(strcmp(c, 'surface')).label};
    fprintf(' (%d krill?, %d bubbles?)', nnz(strcmp(l, 'krill?')), nnz(strcmp(l, 'bubbles?')));
end
fprintf('\n  high    %5d cells (above the %g percentile of their depth bin)\n\n', ...
    nnz(strcmp(c, 'high')), opts.high_pct);

if ~isempty(opts.out_csv)
    fid = fopen(opts.out_csv, 'w');
    fprintf(fid, 'check,freq_khz,profile,datetime_utc,lat,lon,depth_m,sv_db,dsv_db,label\n');
    for k = 1:numel(flags)
        s = flags(k);
        ts = ''; if isfinite(s.time), ts = datestr(s.time, 'yyyy-mm-dd HH:MM:SS'); end
        fprintf(fid, '%s,%g,%d,%s,%.5f,%.5f,%g,%.2f,%.2f,%s\n', s.check, s.freq_khz, ...
            s.profile, ts, s.lat, s.lon, s.depth_m, s.sv_db, s.dsv_db, s.label);
    end
    fclose(fid);
    fprintf('Flags written to %s\n', opts.out_csv);
end

if opts.plot
    figure('Name', 'glider_qc', 'Color', 'w');
    mk = {'kv', 'r^', 'mo'};
    for f = 1:nf
        ax = subplot(nf, 1, f);
        A = SV{f}(keep, :).';
        imagesc(ax, prof(keep), depth, A, 'AlphaData', double(isfinite(A)));
        v = sort(A(isfinite(A)));
        if numel(v) > 10, caxis(ax, v(round([0.01 0.999] * numel(v)))'); end
        set(ax, 'YDir', 'reverse'); hold(ax, 'on');
        cb = colorbar(ax); ylabel(cb, 'Sv (dB re 1 m^{-1})');
        for k = 1:3
            [pp, jj] = find(masks{f} == k);
            % NaN point keeps a legend entry when a check found nothing
            plot(ax, [prof(pp); NaN], [depth(jj); NaN], mk{k}, 'MarkerSize', 4);
        end
        legend(ax, {'bottom', 'surface', 'high'}, 'Location', 'southeast');
        ylabel(ax, 'Depth (m)'); title(ax, sprintf('%g kHz', khz(f)));
    end
    xlabel(ax, 'Profile');
end
end

function q = prctile_(v, p)
% percentile without the Statistics Toolbox (linear interpolation)
v = sort(v(:));
n = numel(v);
r = 1 + (n - 1) * p / 100;
lo = floor(r); hi = min(lo + 1, n);
q = v(lo) + (r - lo) * (v(hi) - v(lo));
end
