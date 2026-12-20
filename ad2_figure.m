% AD2_FIGURE  Echograms (Sv against time and depth) of Nortek telemetry at
% 70 and 120 kHz, from the struct made by
% f_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA.m.
%
% Set the file, the glider name and, for .mat files made before 12/2026
% (no calibrated Sv stored), the calibration offset. Then run.
%
% 12/2026: axes use the real ping times and bin depths (they were tick
% numbers relabeled by hand, and figure 2's date labels did not match);
% calibrated Sv taken from the struct when present; one plotting block for
% both frequencies.

%% Settings
mat_file = 'C:\Work\2025_calanus\calanus_june_25_telemtry.mat';  % saved DATA struct
glider   = 'amlr08';           % for the titles
cal      = -73.62;             % dB offset, used only if the file has no Sv_70/Sv_120
clim_db  = [];                 % color limits, e.g. [-90 -40]; [] = automatic

%% Load
S = load(mat_file);
if isfield(S, 'DATA'), DATA = S.DATA; end   % else DATA must already be in the workspace

t = DATA.MT_timestamp(:);                   % datenum per ping
z = DATA.depth(:);                          % bin depth (m)

%% Echogram per frequency
freqs = [70 120];
for k = 1:numel(freqs)
    f = freqs(k);
    sv_name = sprintf('Sv_%d', f);
    if isfield(DATA.caldata, sv_name)
        Sv = DATA.caldata.(sv_name);                       % already calibrated
    else
        Sv = DATA.caldata.(sprintf('BS_%d', f)) + cal;     % older files
    end

    figure(k); clf
    pcolor(t, z, Sv.'); shading flat
    set(gca, 'YDir', 'reverse')
    datetick('x', 'yyyy-mm-dd', 'keeplimits')
    cb = colorbar; ylabel(cb, 'Sv (dB re 1 m^{-1})')
    if ~isempty(clim_db), caxis(clim_db); end
    xlabel('Date (UTC)'); ylabel('Depth (m)')
    title(sprintf('%s telemetry %d kHz', glider, f))
end
