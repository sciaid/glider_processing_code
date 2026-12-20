# merge_glider_and_acoustics

Merges Echoview ABC cell exports with pyglider/esdglider glider data, and converts ABC to krill density and biomass.

## Order of operations

1. **Echoview.** Export ABC by cells, 5 m × 5 m, one folder per frequency. Use the pitch window and dive regions from the glider template.
2. **esdglider.** Produces `<deployment>-delayed-sci.nc` (glider processed-L1) and `<deployment>_grid-delayed-5m.nc` (glider processed-L3).
3. **Survey window (optional).** If the deployment includes transits to or from the survey area, run `pick_survey_window(cfg.sci_nc)`. It shows the track map colored by time above latitude and longitude against time. Click the survey start and end on one of the time panels, check the red section on the map, accept, and paste the printed `cfg.survey_window = ...` line into the deployment's run file.
4. **`merge_glider_acoustics(cfg)`.** Copy `run_merge_example.m` for each deployment (for example `run_amlr08_20260415.m`), fill in the deployment, the two NetCDF files and the frequencies, and run it. The copy is your record of the run. Use `cfg.freqs = struct('khz', {67.5, 125}, 'dir', {...})` for the AZFP, or `{70, 120}` for the Nortek. For each frequency it:
   - reads and filters the Echoview .csv files (`f_merge_acoustic_abc`);
   - bins each Echoview interval by depth (`bin_echoview_cells`);
   - assigns intervals to glider dives and averages them per profile (`cells_to_profiles`);
   - removes possible bottom integration and attaches the glider grid variables by profile number (`grid_glider_abc`);
   - saves `gridded_<deployment>_ABC_<f>kHz.mat`, with `f` in whole kHz (67.5 becomes 67).

   With two or more frequencies it also plots a histogram of the dB difference Sv(high) − Sv(low) (`dsv_histogram`), saved as `dsv_<deployment>_<high>-<low>kHz.mat`. Each value comes from one 5 m bin of one Echoview interval, 0–250 m, where both Sv are above −80 dB. The krill window drawn on it comes from `krill_db_window`: Sv(125) − Sv(67.5) between −3.4 and 8.98 dB (Reiss et al. 2021, Front. Mar. Sci. 8:604043; adopted 2026-12-18). The 120 − 70 kHz Nortek window is a placeholder in that file until it is defined. `cfg.db_window` overrides it. The mask itself is applied in Echoview before the ABC export. Cells with Sv_mean below −80 dB are set to zero backscatter (ABC = 0) when the cells are binned (`cfg.sv_floor`, default −80, as Reiss et al. 2021 set MVBS < −80 dB to zero; `[]` turns it off). If the same threshold is already set in Echoview this changes nothing; the run prints how many cells it zeroed. With three frequencies, set `cfg.dsv_pair`, for example `[125 67.5]`.

   It then writes `<deployment>_grid-delayed-5m-acoustics.nc` (`append_nc_with_acoustics`). This is a copy of the glider L3 grid with `abc_<f>`, `sv_<f>` and `num_pings_profile_<f>` added on the same profile × 5 m grid. Each variable's `frequency` attribute holds the exact value (67.5). Profiles are matched by profile number and depths by bin index, so the copy works whether the grid labels bins 2.5, 7.5, … or 0.5, 5.5, …. The original grid file is never changed. The function's second output returns intermediate results for checking.
