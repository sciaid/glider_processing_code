function [Freq, seaAbs, seaC, psiDep, env] = seaabsspeed_nc(netcd, date_ST, date_ED, zmax, c_tank, psi_tank)
% SEAABSSPEED_NC  Deployment sound speed, absorption and adjusted beam angle
% for building a deployment .ecs from a tank-calibration .ecs.
%
% [Freq, seaAbs, seaC, psiDep, env] = seaabsspeed_nc(netcd, date_ST, date_ED, zmax, c_tank, psi_tank)
%
% Inputs (all optional; prompts are used for any that are missing):
%   netcd    - glider science time series NetCDF from pyglider/esdglider,
%              e.g. <deployment>-delayed-sci.nc (glider processed-L1). It must
%              hold time, temperature, conductivity, salinity and depth as vectors.
%   date_ST  - start date, YYYYMMDD (inclusive)
%   date_ED  - end date, YYYYMMDD (inclusive)
%   zmax     - deepest depth (m) to include; use the bottom of the acoustic
%              integration range. Default 250.
%   c_tank   - sound speed (m/s) at which psi_tank applies, i.e. the tech-tank
%              sound speed for a beam angle fitted in the tank. Optional.
%   psi_tank - equivalent two-way beam angle(s) (dB re 1 sr) from the tank
%              .ecs; scalar, or one value per element of Freq. Optional.
%
% Outputs:
%   Freq   - frequencies (kHz)
%   seaAbs - absorption (dB/m) per frequency, mean of per-sample values
%            over the selected samples (path mean; Demer et al. 2015, 2.1.2.5)
%   seaC   - harmonic mean sound speed (m/s) over the selected samples
%            (Demer et al. 2015, Eq. 2.3a)
%   psiDep - beam angle adjusted to seaC: psi_tank + 20*log10(seaC/c_tank)
%            (Demer et al. 2015, Eq. 2.10, after Bodholt 2002). NaN if
%            c_tank or psi_tank is not given.
%   env    - struct with file, dates, depth range, number of samples, mean
%            and range of T and S, for the deployment _env csv / processing log
%
% Sound speed and absorption formulas are those in ASL's LoadAZFP.m
% (absorption in the Fisher & Simmons 1977 form; sound speed Coppens-type).
% Each sample's own T, S and depth are used, then averaged.
%
% A Cossio 10/24/2018
% A Cossio 5/12/22 added frequencies from the Nortek
% A Cossio 2/9/23 added AZFP frequencies
% A Cossio 4/4/2025 converted from Socib mat file to NetCDF
% A Cossio 4/20/2026 updated to generalize reading netcdfs
% 12/2026 depth limit (zmax), inclusive dates, per-sample c and absorption
%   with harmonic-mean c, beam-angle adjustment, works when called with
%   arguments, 67.5 kHz for the AZFP channel.

% ---- inputs ----
if nargin < 1 || isempty(netcd)
    [FileName, PathName] = uigetfile('*.nc', 'Pick glider science time series NetCDF (-sci.nc)');
    if isequal(FileName, 0)
        disp('User pressed cancel. Processing aborted.')
        Freq = []; seaAbs = []; seaC = []; psiDep = []; env = [];
        return
    end
    netcd = fullfile(PathName, FileName);
end
if nargin < 2 || isempty(date_ST)
    date_ST = input('Please enter start date (YYYYMMDD): ');
end
if nargin < 3 || isempty(date_ED)
    date_ED = input('Please enter end date (YYYYMMDD): ');
end
if isempty(date_ST) || isempty(date_ED)
    error('seaabsspeed_nc:noDates', 'Start and end dates (YYYYMMDD) are required.');
end
if nargin < 4 || isempty(zmax)
    zmax = 250;
end
if nargin < 5
    c_tank = [];
end
if nargin < 6
    psi_tank = [];
end

% ---- read data ----
t = ncread(netcd, 'time');
dte = str2double(string(datetime(t, 'ConvertFrom', 'posixtime'), 'yyyyMMdd'));
T = double(ncread(netcd, 'temperature'));
S = double(ncread(netcd, 'salinity'));
Z = double(ncread(netcd, 'depth'));
T = T(:); S = S(:); Z = Z(:); dte = dte(:);

