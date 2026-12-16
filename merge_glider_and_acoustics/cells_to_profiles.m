function P = cells_to_profiles(B, glider_time, glider_profile, max_gap_s, use_profiles)
% CELLS_TO_PROFILES  Assign each Echoview interval to a glider profile and
% average the binned data per profile. Replaces the per-profile loops in
% scr_load_glider_and_acoustic_data_nc_two_freq.m.
%
% P = cells_to_profiles(B, glider_time, glider_profile, max_gap_s, use_profiles)
%
%   B               output of bin_echoview_cells
%   glider_time     glider science time stamps (datenum)
%   glider_profile  profile_index at those times
%   max_gap_s       an interval is only assigned if a glider sample of an
%                   accepted profile lies within this many seconds
%                   (default 60; Inf reproduces the old behaviour)
%   use_profiles    function handle choosing which profile_index values to
%                   use. Default: odd whole numbers (dives), as before.
%
%   P.prfl_abc        nZ x nP mean ABC per depth bin (omit NaN)
%   P.prfl_sv         nZ x nP mean Sv (dB), from the linear mean; -999 where 0
%   P.num_pings_profil 1 x nP number of Echoview intervals averaged (the
%                     old name is kept; it counts intervals, not pings)
%   P.avg_profile_num, P.avg_time, P.avg_lat, P.avg_lon   1 x nP
%   P.zbins           bin edges
%   P.n_unmatched     intervals dropped because no glider sample was close

if nargin < 4 || isempty(max_gap_s), max_gap_s = 60; end
if nargin < 5 || isempty(use_profiles)
    use_profiles = @(p) mod(p,1) == 0 & rem(p,2) == 1;
end

glider_time = glider_time(:); glider_profile = glider_profile(:);
keep = use_profiles(glider_profile) & ~isnan(glider_time);
gt = glider_time(keep); gp = glider_profile(keep);
[gt, iu] = unique(gt); gp = gp(iu);     % sorted, unique times for interp1

% nearest accepted glider sample for each interval
j = interp1(gt, 1:numel(gt), B.t, 'nearest', 'extrap');
gap_s = abs(gt(j)' - B.t) * 86400;
matched = gap_s <= max_gap_s;
prof_of_interval = gp(j)';

[prof, ~, g] = unique(prof_of_interval(matched));
nP = numel(prof);
cols = find(matched);
% indicator matrix: interval -> profile
G = sparse(cols, g, 1, numel(B.t), nP);

A = B.abc;  hasA = ~isnan(A);  A(~hasA) = 0;
S = B.sv_lin; hasS = ~isnan(S); S(~hasS) = 0;
nA = hasA * G;  nS = hasS * G;
prfl_abc = full((A * G) ./ nA);   prfl_abc(full(nA) == 0) = NaN;
sv_lin   = full((S * G) ./ nS);   sv_lin(full(nS) == 0) = NaN;
prfl_sv = 10*log10(sv_lin);
prfl_sv(sv_lin == 0) = -999;

cnt = full(sum(G, 1));
P.prfl_abc = prfl_abc;
P.prfl_sv = prfl_sv;
P.num_pings_profil = cnt;
P.avg_profile_num = prof(:)';
P.avg_time = full((B.t * G) ./ cnt);
P.avg_lat  = full((B.lat * G) ./ cnt);
P.avg_lon  = full((B.lon * G) ./ cnt);
P.zbins = B.edges;
P.n_unmatched = sum(~matched);
end