5. **Conversion factors.** `CFS = calculate_cf_glider(LF_file, 'ABC', {'Copa'})` in `../conversion_factors/`, then `save('CF_Copa_<season>.mat', 'CFS')`. This step can be done at any point.
6. **`Glider_paper_figures_and_maps.m`.** Set the deployment, `out_dir` (the run file's `cfg.out_dir`), the frequency, the CF file and its LFD column, and the survey area. It integrates 0–250 m, converts to g m⁻² and biomass, and draws the figures. Dives with no acoustic data are NaN (not 0 g m⁻²). It no longer removes deep spikes; use `glider_qc` and Echoview for that. The biomass estimate to report follows Jolly and Hampton (1990). `define_transects` splits the dives into transect lines (the NW–SE lines across Bransfield Strait) and leaves out the connecting legs, turns and transits. Because a glider line is rarely straight, it does not use the dive-to-dive course: it projects each dive onto the across-strait direction (perpendicular to the long axis of the track, printed), finds where that across-strait position turns back by more than `turn_km` (5 km), and keeps each leg between turns that crosses at least `min_span_km` (20 km) of the strait, after trimming the connecting leg off its ends. Transect length is the span across the strait, so a wandering line gets no extra weight; `T.line` groups repeat passes of the same line. To leave transects out (for example short partial lines), list their map numbers in `tr_opts.exclude`; they stay on the map as black dashed lines and are dropped from Jolly-Hampton. It shows a numbered map to check the lines (adjust with `tr_opts`, or set the lines by hand with `tr_opts.windows`). `jolly_hampton` then gives the length-weighted mean of the transect means, with its variance and CV. It also prints a second estimate, the gridded bootstrap from WG-ASAM-2025-15 (`gridded_bootstrap`). That method averages the dives in each 0.2° × 0.1° cell (about 10 km), so areas the glider oversampled don't dominate, then bootstraps the cell means to get the mean and a 95% CI. The per-dive mean is still printed for comparison. **Survey area:** set `stratum_file` to a .csv of the stratum polygon (lon, lat per row; `%` comment lines allowed). `strata/AMLR_South_Bransfield_approx_Reiss2008.csv` is the AMLR South (Bransfield) stratum digitized by eye from Figure 1 of Reiss et al. (2008, ICES J. Mar. Sci. 65:497–508); it is approximate (about 23,900 km²). The default stratum is `strata/Glider_Bransfield_substratum_v01.csv` (about 13,070 km²): a rectangle aligned with the strait whose NW side is the AMLR NW edge, W side the NW–SE line through the Deception Island station, and E and S sides the 99.5th percentiles of the 2018–2024 survey dives. It is fixed for all seasons; the rule is in the file header. Its area is calculated with `polygon_area_m2` and used for biomass, so the number is traceable and the same every season. If no file is given, the fixed `survey_area_m2` is used, with a warning. The script also reports coverage, which is a check and is not used in the biomass: dives inside the stratum, the area of the sampled grid cells, and the area of the transect hull, each as a share of the stratum. Figure 8 maps all three. It stops if the CF units don't match `acoustic_units`.
7. **`BOOSTRP_SPATIAL_GLIDER_ESTIMATES.m`.** Means per 0.2° × 0.1° grid node, used by `gridded_bootstrap`.

## Folders

- `third_party/`: colorcet, nearestpoint, nearxy, binit. Each keeps its original licence and author.
- `archive/`: the scripts this pipeline replaced (including the old `run`-style load/merge scripts), kept for reference. They are not on the path.

## Quality check

`glider_qc(acoustics_nc, opts)` replaces `Glider_QC.m` (now in `archive/`). It reads the `-acoustics.nc` file and lists suspect Sv cells for checking in Echoview. It removes nothing: exclude bad data in the EV file with Bad Data regions and re-run the merge. There are three checks:

- **bottom**: the deepest valid bins of each dive are flagged when they are more than 10 dB above the bins just above them. esdglider gives no seabed depth, so the end of each dive is used instead.
- **surface**: in the top 50 m, a run of cells more than 10 dB above that depth's deployment median, starting at the shallowest valid bin and joined to the surface, which is how bubble plumes look. Each cell is labeled `krill?` (inside the krill window) or `bubbles?` (outside). The window defaults to `krill_db_window` for the two frequencies; for the Nortek it stays unlabeled until the 120 − 70 kHz placeholder is filled in.
- **high**: any other cell above the 99th percentile of its depth bin.

It prints counts, plots an echogram with the flags for each frequency, and writes the list with `opts.out_csv`. All thresholds are options.

## Changes from the 2023–2025 scripts (12/2026)

- **Speed.** Binning and profile averaging are vectorized (`accumarray` and a sparse indicator matrix). On a synthetic test they gave identical ABC to `eview_2_matlab` + the profile loop and ran about 500× faster. The old readme quotes about 8 hours for a 90-day deployment.
- **Sv.** Sv is averaged in the linear domain, with -999 treated as zero backscatter. Previously, dB values were averaged, and -999 values were mixed with real Sv inside a bin.
- **Gap limit.** An Echoview interval is assigned to a dive only if a dive sample lies within `max_gap_s` (60 s by default). Previously any interval, including ones during climbs or at the surface, went to the nearest dive. Set `max_gap_s = Inf` for the old behavior.
- **Profile matching.** Glider grid variables are matched by exact profile number, not by nearest time. The NetCDF writer matches by exact profile number and by depth-bin midpoint.
- **Bottom check.** It is set by depth (400 m). The old check used row 400, which doesn't exist on a 5 m grid, so it never ran.
- **NetCDF output.** Written to a copy of the grid file. Previously the original was modified, the copy step never ran, and the 120 kHz ping count used the 70 kHz profile index.
- **File order.** Echoview rows are sorted by time, so results no longer depend on file-name order.
