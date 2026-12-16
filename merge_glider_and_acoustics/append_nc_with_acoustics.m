function out_nc = append_nc_with_acoustics(grid_nc, out_nc, gridded, freq_labels)
% APPEND_NC_WITH_ACOUSTICS  Write gridded ABC into a COPY of the pyglider
% grid file (e.g. <deployment>_grid-delayed-5m.nc). The original glider L3
% file is never modified.
%
% out_nc = append_nc_with_acoustics(grid_nc, out_nc, gridded, freq_labels)
%
%   grid_nc      pyglider grid file
%   out_nc       new file to write, e.g. <deployment>_grid-delayed-5m-acoustics.nc
%   gridded      cell array of gridded_glider_abc structs, one per frequency
%   freq_labels  cell array of labels, e.g. {'70','120'} -> abc_70, abc_120
%
% Profiles are placed by exact profile number and depths by bin midpoint, so
% grids with different depth extents line up. The acoustic bins must use the
% same bin size as the glider grid.
%
% Fixes from the old script: it wrote into the original grid file, its copy
% step did not run (undefined outputFolder, *.txt), num_pings_profile_120
% used the 70 kHz profile index, and nearest-profile matching could place a
% profile in the wrong column.

if strcmp(grid_nc, out_nc)
    error('out_nc must differ from grid_nc, so the glider L3 file is not modified.');
end
copyfile(grid_nc, out_nc);
fileattrib(out_nc, '+w');

if isempty(ncinfo_var(out_nc, 'profile'))
    gprof = ncread(out_nc, 'profile_index');
else
    gprof = ncread(out_nc, 'profile');
end
gdepth = ncread(out_nc, 'depth');
gprof = gprof(:); gdepth = gdepth(:);
temp = ncread(out_nc, 'temperature');      % profiles x depth, as ncread returns it
sz = size(temp);
if sz(1) ~= numel(gprof)
    error('Expected profiles x depth from ncread; got %d x %d.', sz(1), sz(2));
end

for f = 1:numel(gridded)
    G = gridded{f};
    lab = freq_labels{f};
    zmid = (G.zbins_gd(1:end-1) + G.zbins_gd(2:end)) / 2;
    [zin, zk] = ismember(round(zmid(:)*100), round(gdepth*100));
    [pin, pk] = ismember(G.avg_profile_num_gd(:), gprof);

    abc = nan(sz);
    abc(pk(pin), zk(zin)) = G.ABC(zin, pin)';
    npings = nan(sz(1), 1);
    npings(pk(pin)) = G.num_pings_profil_gd(pin);
    fprintf('[append_nc] %s kHz: %d of %d profiles and %d of %d depth bins placed.\n', ...
        lab, sum(pin), numel(pin), sum(zin), numel(zin));

    vname = ['abc_' lab];
    nccreate(out_nc, vname, 'Dimensions', {'time', sz(1), 'depth', sz(2)}, 'Datatype', 'double');
    ncwrite(out_nc, vname, abc);
    ncwriteatt(out_nc, vname, 'units', 'm2 m-2');
    ncwriteatt(out_nc, vname, 'long_name', ['area backscattering coefficient, ' lab ' kHz']);
    ncwriteatt(out_nc, vname, 'instrument', 'instrument_echosounder');
    ncwriteatt(out_nc, vname, 'comment', ['Mean ABC per glider profile and depth bin from Echoview cell exports ' ...
        '(cleaned of background and impulse noise). Bins with possible bottom integration set to NaN.']);

    nname = ['num_pings_profile_' lab];
    nccreate(out_nc, nname, 'Dimensions', {'time', sz(1)}, 'Datatype', 'double');
    ncwrite(out_nc, nname, npings);
    ncwriteatt(out_nc, nname, 'comment', 'Number of Echoview intervals averaged into each profile');
    ncwriteatt(out_nc, nname, 'units', '1');
end
end

function v = ncinfo_var(fn, name)
ni = ncinfo(fn);
v = [];
for i = 1:numel(ni.Variables)
    if strcmp(ni.Variables(i).Name, name), v = ni.Variables(i); return; end
end
end
