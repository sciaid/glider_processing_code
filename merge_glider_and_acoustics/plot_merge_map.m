function plot_merge_map(G, track_lat, track_lon, ttl)
% PLOT_MERGE_MAP  Map to check positions after merge_glider_acoustics.
%
% plot_merge_map(G, track_lat, track_lon, ttl)
%   G          one gridded_glider_abc struct
%   track_lat, track_lon  glider science time series positions (full track)
%   ttl        title
%
% Shows the glider track (grey), each acoustic profile's mean Echoview
% position (circles, coloured by log10 ABC integrated 0-250 m), and the
% matched glider grid profile position (black dots, joined to the acoustic
% position by a line). Long joining lines mean an acoustic profile was
% matched to a glider profile somewhere else. Prints the distances.
% Uses geoplot/geoscatter (base MATLAB R2018b+); falls back to plain axes.

if nargin < 4, ttl = ''; end
alat = G.avg_lat_gd(:);  alon = G.avg_lon_gd(:);
glat = nan(size(alat));  glon = glat;
if isfield(G, 'glider_latitude'),  glat = G.glider_latitude(:);  end
if isfield(G, 'glider_longitude'), glon = G.glider_longitude(:); end

z_bot = G.zbins_gd(2:end);
rows = z_bot <= 250;
A = G.ABC(rows, :); A(isnan(A)) = 0;
abc_int = sum(A, 1)';
c = log10(abc_int); c(~isfinite(c)) = NaN;

% distance between acoustic and glider-grid position (km, haversine)
R = 6371;
p1 = deg2rad([alat alon]); p2 = deg2rad([glat glon]);
a = sin((p2(:,1)-p1(:,1))/2).^2 + cos(p1(:,1)).*cos(p2(:,1)).*sin((p2(:,2)-p1(:,2))/2).^2;
d_km = 2*R*asin(sqrt(a));
fprintf('[map] %s: acoustic vs glider profile position: median %.2f km, max %.2f km (profile %g); %d profiles > 2 km\n', ...
    ttl, median(d_km(~isnan(d_km))), max(d_km), G.avg_profile_num_gd(find(d_km == max(d_km), 1)), sum(d_km > 2));
bad = alat == 0 | alon == 0 | abs(alat) > 90 | abs(alon) > 180;
if any(bad), fprintf('[map] %d acoustic profiles have impossible positions (0 or out of range)\n', sum(bad)); end

figure; 
ok = ~isnan(track_lat(:)) & ~isnan(track_lon(:));
tl = track_lat(ok); tn = track_lon(ok);
if exist('geoplot', 'file')
    geoplot(tl, tn, '-', 'Color', [0.7 0.7 0.7]); hold on
    for k = find(~isnan(glat))'
        geoplot([alat(k) glat(k)], [alon(k) glon(k)], 'r-');
    end
    geoscatter(glat, glon, 8, 'k', 'filled');
    geoscatter(alat, alon, 30, c, 'o', 'LineWidth', 1);
    geobasemap('topographic');
else
    plot(tn, tl, '-', 'Color', [0.7 0.7 0.7]); hold on
    plot([alon glon]', [alat glat]', 'r-');
    plot(glon, glat, 'k.');
    scatter(alon, alat, 30, c);
    xlabel('Longitude'); ylabel('Latitude'); axis equal
end
cb = colorbar; ylabel(cb, 'log10 ABC, 0-250 m');
title(sprintf('%s: track (grey), acoustic profiles (o), glider profiles (.)', ttl), 'Interpreter', 'none');
hold off
end
