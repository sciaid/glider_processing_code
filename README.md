# glider_processing_code
The US Antarctic Marine Living Resources (AMLR) program uses Slocum gliders for fisheries research. There are many steps in processing the data to integrate the multiple sensors with code. This repo is a compilation of code that is used to work with glider acoustic data and ultimately integrate it with the glider sensors. Some of the code is for extracting glider data from NC files created from SOCIB glider_toolbox (https://github.com/socib/glider_toolbox) for use with Echoview software. 
epoch2datenum.m comes from spt (https://github.com/kerfoot/spt). 
colorcet.m comes from (https://www.peterkovesi.com/matlabfns/).
binit.m comes from (https://www.nowacki.org/codes.html).
AZFP Matlab 1.3 is code from ASL Environmental Sciences (https://aslenv.com/).

# Disclaimer
This repository is a scientific product and is not official communication of the National Oceanic and Atmospheric Administration, or the United States Department of Commerce. All NOAA GitHub project code is provided on an ‘as is’ basis and the user assumes responsibility for its use. Any claims against the Department of Commerce or Department of Commerce bureaus stemming from the use of this GitHub project will be governed by all applicable Federal law. Any reference to specific commercial products, processes, or services by service mark, trademark, manufacturer, or otherwise, does not constitute or imply their endorsement, recommendation or favoring by the Department of Commerce. The Department of Commerce seal and logo, or the seal and logo of a DOC bureau, shall not be used in any manner to imply endorsement of any commercial product or activity by DOC or the United States Government.

## SDWBA conversion factors
`conversion_factors/` has everything needed to turn a krill length-frequency distribution into conversion factors for the biomass step: `calculate_cf_glider.m` and the SDWBA TS-by-length table it uses (see its README). The code that built that TS table (CCAMLR SG-ASAM steps 4–10) moved to its own repository, [krill-sdwba-conversion-factors](https://github.com/sciaid/krill-sdwba-conversion-factors), in December 2026. It was removed from this repository's history to keep clones small (from about 770 MB to about 2 MB). The original folder is still in [SWFSC/glider_processing_code](https://github.com/SWFSC/glider_processing_code/tree/458e059/SDWBA_conversion_factors).

## Deployment sound speed and absorption
`seaabsspeed_nc.m` reads the glider science time series (`<deployment>-delayed-sci.nc`) and gives the deployment sound speed, absorption per frequency and, if asked, the beam angle adjusted for sound speed, for building a deployment .ecs from a tank .ecs. Give the deployment's `02_calibration` folder as the 7th input and it saves everything it used and calculated as `<deployment>_<instrument><serial>_env_v<NN>.csv`, taking the next free version number. Run it with no inputs and it asks for the file, the dates and where to save.

## Transducer depth lines
`write_sounder_depth_evl.m` reads the esdglider depth line (`<deployment>.depth.evl`, at the glider's pressure sensor) and writes a copy at each transducer's depth on a dive: `<deployment>_AZFP.depth.evl` (+0.58 m) and `<deployment>_SIG.depth.evl` (+1.05 m). Import each as DEPTH in that sounder's EV file, and keep the Z - vertical offset in Echoview at 0 so the offset is not counted twice. The measured distances are at the top of the function.

## Nortek telemetry
`f_COMBINE_NORTEK_COMPACT_TELEMETRY_DATA.m` joins the Nortek echosounder telemetry (.ad2 converted to .mat in MIDAS) into one struct and applies the calibration offset in dB (Sv = BS + offset; one value or [70 kHz, 120 kHz], default −74 dB). The 70 and 120 kHz channels are found from the frequencies stored in the files. `ad2_figure.m` plots the 70 and 120 kHz echograms against time and depth from that struct. `Matfolder_to_struct.m` loads Config and Data from every .mat file in a folder into one struct array for browsing.

Older SOCIB-era tools (`Echoview_pitch_roll_script.m`, `dive_regions_export.m` with its R script, `seaabsspeed.m`, `calculate_area_of_grid.m`) are not maintained; esdglider and `seaabsspeed_nc.m` replace them. `archive/` holds code no longer used (see its README).
