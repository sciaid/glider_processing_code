function E = jolly_hampton(density, transect_id, length_km)
% JOLLY_HAMPTON  Mean density and its variance for one stratum from
% transect means, after Jolly and Hampton (1990).
%
% E = jolly_hampton(density, transect_id, length_km)
%
% density      per dive, e.g. g m-2 (NaN = no data)
% transect_id  per dive, 1..n (0 = not on a transect; ignored)
% length_km    length of each transect (define_transects T.length_km)
%
% Each transect is one sampling unit. With transect mean densities r_i and
% weights w_i = L_i / sum(L):
%   mean  R = sum(w_i r_i)
%   var   V = n/(n-1) * sum(w_i^2 (r_i - R)^2)
%   CV    = sqrt(V) / R
% r_i is the mean of the transect's dives (dives are roughly evenly spaced
% along the track).
%
% Jolly, G.M. and Hampton, I. 1990. A stratified random transect design for
% acoustic surveys of fish stocks. Canadian Journal of Fisheries and
% Aquatic Sciences 47: 1282-1291.
% The method assumes transects placed at random within the stratum; glider
% lines are systematic, which is usually treated as random (and tends to
% overestimate the variance).

density = density(:); transect_id = transect_id(:); length_km = length_km(:);
n = numel(length_km);
r = nan(n, 1);
for i = 1:n
    v = density(transect_id == i);
    v = v(isfinite(v));
    if ~isempty(v), r(i) = mean(v); end
end
use = isfinite(r) & length_km > 0;
L = length_km(use); r = r(use); nu = numel(r);
w = L / sum(L);
E.transect_mean = r;
E.transect_length_km = L;
E.n_transects = nu;
E.mean = sum(w .* r);
if nu > 1
    E.var = nu / (nu - 1) * sum(w.^2 .* (r - E.mean).^2);
else
    E.var = NaN;
end
E.se = sqrt(E.var);
E.cv = E.se / E.mean;
end
