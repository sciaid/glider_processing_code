function s = read_nc_struct(fn)
% READ_NC_STRUCT  Read every variable of a NetCDF file into a struct.
ni = ncinfo(fn);
s = struct();
for i = 1:numel(ni.Variables)
    vn = ni.Variables(i).Name;
    s.(matlab.lang.makeValidName(vn)) = ncread(fn, vn);
end
end
