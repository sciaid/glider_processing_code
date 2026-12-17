# glider_processing_code
The US Antarctic Marine Living Resources (AMLR) program uses Slocum gliders for fisheries research. There are many steps in processing the data to integrate the multiple sensors with code. This repo is a compilation of code that is used to work with glider acoustic data and ultimately integrate it with the glider sensors. Some of the code is for extracting glider data from NC files created from SOCIB glider_toolbox (https://github.com/socib/glider_toolbox) for use with Echoview software. 
epoch2datenum.m comes from spt (https://github.com/kerfoot/spt). 
colorcet.m comes from (https://www.peterkovesi.com/matlabfns/).
binit.m comes from (https://www.nowacki.org/codes.html).
AZFP Matlab 1.3 is code from ASL Environmental Sciences (https://aslenv.com/).

# Disclaimer
This repository is a scientific product and is not official communication of the National Oceanic and Atmospheric Administration, or the United States Department of Commerce. All NOAA GitHub project code is provided on an ‘as is’ basis and the user assumes responsibility for its use. Any claims against the Department of Commerce or Department of Commerce bureaus stemming from the use of this GitHub project will be governed by all applicable Federal law. Any reference to specific commercial products, processes, or services by service mark, trademark, manufacturer, or otherwise, does not constitute or imply their endorsement, recommendation or favoring by the Department of Commerce. The Department of Commerce seal and logo, or the seal and logo of a DOC bureau, shall not be used in any manner to imply endorsement of any commercial product or activity by DOC or the United States Government.

## SDWBA conversion factors
The SDWBA target strength and conversion factor code (CCAMLR SG-ASAM steps 4–10) moved to its own repository, [krill-sdwba-conversion-factors](https://github.com/sciaid/krill-sdwba-conversion-factors), in December 2026. It was removed from this repository's history to keep clones small (from about 770 MB to about 2 MB). The original folder is still in [SWFSC/glider_processing_code](https://github.com/SWFSC/glider_processing_code/tree/458e059/SDWBA_conversion_factors).
