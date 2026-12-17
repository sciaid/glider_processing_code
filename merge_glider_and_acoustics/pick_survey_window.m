function win = pick_survey_window(sci_nc, win)
% PICK_SURVEY_WINDOW  Choose the survey start and end times from the glider
% track, to drop the transits to and from the survey area.
%
% win = pick_survey_window(sci_nc)
% win = pick_survey_window(sci_nc, win)   % show (and optionally redo) a window
%
% sci_nc  esdglider <deployment>-delayed-sci.nc (glider processed-L1)
% win     [start end] datenum, for cfg.survey_window in merge_glider_acoustics
%
% The figure has three panels:
%   top     track map, points coloured by time (dark = early, light = late)
%   middle  latitude against time
%   bottom  longitude against time
% Click the survey START and then the survey END on the latitude or
% longitude panel. Those panels have time on the x-axis, so a click gives a time
% directly; clicking on the map could snap to the wrong pass where the
% survey lines and the transits cross the same ground.
%
% After the two clicks, the chosen part of the track is drawn in red and
% you are asked to accept or pick again. On accept, the function prints a
% line to paste into the deployment's run_*.m file, so the window is
% recorded with the run and only has to be picked once.

here = fileparts(mfilename('fullpath'));
addpath(fileparts(here));   % repo root (epoch2datenum)

t   = epoch2datenum(double(ncread(sci_nc, 'time')));
lat = double(ncread(sci_nc, 'latitude'));
lon = double(ncread(sci_nc, 'longitude'));
t = t(:); lat = lat(:); lon = lon(:);
ok = isfinite(t) & isfinite(lat) & isfinite(lon);
t = t(ok); lat = lat(ok); lon = lon(ok);
if isempty(t)
    error('pick_survey_window:nodata', 'No valid time/latitude/longitude in %s', sci_nc);
end
[t, k] = sort(t); lat = lat(k); lon = lon(k);

% Thin to ~20000 points: the sci file is sampled every few seconds and the
% plot only needs the shape of the track.
step = max(1, floor(numel(t) / 20000));
t = t(1:step:end); lat = lat(1:step:end); lon = lon(1:step:end);

[~, name] = fileparts(sci_nc);
fig = figure('Name', ['Survey window: ' name], 'Color', 'w');
interactive = nargin < 2 || isempty(win);

while true
    clf(fig);
    ax = draw_panels(fig, t, lat, lon, name);
    if interactive
        title(ax(1), {strrep(name, '_', '\_'), 'Click survey START, then END, on one of the two time panels'});
        [x, ~] = ginput(2);
        if numel(x) < 2
            error('pick_survey_window:cancel', 'Fewer than two clicks; nothing chosen.');
        end
        win = sort(x(:)');
        win = [max(win(1), t(1)), min(win(2), t(end))];
    end
    clf(fig);
    ax = draw_panels(fig, t, lat, lon, name);
    s = t >= win(1) & t <= win(2);
    hold(ax(1), 'on');
    plot(ax(1), lon(s), lat(s), 'r.', 'MarkerSize', 4);
    for a = [ax(2) ax(3)]
        yl = ylim(a);
        hold(a, 'on');
        plot(a, [win(1) win(1)], yl, 'r-', 'LineWidth', 1.5);
        plot(a, [win(2) win(2)], yl, 'r-', 'LineWidth', 1.5);
        ylim(a, yl);
    end
    title(ax(1), sprintf('Survey: %s to %s (%.1f days, %d%% of track points)', ...
        datestr(win(1), 'yyyy-mm-dd HH:MM'), datestr(win(2), 'yyyy-mm-dd HH:MM'), ...
        diff(win), round(100 * mean(s))));
    drawnow;

    if ~interactive
        break
    end
    a = questdlg('Use this survey window?', 'Survey window', 'Accept', 'Pick again', 'Accept');
    if ~strcmp(a, 'Pick again')
        break
    end
end

v1 = datevec(win(1)); v2 = datevec(win(2));
v1(6) = round(v1(6)); v2(6) = round(v2(6));
fprintf(['\nPaste into the deployment run file:\n' ...
    'cfg.survey_window = [datenum(%d,%d,%d,%d,%d,%d) datenum(%d,%d,%d,%d,%d,%d)];  %% %s to %s UTC\n\n'], ...
    v1, v2, datestr(win(1), 'yyyy-mm-dd HH:MM'), datestr(win(2), 'yyyy-mm-dd HH:MM'));
end

function ax = draw_panels(fig, t, lat, lon, name)
a1 = subplot(2, 1, 1, 'Parent', fig);
scatter(a1, lon, lat, 4, t, 'filled');
cb = colorbar(a1);
ylabel(cb, 'date');
ct = linspace(t(1), t(end), 4);
try   % MATLAB; Octave colorbars ignore these
    set(cb, 'Ticks', ct, 'TickLabels', cellstr(datestr(ct, 'mmm-dd')));
end
xlabel(a1, 'Longitude'); ylabel(a1, 'Latitude');
title(a1, strrep(name, '_', '\_'));
% approximate equal-distance aspect at the track's mean latitude
set(a1, 'DataAspectRatio', [1, cosd(mean(lat)), 1]);
grid(a1, 'on');

a2 = subplot(4, 1, 3, 'Parent', fig);
plot(a2, t, lat, 'k.', 'MarkerSize', 2);
ylabel(a2, 'Latitude'); grid(a2, 'on');
a3 = subplot(4, 1, 4, 'Parent', fig);
plot(a3, t, lon, 'k.', 'MarkerSize', 2);
ylabel(a3, 'Longitude'); xlabel(a3, 'Time (UTC)'); grid(a3, 'on');
ax = [a1; a2; a3];
linkaxes([a2 a3], 'x');
for a = [a2 a3]
    xlim(a, [t(1) t(end)]);
    datetick(a, 'x', 'mmm-dd', 'keeplimits');
end
end
