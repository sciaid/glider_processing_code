function [outdata]=BOOSTRP_SPATIAL_GLIDER_ESTIMATES(lats, lons, int_abc_in, yes_no, llgrid, ltgrid)
% outdata = [grid_lon grid_lat mean var n], one row per occupied grid node.
% Optional llgrid, ltgrid: longitude and latitude grid nodes
% (default -62:0.2:-56.8 and -64:0.1:-62).
% 12/2026: profiles are snapped to the nearest node per axis in one step
% (same result as the nearxy loop), profiles outside the grid are dropped
% instead of being piled onto edge nodes, and the group statistics are
% computed with accumarray (NaN integrated values are ignored).

% This function recodes glider acoustic data from a deployment into binned
% data on a foixed but user definable size spatial grid. 
% The goal is to generate a smoothed glider deployment where over sampling
% in regions where the glider was stuck, or resampled when areas were
% sampled more than once could provide a bias in the data set.

% The output of this can be used as necessary for example by bootstrapping
% to generate a biomass density estimate that breaks up the spatial
% autocorrelation. 

% Inputs are the latitudes and longitude of each profile as well as the
% integrated ABCs for each profile. yes_no= 1 = print; 0 = no print

% Load the data of the gridded acoustic abc data that is in profiles

% Requires M_Map for mapping https://www.eoas.ubc.ca/~rich/map.html
% C Reiss 06/06/2024
%%%%%%%%%%%%
%
% Select the file that you wish to open
%

%lats_gliders=amlr04.data.glider_latitude;
%lons_gliders=amlr04.data.glider_longitude;
%int_abc=int_abc_04;

lats_gliders=lats;
lons_gliders=lons;
int_abc=int_abc_in;

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%  Generate a grid of useful size
%  Here that is 0.1 degrees
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%


%Convert the groups where there are data back to numbers

if nargin < 5 || isempty(llgrid), llgrid = -62.0:0.2:-56.8; end
if nargin < 6 || isempty(ltgrid), ltgrid = -64:0.1:-62; end

[xigrid,yigrid] = meshgrid(llgrid,ltgrid);

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Here is a figure of the grid on a map
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% figure(2)
% m_proj('lambert','longitudes',[-63. -56.5],'latitudes',[-64 -61.5])
% m_grid('box','on','xtick',8)
% m_etopo2('contour',[-100: -500 : -3000],'edgecolor',[.7 .7 .7]);
% %m_etopo2('contourf',[-100: -200 : -6000],'edgecolor','none');
% 
% m_gshhs_h('patch',[.7 .7 .7],'edgecolor','k')
% colorcet('L6')
% brighten(0.5)
% 
% 
% m_plot(xigrid(:),yigrid(:),'.r')
% % m_scatter(lons_gliders,lats_gliders,5,10*gliders_wk)
% m_plot(lons_gliders,lats_gliders,'*b')


%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
%  Now get the lats and the lons of each dive within
%  area defined by the grid above, and make sure that
%  data outside the bounds is removed.. perhaps using
%  tolerance to get rid of last few data points
% (here I havent removed the last few data yet)
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

% Snap each profile to the nearest grid node (per axis = nearest node on a
% rectilinear grid). Profiles more than half a cell outside the grid are dropped.
dlon = llgrid(2) - llgrid(1);
dlat = ltgrid(2) - ltgrid(1);
ix = round((lons_gliders(:) - llgrid(1)) / dlon) + 1;
iy = round((lats_gliders(:) - ltgrid(1)) / dlat) + 1;
v = int_abc(:);
ok = ix >= 1 & ix <= numel(llgrid) & iy >= 1 & iy <= numel(ltgrid) & ~isnan(v);
fprintf('[BOOSTRP] %d profiles used, %d outside the grid or NaN dropped.\n', sum(ok), sum(~ok));

node = sub2ind([numel(ltgrid) numel(llgrid)], iy(ok), ix(ok));
[unode, ~, g] = unique(node);
n  = accumarray(g, 1);
s1 = accumarray(g, v(ok));
mfish = s1 ./ n;
vfish = accumarray(g, v(ok), [], @var);      % sample variance, as grpstats
vfish(n < 2) = NaN;
[r, c] = ind2sub([numel(ltgrid) numel(llgrid)], unode);
grid_pntsglider = [llgrid(c)' ltgrid(r)'];

outdata = [grid_pntsglider mfish vfish n];

if yes_no == 1;

    %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%
% Here is a figure of the grid on a map
%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
figure()
m_proj('lambert','longitudes',[-63. -56.5],'latitudes',[-64 -61.5])
m_grid('box','on','xtick',8)
m_etopo2('contour',[-100: -500 : -3000],'edgecolor',[.7 .7 .7]);
%m_etopo2('contourf',[-100: -200 : -6000],'edgecolor','none');

m_gshhs_h('patch',[.7 .7 .7],'edgecolor','k')
colorcet('L6')
brighten(0.5)


m_plot(xigrid(:),yigrid(:),'.r')
m_plot(lons_gliders,lats_gliders,'*b')
m_plot(grid_pntsglider(:,1),grid_pntsglider(:,2),'^y')

end

