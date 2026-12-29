function [files, dz] = write_sounder_depth_evl(evl_in, out_dir, dz)
% WRITE_SOUNDER_DEPTH_EVL  Depth line (.evl) at each transducer's depth
%
% files = write_sounder_depth_evl(evl_in)
% [files, dz] = write_sounder_depth_evl(evl_in, out_dir, dz)
%
% esdglider writes one Echoview depth line, <deployment>.depth.evl, at the
% depth of the glider's pressure sensor. On a dive the transducers sit deeper
% than that. This reads the line, adds one constant offset per sounder, and
% writes a copy for each:
%   <deployment>_AZFP.depth.evl
%   <deployment>_SIG.depth.evl
% The input file is not changed. Copies from an earlier run are replaced.
%
% Import each copy as DEPTH in that sounder's EV file. Do not also enter the
% offset in Echoview (Transducer Properties, Z - vertical offset), or it is
% counted twice.
%
% Inputs:
%   evl_in  - <deployment>.depth.evl from esdglider. Missing or [] = pick it.
%   out_dir - folder for the copies. Missing or [] = the folder of evl_in.
%   dz      - offsets to add (m, positive = deeper), a struct with one field
%             per sounder, e.g. struct('AZFP', 0.58). The field name goes in
%             the file name. Missing or [] = both sounders, from the
%             distances below.
%
% Outputs:
%   files   - names of the files written
%   dz      - offsets used (m)
%
% Example:
%   write_sounder_depth_evl('glider_acoustics\amlr08-20260415\01_glider\ancillary-products\echoview\amlr08-20260415.depth.evl');
%
% Offset = L*sin(pitch) + h*cos(pitch), at the pitch where the beam is
% vertical (the mount angle), rounded to 1 cm. It is for dives only.
% Dive pitch within 5 deg of the mount angle changes it by at most 0.16 m.

% ---- distances from the pressure sensor to the center of each transducer ----
% measured by A Cossio, 12/29/2026; measure again if a sounder is moved or
% fitted to a different glider
%          name    L forward (in)  h below (in)  nose-down mount angle (deg)
geom = {'AZFP',    42,             7,            22.7; ...
        'SIG',     82,             6,            26.0};

if nargin < 3 || isempty(dz)
    dz = struct();
    for i = 1:size(geom, 1)
        a = geom{i, 4}*pi/180;
        off = (geom{i, 2}*sin(a) + geom{i, 3}*cos(a))*0.0254;    % in to m
        dz.(geom{i, 1}) = round(off*100)/100;
    end
end
if ~isstruct(dz) || numel(dz) ~= 1
    error('write_sounder_depth_evl:badOffset', ...
        'dz must be a struct with one offset (m) per sounder, e.g. struct(''AZFP'', 0.58).');
end
names = fieldnames(dz);
for i = 1:numel(names)
    v = dz.(names{i});
    if ~(isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v))
        error('write_sounder_depth_evl:badOffset', 'dz.%s must be one number in m.', names{i});
    end
end

% ---- input file ----
if nargin < 1 || isempty(evl_in)
    [f, d] = uigetfile('*.evl', 'Pick the esdglider depth line (<deployment>.depth.evl)');
    if isequal(f, 0)
        disp('User pressed cancel. Nothing written.')
        files = {};
        return
    end
    evl_in = fullfile(d, f);
end
evl_in = char(evl_in);
[d, base, ext] = fileparts(evl_in);
tok = regexp([base ext], '^(.+)\.depth\.evl$', 'tokens', 'once');
if isempty(tok)
    error('write_sounder_depth_evl:badName', '%s is not a <deployment>.depth.evl file.', evl_in);
end
dep = tok{1};
if ~isempty(regexp(dep, '_(AZFP|SIG)$', 'once')) || any(cellfun(@(n) ~isempty(regexp(dep, ['_' n '$'], 'once')), names))
    error('write_sounder_depth_evl:alreadyDone', ...
        '%s already has an offset added. Use the original esdglider file.', evl_in);
end
if nargin < 2 || isempty(out_dir)
    out_dir = d;
end
out_dir = char(out_dir);
if ~isempty(out_dir) && ~exist(out_dir, 'dir')
    error('write_sounder_depth_evl:noFolder', 'Folder not found: %s', out_dir);
end

% ---- read: header, number of points, then date, time, depth, status ----
fid = fopen(evl_in, 'r');
if fid < 0
    error('write_sounder_depth_evl:noFile', 'Cannot open %s', evl_in);
end
hdr = strtrim(fgetl(fid));
n = str2double(fgetl(fid));
C = textscan(fid, '%f%f%f%f', 'Delimiter', '\t');
fclose(fid);
if isempty(strfind(hdr, 'EVBD')) || isnan(n) %#ok<STREMP>
    error('write_sounder_depth_evl:badFile', '%s is not an Echoview line file.', evl_in);
end
nr = cellfun(@numel, C);
if any(nr ~= n) || any(isnan(C{1})) || any(isnan(C{2})) || any(isnan(C{4}))
    error('write_sounder_depth_evl:badFile', ...
        '%s should have %d points of date, time, depth and status, but does not. Is it complete?', evl_in, n);
end
M = [C{:}];
ok = ~isnan(M(:, 3)) & M(:, 3) > -10000;    % blank or -10000.99 = no depth: left as is

% ---- write one copy per sounder ----
files = cell(numel(names), 1);
for i = 1:numel(names)
    out = M;
    out(ok, 3) = out(ok, 3) + dz.(names{i});
    txt = sprintf('%08d\t%010d\t%.4f\t%d\n', out');
    txt = strrep(txt, sprintf('\tNaN\t'), sprintf('\t\t'));
    files{i} = fullfile(out_dir, sprintf('%s_%s.depth.evl', dep, names{i}));
    fid = fopen(files{i}, 'w');
    if fid < 0
        error('write_sounder_depth_evl:noWrite', ...
            'Cannot write %s. If the folder is read-only, give another one as the 2nd input.', files{i});
    end
    fprintf(fid, '%s\n%d\n', hdr, n);
    fwrite(fid, txt);
    fclose(fid);
    fprintf('%s: %.2f m added to %d of %d points, saved %s\n', names{i}, dz.(names{i}), sum(ok), n, files{i});
end
end
