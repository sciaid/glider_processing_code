function out_nc = append_nc_with_acoustics(grid_nc, out_nc, gridded, freqs_khz, write_sv, meta)
% APPEND_NC_WITH_ACOUSTICS  Add gridded acoustic variables to a COPY of the
% esdglider/pyglider grid file (<deployment>_grid-delayed-5m.nc, glider
% processed-L3), so glider science and acoustics share one profile x depth
% grid. The original glider file is never modified.
%
% out_nc = append_nc_with_acoustics(grid_nc, out_nc, gridded, freqs_khz, write_sv)
%
%   grid_nc    pyglider grid file
%   out_nc     new file, e.g. <deployment>_grid-delayed-5m-acoustics.nc
%   gridded    cell array of gridded_glider_abc structs (grid_glider_abc)
%   freqs_khz  frequencies in kHz, e.g. [67.5 125]
%   write_sv   also write mean Sv per bin (default true)
%   meta       optional struct:
%                instrument     'azfp' or 'echosounder' (esdglider names);
%                               [] = taken from the file's global attributes
%                serial_number  [] = taken from the instrument_<key> variable
%                               (or global attribute) written by esdglider
%                search_files   other files to search for it, e.g. {sci_nc}
%                ecs, ev_file   cell arrays, one per frequency
%                settings       struct of processing settings
%
% Variables written per frequency f (name uses whole kHz, e.g. 67.5 -> 67):
%   abc_<f>                ABC, m2 m-2, same dimensions as temperature
%   sv_<f>                 mean Sv, dB re 1 m-1 (linear-domain mean)
%   num_pings_profile_<f>  Echoview intervals averaged per profile
% Each carries a frequency attribute with the exact value (e.g. 67.5 kHz).
%
% Matching: profiles by exact profile number; depth by bin index, computed
% from the bin size, so it works whether the grid labels bins at their
% centre (2.5, 7.5, ...) or at top + 0.5 m (0.5, 5.5, ..., older pyglider).
% The acoustic bin size must equal the glider grid bin size.

if nargin < 5 || isempty(write_sv), write_sv = true; end
if nargin < 6 || isempty(meta), meta = struct(); end
for fn = {'instrument','serial_number','ecs','ev_file','settings','search_files'}
    if ~isfield(meta, fn{1}), meta.(fn{1}) = []; end
end
if isfile(out_nc)
    [~, a] = fileattrib(grid_nc); [~, b] = fileattrib(out_nc);
    if strcmpi(a.Name, b.Name)
        error('out_nc must differ from grid_nc, so the glider L3 file is not modified.');
    end
end
copyfile(grid_nc, out_nc, 'f');
try, fileattrib(out_nc, '+w'); catch, end   % make the copy writable (MATLAB)

info = ncinfo(out_nc);
vnames = {info.Variables.Name};
if any(strcmp(vnames, 'profile')), gprof = double(ncread(out_nc, 'profile'));
else, gprof = double(ncread(out_nc, 'profile_index')); end
gprof = gprof(:);
gdepth = double(ncread(out_nc, 'depth')); gdepth = gdepth(:);

% layout of the glider 2-D variables (use temperature as the template)
tv = info.Variables(strcmp(vnames, 'temperature'));
dims = {tv.Dimensions.Name};
lens = [tv.Dimensions.Length];
dprof = find(lens == numel(gprof) & ~strcmp(dims, 'depth'), 1);
ddep  = find(strcmp(dims, 'depth'), 1);
if isempty(dprof) || isempty(ddep)
    error('Could not find the profile and depth dimensions of temperature.');
end

% instrument and serial number, if not given: esdglider/pyglider write
% instrument_<key> as a variable whose attributes include serial_number (as
% on the IOOS glider DAC); some files carry it as a global attribute. Look in
% the grid copy, then in meta.search_files (e.g. the sci time series).
files = [{out_nc}, meta.search_files];
keys = {'azfp', 'echosounder'};
if ~isempty(meta.instrument), keys = {meta.instrument}; end
for fi = 1:numel(files)
    if ~isempty(meta.serial_number) && ~isempty(meta.instrument), break; end
    [k, sn] = find_instrument(files{fi}, keys);
    if ~isempty(k)
        if isempty(meta.instrument), meta.instrument = k; end
        if isempty(meta.serial_number), meta.serial_number = sn; end
    end
end
instr_key = '';
if ~isempty(meta.instrument), instr_key = ['instrument_' meta.instrument]; end
if isempty(meta.serial_number)
    warning('No echosounder serial number found in %s or given; set cfg.serial_number.', grid_nc);
    meta.serial_number = 'unknown';
end
if isnumeric(meta.serial_number), meta.serial_number = num2str(meta.serial_number); end
if isempty(instr_key), instr_key = 'instrument_echosounder'; end

% glider depth bin index
dz = median(diff(gdepth));
gk = floor(gdepth / dz + 1e-6);          % 2.5 -> 0, 0.5 -> 0, 7.5 -> 1, ...

