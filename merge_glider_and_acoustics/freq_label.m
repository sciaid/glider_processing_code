function s = freq_label(khz)
% FREQ_LABEL  Whole-kHz label for file and NetCDF variable names
% (67.5 -> '67'); the exact frequency is kept in attributes.
s = sprintf('%d', floor(khz));
end
