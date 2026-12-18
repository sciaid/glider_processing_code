# conversion_factors

Converts a krill length-frequency distribution (LFD) into SDWBA conversion factors (CF) from ABC (or NASC) to krill areal density (g m⁻²), for the glider frequencies 38, 67.5, 70, 74, 82, 91, 99, 108, 120 and 125 kHz.

```matlab
% one LFD (e.g. Copacabana penguin diet, one season): column 1 length (mm), column 2 counts or proportions
CFS = calculate_cf_glider('Copa_2025_26_LFD.txt', 'ABC', {'Copa'});
save('CF_Copa_2025_26.mat', 'CFS')     % cf_file in Glider_paper_figures_and_maps.m
CF = CFS{CFS.freq == 67.5, 'Copa'};    % one value
```

## Files
- `calculate_cf_glider.m`: CF = Σ p(L)·w(L) / Σ p(L)·σbs(f, L). Here w(L) = 2.236×10⁻³·L^3.314 mg (CCAMLR 2000) and σbs = 10^(TS/10). `units` is `'ABC'` (default) or `'NASC'`, with CF_NASC = CF_ABC / (4π·1852²). It replaces Step10's `calculate_cf_glider.m` and `calculate_cf_glider_NASC.m`, and gives the same numbers.
- `TS_krill_length_values_alt_fin.mat`: SDWBA TS by length, 10–65 mm in 1 mm steps (`krill_ls`), and by frequency (`T_TS`). Sound speed is fixed at 1456 m s⁻¹. The row labelled 67 kHz is used for 67.5 kHz.
- `example_LFD_CCAMLR_clusters.txt`: an example LFD with three CCAMLR clusters (West, EI, South).

The TS table was made with the SDWBA code in [krill-sdwba-conversion-factors](https://github.com/sciaid/krill-sdwba-conversion-factors) (Steps 4–9). Rebuild the table there if the model settings change.

## References
- CCAMLR. 2010. Report of the Fifth Meeting of the Subgroup on Acoustic Survey and Analysis Methods (SG-ASAM-10/9).
- Conti, S.G. and Demer, D.A. 2006. Improved parameterization of the SDWBA for estimating krill target strength. ICES Journal of Marine Science 63: 928–935.

**TS table orientation.** The SDWBA TS values in `TS_krill_length_values_alt_fin.mat` use the same krill orientation distribution as Reiss et al. (2021), N(−20°, 28°) (SC-CAMLR 2010); confirmed by Anthony on 2026-12-18.
