% RUN_MERGE_EXAMPLE  Settings for one deployment. Copy this file per
% deployment (e.g. run_amlr08_20260415.m) and keep it with the outputs as
% the record of the run.

cfg = struct();
cfg.deployment = 'amlr08-20260415';
cfg.sci_nc  = 'C:\data\amlr08-20260415\processed-L1\amlr08-20260415-delayed-sci.nc';
cfg.grid_nc = 'C:\data\amlr08-20260415\processed-L3\amlr08-20260415_grid-delayed-5m.nc';

% AZFP
cfg.freqs = struct('khz', {67.5, 125}, ...
                   'dir', {'C:\data\amlr08-20260415\echoview\67kHz', ...
                           'C:\data\amlr08-20260415\echoview\125kHz'});
% Nortek
% cfg.freqs = struct('khz', {70, 120}, 'dir', {'...\70kHz', '...\120kHz'});

% Deployment .ecs and EV file (each covers all frequencies); recorded in the NetCDF
cfg.ecs     = 'amlr08-20260415_AZFP55139_cal20260301.ecs';
cfg.ev_file = 'ABC_amlr08-20260415_AZFP55139.EV';

% instrument and serial_number are read from esdglider's instrument_azfp /
% instrument_echosounder variable (grid or sci file); set them only if that fails:
% cfg.instrument = 'azfp';  cfg.serial_number = '55139';

cfg.out_dir = 'C:\data\amlr08-20260415\acoustics';
% Optional (defaults shown in merge_glider_acoustics.m):
% cfg.max_gap_s = 60;

% Survey window, to drop the transits to and from the survey area. Pick it
% once on the track with pick_survey_window(cfg.sci_nc), then paste the
% line it prints here:
% cfg.survey_window = [datenum(2026,4,20,0,0,0) datenum(2026,5,30,0,0,0)];
cfg.plot = true;   % echogram + map to check positions
% cfg.sv_floor = -80;   % default: cells with Sv_mean < -80 dB -> ABC 0 (Reiss et al. 2021)

% dB-difference histogram, Sv(high) - Sv(low), per 5 m bin of each Echoview
% interval, 0-250 m, both Sv > -80 dB (on by default with two frequencies).
% With three frequencies set the pair. The krill window drawn on it comes
% from krill_db_window: -3.4 to 8.98 dB for 125-67.5 kHz (Reiss et al.
% 2021); 120-70 kHz is a placeholder there until defined. Override only to
% explore another window.
% cfg.dsv_pair  = [125 67.5];
% cfg.db_window = [lo hi];

[gridded, details, dsv] = merge_glider_acoustics(cfg);
