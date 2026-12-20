function DATA = f_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA(path1, Calib_Sv)
% F_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA  Join Nortek echosounder
% telemetry (.mat files converted from .ad2 in MIDAS) into one struct and
% apply the calibration offset.
%
%   DATA = f_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA(path1, Calib_Sv)
%
% Inputs
%   path1     folder with the converted .mat files (each holding Config and
%             Data). Empty or omitted: pick it in a dialog.
%   Calib_Sv  calibration offset in dB, added to the telemetry backscatter:
%             Sv = BS + Calib_Sv. One value for both frequencies, or
%             [offset_70 offset_120]. Default -74 dB.
%
% Output DATA (field names kept from the 2025 version so ad2_figure.m and
% older scripts still work)
%   DATA.MT_timestamp   MATLAB datenum of each telemetry ping (rows, sorted)
%   DATA.Time_stmp      Nortek time stamp (epoch seconds) of each ping
%   DATA.depth          bin depths (m), dZ:dZ:Max_depth; one per column
%   DATA.dZ, DATA.Max_depth, DATA.Blanking   from Config (m)
%   DATA.freq_khz       frequency of each of the 7 telemetry echograms
%   DATA.caldata.BS_70, BS_120       telemetry backscatter, uncalibrated (dB)
%   DATA.caldata.Sv_70, Sv_120       calibrated Sv = BS + offset (dB)
%   DATA.caldata.sv_70, sv_120       calibrated sv in linear units (m^-1)
%   DATA.caldata.Calib_Sv            [offset_70 offset_120] (dB)
%   DATA.cal_VBS_echo_70, cal_VBS_echo_120   same as Sv_70, Sv_120
%   DATA.VBS.VBS_echo_<kHz>          uncalibrated echogram of each channel
%   DATA.Config_out                  Config of the first file
%
% The telemetry carries no depth or glider profile number: pings are in
% time order only, and the files are not labeled by TWR segment.
%
% 2025 C Reiss (initial). 12/2026: calibration applied as a dB offset (it
% was subtracted in linear units, which is a noise-floor removal and turned
% cells below the offset into positive dB); frequencies read from the
% files instead of assumed channel order; path1 used; no cd; only .mat
% files read; arrays joined once instead of grown in the loop; Blanking
% no longer copied from the max-depth field; unused code removed.

if nargin < 2 || isempty(Calib_Sv), Calib_Sv = -74; end
if isscalar(Calib_Sv), Calib_Sv = [Calib_Sv Calib_Sv]; end   % [70 120]

if nargin < 1 || isempty(path1)
    path1 = uigetdir('', 'Pick a Nortek folder with the converted .mat files');
    if isequal(path1, 0), error('f_COMBINE:cancel', 'No folder picked.'); end
end

files = dir(fullfile(path1, '*.mat'));
if isempty(files), error('f_COMBINE:nofiles', 'No .mat files in %s', path1); end
nfile = numel(files);

% Read each file into cells, then join once (growing arrays inside the loop
% copies them on every file).
tstamp = cell(nfile, 1); mtime = cell(nfile, 1); echo = cell(nfile, 7);
for k = 1:nfile
    s = load(fullfile(files(k).folder, files(k).name), 'Config', 'Data');
    if k == 1
        Config_out = s.Config;
        freq_khz = telemetry_freqs(s.Data);
    end
    tstamp{k} = s.Data.EchoTelemetry_TimeStamp(:);
    mtime{k}  = s.Data.EchoTelemetry_MatlabTimeStamp(:);
    for c = 1:7
        echo{k, c} = s.Data.(sprintf('EchoTelemetry_VBSAmpEchogram%d', c));
    end
end
Time_stmp    = vertcat(tstamp{:});
MT_timestamp = vertcat(mtime{:});
[MT_timestamp, order] = sort(MT_timestamp);     % pings in time order
Time_stmp = Time_stmp(order);
VBS = cell(1, 7);
for c = 1:7
    x = vertcat(echo{:, c});
    VBS{c} = x(order, :);                        % pings x depth bins
end