for f = 1:numel(gridded)
    G = gridded{f};
    khz = freqs_khz(f);
    lab = freq_label(khz);
    adz = unique(round(diff(G.zbins_gd) * 1e6) / 1e6);
    if numel(adz) ~= 1 || abs(adz - dz) > 1e-6
        error('%g kHz: acoustic bin size (%s m) differs from the glider grid (%g m).', khz, mat2str(adz), dz);
    end
    ak = round(G.zbins_gd(1:end-1) / dz);  ak = ak(:);   % acoustic bin index from top edges
    [zin, zk] = ismember(ak, gk);
    [pin, pk] = ismember(G.avg_profile_num_gd(:), gprof);

    % profile x depth, then arrange in the file's dimension order
    abc = nan(numel(gprof), numel(gdepth));
    abc(pk(pin), zk(zin)) = G.ABC(zin, pin)';
    sv = nan(numel(gprof), numel(gdepth));
    if write_sv && isfield(G, 'gd_prfl_sv')
        svs = G.gd_prfl_sv(zin, pin)';
        svs(svs <= -999) = -999;
        sv(pk(pin), zk(zin)) = svs;
    end
    npings = nan(numel(gprof), 1);
    npings(pk(pin)) = G.num_pings_profil_gd(pin);
    if dprof > ddep, abc = abc.'; sv = sv.'; end

    fprintf('[append_nc] %g kHz: %d of %d profiles, %d of %d depth bins placed.\n', ...
        khz, sum(pin), numel(pin), sum(zin), numel(zin));
    if any(~zin & any(~isnan(G.ABC), 2))
        warning('%g kHz: acoustic data below the glider grid''s deepest bin were not written.', khz);
    end

    dimspec = {dims{1}, lens(1), dims{2}, lens(2)};
    common = {'frequency', khz, 'frequency_units', 'kHz', 'instrument', instr_key, ...
              'instrument_serial_number', meta.serial_number, ...
              'source', sprintf('Echoview cell export, %g m bins, averaged per glider dive profile', dz)};
    if numel(meta.ecs) >= f && ~isempty(meta.ecs{f}),         common = [common, {'calibration_file', meta.ecs{f}}]; end
    if numel(meta.ev_file) >= f && ~isempty(meta.ev_file{f}), common = [common, {'echoview_file', meta.ev_file{f}}]; end

    write_var(out_nc, ['abc_' lab], dimspec, abc, [{'units', 'm2 m-2', ...
        'long_name', sprintf('area backscattering coefficient at %g kHz', khz), ...
        'comment', ['Mean ABC per glider profile and depth bin. Noise-cleaned in Echoview; ' ...
                    'bins with possible bottom integration set to NaN.']}, common]);
    if write_sv
        write_var(out_nc, ['sv_' lab], dimspec, sv, [{'units', 'dB re 1 m-1', ...
            'long_name', sprintf('mean volume backscattering strength at %g kHz', khz), ...
            'comment', 'Linear-domain mean of Echoview cell Sv_mean; -999 = no backscatter in any cell.'}, common]);
    end
    write_var(out_nc, ['num_pings_profile_' lab], {dims{dprof}, lens(dprof)}, npings, [{'units', '1', ...
        'long_name', sprintf('Echoview intervals averaged per profile at %g kHz', khz)}, common]);
end

hist = '';
ni = ncinfo(out_nc);
ga = ni.Attributes;
if ~isempty(ga) && any(strcmp({ga.Name}, 'history'))
    hist = ncreadatt(out_nc, '/', 'history');
end
if ~isempty(meta.settings)
    st = meta.settings;
    ncwriteatt(out_nc, '/', 'acoustic_processing', sprintf( ...
        'merge_glider_acoustics.m; max_gap_s=%g; min_cells=%g; bottom_check_depth=%g m; survey_window=%s; run %s', ...
        st.max_gap_s, st.min_cells, st.bottom_check_depth, mat2str(st.survey_window), datestr(now, 31)));
end
ncwriteatt(out_nc, '/', 'history', sprintf('%s\n%s: acoustic variables added by append_nc_with_acoustics.m from %s', ...
    hist, datestr(now, 31), grid_nc));
end

function write_var(fn, name, dimspec, x, atts)
nccreate(fn, name, 'Dimensions', dimspec, 'Datatype', 'double', 'FillValue', NaN);
ncwrite(fn, name, x);
for k = 1:2:numel(atts)
    ncwriteatt(fn, name, atts{k}, atts{k+1});
end
end

function [key, sn] = find_instrument(fn, keys)
% first instrument_<key> found as a variable (serial_number attribute) or as
% a global attribute (string containing serial_number)
key = ''; sn = '';
ni = ncinfo(fn);
vn = {ni.Variables.Name};
gn = {};
if ~isempty(ni.Attributes), gn = {ni.Attributes.Name}; end
for k = 1:numel(keys)
    name = ['instrument_' keys{k}];
    iv = find(strcmp(vn, name), 1);
    if ~isempty(iv)
        key = keys{k};
        at = ni.Variables(iv).Attributes;
        if ~isempty(at)
            ia = find(strcmp({at.Name}, 'serial_number'), 1);
            if ~isempty(ia), sn = at(ia).Value; end
        end
    elseif any(strcmp(gn, name))
        key = keys{k};
        tok = regexp(char(ncreadatt(fn, '/', name)), 'serial_number[''"]?\s*[:=]\s*[''"]?([^''",}\s]+)', 'tokens', 'once');
        if ~isempty(tok), sn = tok{1}; end
    end
    if ~isempty(key)
        if isnumeric(sn), sn = num2str(sn); end
        return
    end
end
end
