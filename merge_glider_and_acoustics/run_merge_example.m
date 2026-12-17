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
                           'C:\data\amlr08-20260415\echoview\125kHz'}, ...
                   'ecs', {'amlr08-20260415_AZFP55139_cal20260301.ecs', ...
                           'amlr08-20260415_AZFP55139_cal20260301.ecs'}, ...
                   'ev',  {'ABC_amlr08-20260415_AZFP55139.EV', 'ABC_amlr08-20260415_AZFP55139.EV'});
% instrument and serial_number are read from esdglider's instrument_azfp /
% instrument_echosounder variable (grid or sci file); set them only if that fails:
% cfg.instrument = 'azfp';  cfg.serial_number = '55139';
% Nortek
% cfg.freqs = struct('khz', {70, 120}, 'dir', {'...\70kHz', '...\120kHz'});

cfg.out_dir = 'C:\data\amlr08-20260415\acoustics';
% Optional (defaults shown in merge_glider_acoustics.m):
% cfg.max_gap_s = 60;  cfg.survey_window = [datenum(2026,4,20) datenum(2026,5,30)];
% cfg.plot = true;

[gridded, details] = merge_glider_acoustics(cfg);