% Channels for 70 and 120 kHz: by the frequency in the file when present,
% else the 2025 channel order (6 = 70 kHz, 7 = 120 kHz).
i70 = nearest_channel(freq_khz, 70, 6);
i120 = nearest_channel(freq_khz, 120, 7);

% Depth bins from Config (m)
Max_depth = Config_out.tmecho_dmax;
dZ = Config_out.tmecho_di;
Blanking = config_field(Config_out, 'blank');   % NaN if no blanking field
depth = dZ:dZ:Max_depth;
if numel(depth) ~= size(VBS{i120}, 2)
    warning('f_COMBINE:depth', ['%d depth bins from Config (dZ %g, dmax %g) ' ...
        'but %d columns in the echograms; depth set to (1:ncol)*dZ.'], ...
        numel(depth), dZ, Max_depth, size(VBS{i120}, 2));
    depth = (1:size(VBS{i120}, 2)) * dZ;
end

% Calibration: Sv = BS + offset (dB), per frequency
BS_70 = VBS{i70};
BS_120 = VBS{i120};
Sv_70 = BS_70 + Calib_Sv(1);
Sv_120 = BS_120 + Calib_Sv(2);

DATA.MT_timestamp = MT_timestamp;
DATA.Time_stmp = Time_stmp;
DATA.times = repmat(MT_timestamp, 1, numel(depth));   % for pcolor(times, depth)
DATA.depth = depth;
DATA.dZ = dZ;
DATA.Max_depth = Max_depth;
DATA.Blanking = Blanking;
DATA.freq_khz = freq_khz;

DATA.caldata.BS_70 = BS_70;
DATA.caldata.BS_120 = BS_120;
DATA.caldata.Sv_70 = Sv_70;
DATA.caldata.Sv_120 = Sv_120;
DATA.caldata.sv_70 = 10.^(Sv_70 / 10);
DATA.caldata.sv_120 = 10.^(Sv_120 / 10);
DATA.caldata.Calib_Sv = Calib_Sv;
DATA.cal_VBS_echo_70 = Sv_70;      % 2025 names
DATA.cal_VBS_echo_120 = Sv_120;

for c = 1:7
    if isfinite(freq_khz(c))
        name = sprintf('VBS_echo_%g', round(freq_khz(c)));
    else
        name = sprintf('VBS_echo_ch%d', c);
    end
    DATA.VBS.(name) = VBS{c};
end
DATA.Config_out = Config_out;

fprintf('f_COMBINE: %d files, %d pings, %d bins of %g m; 70 kHz = channel %d, 120 kHz = channel %d; offsets %g / %g dB\n', ...
    nfile, numel(MT_timestamp), numel(depth), dZ, i70, i120, Calib_Sv(1), Calib_Sv(2));
end

function f = telemetry_freqs(Data)
% Frequency (kHz) of each telemetry echogram, from
% Data.EchoTelemetry_VBSFrequency1..7; NaN where missing.
f = nan(1, 7);
for c = 1:7
    fn = sprintf('EchoTelemetry_VBSFrequency%d', c);
    if isfield(Data, fn)
        v = double(Data.(fn)(:));
        v = v(isfinite(v) & v > 0);
        if ~isempty(v)
            v = median(v);
            if v > 1000, v = v / 1000; end   % Hz -> kHz
            f(c) = v;
        end
    end
end
end

function i = nearest_channel(freq_khz, target, fallback)
% Channel whose frequency is within 5 kHz of target, else fallback.
[d, i] = min(abs(freq_khz - target));
if isnan(d) || d > 5
    if any(isfinite(freq_khz))
        warning('f_COMBINE:freq', 'No telemetry channel near %g kHz (%s); using channel %d.', ...
            target, mat2str(freq_khz), fallback);
    end
    i = fallback;
end
end

function v = config_field(Config, key)
% First tmecho_* field of Config whose name contains key; NaN if none.
fn = fieldnames(Config);
hit = fn(~cellfun(@isempty, regexpi(fn, ['^tmecho.*' key], 'once')));
if isempty(hit), v = NaN; else, v = Config.(hit{1}); end
end
