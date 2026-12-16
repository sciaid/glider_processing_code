# merge_glider_and_acoustics

Merges Echoview ABC cell exports with pyglider/esdglider glider data, and converts ABC to krill density and biomass.

## Order of operations

1. **Echoview.** Export ABC by cells, 5 m × 5 m, one folder per frequency. Use the pitch window and dive regions from the glider template.
2. **esdglider.** Produces `<deployment>-delayed-sci.nc` (glider processed-L1) and `<deployment>_grid-delayed-5m.nc` (glider processed-L3).
3. **`run_merge_glider_acoustics.m`.** Set the paths and settings at the top, then run it. For each frequency it:
   - reads and filters the Echoview .csv files (`f_merge_acoustic_abc`);
   - bins each Echoview interval by depth (`bin_echoview_cells`);
   - assigns intervals to glider dives and averages them per profile (`cells_to_profiles`);
   - removes possible bottom integration and attaches the glider grid variables by profile number (`grid_glider_abc`);
   - saves `gridded_<deployment>_ABC_<freq>kHz.mat`.

   It then writes a copy of the glider grid file, `<grid>-acoustics.nc`, with `abc_<freq>` and `num_pings_profile_<freq>` added (`append_nc_with_acoustics`). The original grid file is not modified.
4. **Conversion factors.** `../SDWBA_conversion_factors/Step10/calculate_cf_glider_NASC.m` takes `units`, either `'ABC'` (the default) or `'NASC'`.
5. **`Glider_paper_figures_and_maps.m`.** Integrates 0–250 m and converts to g m⁻² and biomass. It stops if the conversion factor doesn't match `acoustic_units`.
6. **`BOOSTRP_SPATIAL_GLIDER_ESTIMATES.m`.** Means per 0.2° × 0.1° grid node, to reduce the effect of repeat sampling.

## Folders

- `third_party/`: colorcet, nearestpoint, nearxy, binit. Each keeps its original licence and author.
- `archive/`: the scripts this pipeline replaced, kept for reference. They are not on the path.

## Changes from the 2023–2025 scripts (12/2026)

- **Speed.** Binning and profile averaging are vectorised (`accumarray` and a sparse indicator matrix). On a synthetic test they gave identical ABC to `eview_2_matlab` + the profile loop and ran about 500× faster. The old readme quotes about 8 hours for a 90-day deployment.
- **Sv.** Sv is averaged in the linear domain, with -999 treated as zero backscatter. Previously, dB values were averaged, and -999 values were mixed with real Sv inside a bin.
- **Gap limit.** An Echoview interval is assigned to a dive only if a dive sample lies within `max_gap_s` (60 s by default). Previously any interval, including ones during climbs or at the surface, went to the nearest dive. Set `max_gap_s = Inf` for the old behaviour.
- **Profile matching.** Glider grid variables are matched by exact profile number, not by nearest time. The NetCDF writer matches by exact profile number and by depth-bin midpoint.
- **Bottom check.** It is set by depth (400 m). The old check used row 400, which doesn't exist on a 5 m grid, so it never ran.
- **NetCDF output.** Written to a copy of the grid file. Previously the original was modified, the copy step never ran, and the 120 kHz ping count used the 70 kHz profile index.
- **File order.** Echoview rows are sorted by time, so results no longer depend on file-name order.