% samples in the date range (inclusive) and depth range, with valid T, S, Z
bb = dte >= date_ST & dte <= date_ED & Z >= 0 & Z <= zmax & ...
     ~isnan(T) & ~isnan(S) & ~isnan(Z);
if ~any(bb)
    error('seaabsspeed_nc:noData', 'No valid samples between %d and %d above %g m.', date_ST, date_ED, zmax);
end
T = T(bb); S = S(bb); P = Z(bb);   % depth (m) used as pressure, as in LoadAZFP.m

% ---- sound speed for each sample (LoadAZFP.m) ----
z = T/10;
c_i = 1449.05 + z.*(45.7 + z.*(-5.21 + 0.23*z)) + (1.333 + z.*(-0.126 + z*0.009)).*(S - 35.0) ...
      + (P/1000).*(16.3 + 0.18*(P/1000));
seaC = 1/mean(1./c_i);             % harmonic mean (travel-time weighted)

% ---- absorption for each sample and frequency (LoadAZFP.m) ----
Freq = [38 67.5 70 74 82 91 99 108 120 125];   % kHz; 67.5 = AZFP channel
freqk = Freq*1000;                              % Hz, row vector
T_K = T + 273.0;
f1 = 1320.0*T_K.*exp(-1700./T_K);
f2 = (1.55e7)*T_K.*exp(-3052./T_K);
k = 1 + P/10.0;
a = (8.95e-8)*(1 + T.*((2.29e-2) - (5.08e-4)*T));
b = (S/35.0).*(4.88e-7).*(1 + 0.0134*T).*(1 - 0.00103*k + (3.7e-7)*(k.*k));
c = (4.86e-13)*(1 + T.*((-0.042) + T.*((8.53e-4) - T*6.23e-6))).*(1 + k.*(-(3.84e-4) + k*7.57e-8));
F2 = freqk.^2;                                  % 1 x nFreq; columns below are frequencies
alpha_i = (a.*f1).*F2./(f1.^2 + F2) + (b.*f2).*F2./(f2.^2 + F2) + c.*F2;   % nSamples x nFreq, dB/m
seaAbs = mean(alpha_i, 1);

% ---- beam angle adjusted for sound speed ----
if ~isempty(c_tank) && ~isempty(psi_tank)
    psiDep = psi_tank + 20*log10(seaC/c_tank);
else
    psiDep = NaN;
end

% ---- record of what was used ----
env = struct('file', netcd, 'date_start', date_ST, 'date_end', date_ED, ...
    'zmax_m', zmax, 'n_samples', numel(T), ...
    'T_mean', mean(T), 'T_min', min(T), 'T_max', max(T), ...
    'S_mean', mean(S), 'S_min', min(S), 'S_max', max(S), ...
    'c_harmonic_mean', seaC, 'c_min', min(c_i), 'c_max', max(c_i), ...
    'c_tank', c_tank, 'psi_tank', psi_tank, 'psi_dep', psiDep);

fprintf('%s\n%d to %d, 0-%g m, %d samples\n', netcd, date_ST, date_ED, zmax, numel(T));
fprintf('T mean %.3f (%.3f to %.3f) degC, S mean %.3f (%.3f to %.3f)\n', ...
    env.T_mean, env.T_min, env.T_max, env.S_mean, env.S_min, env.S_max);
fprintf('Sound speed (harmonic mean) %.2f m/s (samples %.2f to %.2f)\n', seaC, env.c_min, env.c_max);
fprintf('Freq (kHz) / absorption (dB/m):\n');
fprintf('  %6.1f  %.5f\n', [Freq; seaAbs]);
if ~isnan(psiDep(1))
    fprintf('Beam angle: tank %s dB at %.2f m/s -> deployment %s dB\n', ...
        mat2str(psi_tank, 4), c_tank, mat2str(psiDep, 4));
end
end
