function A = polygon_area_m2(lon, lat)
% POLYGON_AREA_M2  Area of a lat/lon polygon on the sphere (m^2).
%
% A = polygon_area_m2(lon, lat)
%
% lon, lat  polygon vertices in degrees, in order (open or closed; either
%           direction). Edges are treated as straight in the sinusoidal
%           (equal-area) projection, which is accurate to well under 1% for
%           survey strata a few hundred km across.
% Earth radius: authalic radius of WGS84, 6371007.2 m.

lon = lon(:); lat = lat(:);
ok = isfinite(lon) & isfinite(lat);
lon = lon(ok); lat = lat(ok);
if numel(lon) < 3, error('polygon_area_m2:n', 'A polygon needs at least 3 vertices.'); end
R = 6371007.2;
lon0 = mean(lon);
x = R * deg2rad(lon - lon0) .* cosd(lat);    % sinusoidal projection
y = R * deg2rad(lat);
A = abs(sum(x .* circshift(y, -1) - circshift(x, -1) .* y)) / 2;
end
