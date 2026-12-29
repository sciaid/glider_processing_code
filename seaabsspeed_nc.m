function [Freq, seaAbs, seaC, psiDep, env] = seaabsspeed_nc(netcd, date_ST, date_ED, zmax, c_tank, psi_tank, out, instr)
% SEAABSSPEED_NC  Deployment sound speed, absorption and adjusted beam angle
% for building a deployment .ecs from a tank-calibration .ecs.
%
% [Freq, seaAbs, seaC, psiDep, env] = seaabsspeed_nc(netcd, date_ST, date_ED, zmax, c_tank, psi_tank, out, instr)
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
%   out      - where to save the results as a .csv:
%              a folder (the deployment's 02_calibration): the file is named
%                <deployment>_<instr>_env_v<NN>.csv, with the next free
%                version number, so earlier versions are never overwritten;
%              or a full .csv file name, which must not exist yet.
%              Not given: a save dialog opens if the NetCDF was also picked
%              in a dialog; otherwise nothing is saved. '' = never save.
%   instr    - instrument code and serial for the file name, e.g.
%              'AZFP55139' or 'SIG103456'. [] = read from the
%              instrument_azfp / instrument_echosounder entry in the NetCDF.
%
% Example (saves the next version in the deployment's 02_calibration folder):
%   seaabsspeed_nc('amlr08-20260415-delayed-sci.nc', 20260420, 20260530, ...
%       250, [], [], 'glider_acoustics\amlr08-20260415\02_calibration', 'AZFP55139');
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
%            and range of T and S, and saved_to, the .csv written ('' = none)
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
%   arguments, 67.5 kHz for the AZFP channel; saves the results to .csv.

% ---- inputs ----
picked = nargin < 1 || isempty(netcd);     % NetCDF chosen in a dialog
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
if nargin < 8
    instr = '';
end
ask_save = nargin < 7 && picked;
if nargin < 7
    out = '';
end
% stop here if an input has the wrong form, and say which one
check_inputs(netcd, date_ST, date_ED, zmax, c_tank, psi_tank, out, instr);

% settle the file name first, so a problem with it shows before the run
out = char(out); instr = char(instr);
if ~isempty(out)
    out = env_file_name(out, netcd, instr);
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
    'c_tank', c_tank, 'psi_tank', psi_tank, 'psi_dep', psiDep, 'saved_to', '');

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

% ---- save ----
if ask_save
    [dep, code] = name_parts(netcd, instr);
    if isempty(code), code = 'INSTRUMENT'; end
    [f, d] = uiputfile('*.csv', 'Save conditions file (deployment 02_calibration folder)', ...
        sprintf('%s_%s_env_v01.csv', dep, code));
    if ~isequal(f, 0), out = fullfile(d, f); end
end
if isempty(out)
    fprintf('Not saved. To save, give the deployment''s 02_calibration folder as the 7th input.\n');
else
    write_env(out, env, Freq, seaAbs);
    env.saved_to = out;
    fprintf('Saved %s\n', out);
end
end

function check_inputs(netcd, date_ST, date_ED, zmax, c_tank, psi_tank, out, instr)
% error naming the first input that has the wrong form
is_text = @(x) ischar(x) || isa(x, 'string');
is_num = @(x) isnumeric(x) && isreal(x) && all(isfinite(x(:)));
if ~is_text(netcd)
    bad_input('netcd (1st input)', 'the NetCDF file name in quotes', netcd);
end
if ~is_date(date_ST)
    bad_input('date_ST (2nd input)', 'one date as a number without quotes, YYYYMMDD, e.g. 20260420', date_ST);
end
if ~is_date(date_ED)
    bad_input('date_ED (3rd input)', 'one date as a number without quotes, YYYYMMDD, e.g. 20260530', date_ED);
end
if date_ST > date_ED
    error('seaabsspeed_nc:badInput', 'date_ST (%d) is after date_ED (%d).', date_ST, date_ED);
end
if ~(isnumeric(zmax) && isscalar(zmax) && isreal(zmax) && zmax > 0)    % Inf = full depth
    bad_input('zmax (4th input)', 'one positive depth in m, e.g. 250 (not [0 250])', zmax);
end
if ~isempty(c_tank) && ~(is_num(c_tank) && isscalar(c_tank) && c_tank > 0)
    bad_input('c_tank (5th input)', 'one sound speed in m/s, e.g. 1500, or []', c_tank);
end
if ~isempty(psi_tank) && ~(is_num(psi_tank) && any(numel(psi_tank) == [1 10]))
    bad_input('psi_tank (6th input)', 'one beam angle in dB, or 10 (one per frequency in Freq), or []', psi_tank);
end
if ~isempty(out) && ~is_text(out)
    bad_input('out (7th input)', 'a folder or .csv file name in quotes', out);
end
if ~isempty(instr) && ~is_text(instr)
    bad_input('instr (8th input)', 'the instrument and serial number in quotes, e.g. ''AZFP55139''', instr);
end
end

function ok = is_date(d)
% true for one real calendar date given as a YYYYMMDD number
ok = isnumeric(d) && isscalar(d) && isreal(d) && d >= 19000101 && d <= 99991231 && d == floor(d);
if ok
    d = double(d);
    v = datevec(datenum(floor(d/1e4), mod(floor(d/100), 100), mod(d, 100)));
    ok = v(1)*1e4 + v(2)*100 + v(3) == d;    % e.g. 20260431 rolls over to May 1
end
end

function bad_input(name, want, got)
if ischar(got) && size(got, 1) <= 1
    s = ['''' got ''''];
elseif isnumeric(got) && isscalar(got)
    s = num2str(got, 12);
elseif isnumeric(got) && ~isempty(got) && numel(got) <= 12
    s = mat2str(got);
else
    s = sprintf('a %s %s', strrep(num2str(size(got)), '  ', ' x '), class(got));
end
error('seaabsspeed_nc:badInput', '%s must be %s. Got %s.', name, want, s);
end

function fn = env_file_name(out, netcd, instr)
% full .csv name from a folder (next free version) or a file name
[d, ~, ext] = fileparts(out);
if strcmpi(ext, '.csv')
    if exist(out, 'file')
        error('seaabsspeed_nc:exists', '%s already exists. Use a new version number.', out);
    end
    if ~isempty(d) && ~exist(d, 'dir')
        error('seaabsspeed_nc:noFolder', 'Folder not found: %s', d);
    end
    fn = out;
    return
end
if ~exist(out, 'dir')
    error('seaabsspeed_nc:noFolder', 'Folder not found: %s', out);
end
[dep, code] = name_parts(netcd, instr);
if isempty(code)
    error('seaabsspeed_nc:noInstrument', ['Instrument and serial number not found in the ' ...
        'NetCDF (or it lists more than one). Give them as the 8th input, e.g. ''AZFP55139''.']);
end
stem = sprintf('%s_%s_env_v', dep, code);
L = dir(fullfile(out, [stem '*.csv']));
v = 0;
for i = 1:numel(L)
    tok = regexp(L(i).name, '_env_v(\d+)\.csv$', 'tokens', 'once');
    if ~isempty(tok), v = max(v, str2double(tok{1})); end
end
fn = fullfile(out, sprintf('%s%02d.csv', stem, v + 1));
end

function [dep, code] = name_parts(netcd, instr)
% deployment from the file name (<deployment>-delayed-sci.nc) and
% instrument code + serial from instr or the NetCDF
[~, dep] = fileparts(netcd);
tok = regexp(dep, '^(.*?\d{8})', 'tokens', 'once');
if ~isempty(tok), dep = tok{1}; end
code = instr;
if ~isempty(code), return; end
ni = ncinfo(netcd);
vn = {ni.Variables.Name};
gn = {};
if ~isempty(ni.Attributes), gn = {ni.Attributes.Name}; end
keys = {'azfp', 'AZFP'; 'echosounder', 'SIG'};      % esdglider name, file code
found = {};
for k = 1:size(keys, 1)
    name = ['instrument_' keys{k, 1}];
    sn = '';
    iv = find(strcmp(vn, name), 1);
    if ~isempty(iv)
        at = ni.Variables(iv).Attributes;
        if ~isempty(at)
            ia = find(strcmp({at.Name}, 'serial_number'), 1);
            if ~isempty(ia), sn = at(ia).Value; end
        end
    elseif any(strcmp(gn, name))
        tok = regexp(char(ncreadatt(netcd, '/', name)), ...
            'serial_number[''"]?\s*[:=]\s*[''"]?([^''",}\s]+)', 'tokens', 'once');
        if ~isempty(tok), sn = tok{1}; end
    end
    if isnumeric(sn), sn = num2str(sn); end
    sn = regexprep(char(sn), '[^A-Za-z0-9]', '');   % safe in a file name
    if ~isempty(sn), found{end + 1} = [keys{k, 2} sn]; end %#ok<AGROW>
end
if numel(found) == 1, code = found{1}; end
end

function write_env(fn, env, Freq, seaAbs)
% one row per value: quantity, frequency_kHz (blank if none), value, units
fid = fopen(fn, 'w');
if fid < 0
    error('seaabsspeed_nc:noWrite', 'Cannot write %s', fn);
end
fprintf(fid, 'quantity,frequency_kHz,value,units\n');
fprintf(fid, 'source_file,,"%s",\n', env.file);
fprintf(fid, 'created,,%s,local time\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf(fid, 'date_start,,%d,YYYYMMDD\n', env.date_start);
fprintf(fid, 'date_end,,%d,YYYYMMDD\n', env.date_end);
fprintf(fid, 'depth_min,,0,m\n');
fprintf(fid, 'depth_max,,%g,m\n', env.zmax_m);
fprintf(fid, 'n_samples,,%d,\n', env.n_samples);
rows = {'temperature_mean', env.T_mean, 'degC'; 'temperature_min', env.T_min, 'degC'; ...
        'temperature_max', env.T_max, 'degC'; 'salinity_mean', env.S_mean, 'PSU'; ...
        'salinity_min', env.S_min, 'PSU'; 'salinity_max', env.S_max, 'PSU'; ...
        'sound_speed_harmonic_mean', env.c_harmonic_mean, 'm/s'; ...
        'sound_speed_min', env.c_min, 'm/s'; 'sound_speed_max', env.c_max, 'm/s'};
for i = 1:size(rows, 1)
    fprintf(fid, '%s,,%.4f,%s\n', rows{i, :});
end
fprintf(fid, 'absorption,%g,%.6f,dB/m\n', [Freq; seaAbs]);
if ~isnan(env.psi_dep(1))
    fprintf(fid, 'sound_speed_tank,,%.4f,m/s\n', env.c_tank);
    write_psi(fid, 'two_way_beam_angle_tank', env.psi_tank, Freq);
    write_psi(fid, 'two_way_beam_angle_deployment', env.psi_dep, Freq);
end
fclose(fid);
end

function write_psi(fid, name, psi, Freq)
if numel(psi) == numel(Freq)
    fprintf(fid, [name ',%g,%.4f,dB re 1 sr\n'], [Freq(:)'; psi(:)']);
else
    fprintf(fid, '%s,,%.4f,dB re 1 sr\n', name, psi);
end
end
