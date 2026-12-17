function CFS = calculate_cf_glider(LF, units, names)
% CALCULATE_CF_GLIDER  Krill conversion factors (CF), from ABC or NASC to
% areal biomass density (g m^-2), for the glider echosounder frequencies,
% using SDWBA target strength by length and a krill length-frequency
% distribution (LFD).
%
% CFS = calculate_cf_glider(LF)
% CFS = calculate_cf_glider(LF, units)
% CFS = calculate_cf_glider(LF, units, names)
%
% LF     LFD as a text file name or a numeric matrix. Column 1 is krill
%        length (mm); each further column is one LFD (counts or
%        proportions; each is normalised here, so either works). Any number
%        of LFD columns, e.g. one for the Copacabana penguin diet LFD of a
%        season, or three for the CCAMLR clusters (example file
%        example_LFD_CCAMLR_clusters.txt). Lengths must be whole mm within
%        the TS table (10-65 mm); lengths missing from LF count as zero.
% units  'ABC' (default; sa, m^2 m^-2) or 'NASC' (sA, m^2 nmi^-2). The CF
%        must match the quantity it multiplies:
%          CF_ABC  in g m^-2 per (m^2 m^-2), order 1e7 for krill
%          CF_NASC = CF_ABC / (4*pi*1852^2), order 1
% names  column names for the LFDs (default: West, EI, South for three
%        columns, else LFD1, LFD2, ...)
%
% CFS    table, one row per frequency (38 67.5 70 74 82 91 99 108 120 125
%        kHz), columns freq (kHz) and one CF per LFD. The units are in
%        CFS.Properties.UserData. Pick one CF with
%          CF = CFS{CFS.freq == 67.5, 'Copa'};
%        Save it for Glider_paper_figures_and_maps.m with
%          save('CF_Copa_2025_26.mat', 'CFS')
%
% Method (as in SDWBA_conversion_factors/Step10, AMC 2023, CSR/AMC 2010,
% Demer 2007; CCAMLR SG-ASAM 2009/2010):
%   CF(f) = sum_L p(L) w(L) / sum_L p(L) sigma_bs(f, L)      (per ABC)
%   sigma_bs = 10^(TS/10), TS from the full SDWBA model by length
%   (TS_krill_length_values_alt_fin.mat, sound speed 1456 m/s), and
%   w(L) = 2.236e-3 L^3.314 mg, L in mm (CCAMLR 2000), /1e3 for g.
% This replaces calculate_cf_glider.m (hard-coded path) and
% calculate_cf_glider_NASC.m in krill-sdwba-conversion-factors/Step10;
% the numbers are the same.

if nargin < 2 || isempty(units), units = 'ABC'; end
units = upper(units);
if ~any(strcmp(units, {'ABC', 'NASC'}))
    error('calculate_cf_glider:units', 'units must be ''ABC'' or ''NASC''.');
end

if ischar(LF) || isstring(LF)
    lf = load(char(LF));
else
    lf = double(LF);
end
if size(lf, 2) < 2
    error('calculate_cf_glider:lf', 'LF needs a length column and at least one LFD column.');
end
nl = size(lf, 2) - 1;
if nargin < 3 || isempty(names)
    if nl == 3, names = {'West', 'EI', 'South'};
    else, names = arrayfun(@(k) sprintf('LFD%d', k), 1:nl, 'UniformOutput', false); end
end
names = cellstr(names);
if numel(names) ~= nl
    error('calculate_cf_glider:names', '%d names given for %d LFD columns.', numel(names), nl);
end

% TS table: T_TS rows are [38 120 200 67 70 74 82 91 99 108 120 125] kHz,
% columns are krill_ls (mm). Row 4 is labelled 67 kHz in the source and is
% used for the AZFP 67.5 kHz channel, as in Step10.
S = load(fullfile(fileparts(mfilename('fullpath')), 'TS_krill_length_values_alt_fin.mat'));
rows = [1 4 5 6 7 8 9 10 11 12];
freq = [38 67.5 70 74 82 91 99 108 120 125]';
TS = S.T_TS(rows, :);
Ls = S.krill_ls(:)';

% put the LFD on the TS length grid
[ok, k] = ismember(round(lf(:, 1)), Ls);
if any(~ok & any(lf(:, 2:end) > 0, 2))
    bad = lf(~ok & any(lf(:, 2:end) > 0, 2), 1);
    error('calculate_cf_glider:length', ...
        'LFD has krill at lengths outside the TS table (%g-%g mm): %s', Ls(1), Ls(end), mat2str(bad'));
end
if any(abs(lf(:, 1) - round(lf(:, 1))) > 1e-6)
    error('calculate_cf_glider:length', 'LFD lengths must be whole mm.');
end
P = zeros(numel(Ls), nl);
P(k(ok), :) = lf(ok, 2:end);
if any(sum(P, 1) <= 0)
    error('calculate_cf_glider:lf', 'An LFD column has no krill.');
end
P = P ./ sum(P, 1);

w = 2.236e-3 * Ls.^3.314;                 % mg
sigma = 10.^(TS / 10);                    % freq x length
CF = (w * P) ./ (sigma * P) / 1e3;        % g m^-2 per ABC, freq x LFD
if strcmp(units, 'NASC')
    CF = CF / (4 * pi * 1852^2);
end

CFS = array2table([freq CF], 'VariableNames', [{'freq'}, names(:)']);
CFS.Properties.Description = ['CF (g m^-2) per ' units];
CFS.Properties.UserData = units;
fprintf('Conversion factors are per %s.\n', units);
end
