function in = sm_car_config_plane_grid_bump(modelName, options)
%SM_CAR_CONFIG_PLANE_GRID_BUMP Configure a Plane Grid run with a physical bump.
%   IN = SM_CAR_CONFIG_PLANE_GRID_BUMP(MODELNAME) uses the currently selected
%   maneuver with MFMbody and Weighted Penetration. Pass IN to SIM to run.
%
%   Select the maneuver first. This sequence runs the acceleration preset.
%       sm_car_config_maneuver('sm_car', 'WOT Braking')
%       in = sm_car_config_plane_grid_bump('sm_car', BumpStart=8);
%       out = sim(in);
%
%   For a constant-steering run, select 'Turn' and place the bump where
%   the wheels cross it during the steering hold.
%   BumpStart is the world X coordinate of the uphill ramp. BumpHeight,
%   RampLength (each ramp) and TopLength are in metres. A BumpHeight of zero
%   gives a flat control run with the same tire model and grid.
%   Use SM_CAR_PLOT_DATA(OUT) to read the logged results.

arguments
    modelName (1,1) string
    options.BumpStart (1,1) {mustBeNumeric,mustBeReal,mustBeFinite} = 20
    options.BumpHeight (1,1) {mustBeNumeric,mustBeReal,mustBeFinite,mustBeNonnegative} = 0.05
    options.RampLength (1,1) {mustBeNumeric,mustBeReal,mustBeFinite,mustBePositive} = 0.05
    options.TopLength (1,1) {mustBeNumeric,mustBeReal,mustBeFinite,mustBeNonnegative} = 0.10
end

vehicle = evalin('base', 'Vehicle');
scene = evalin('base', 'Scene');
plane = scene.Plane_Grid.Plane;
xBounds = plane.x + [-1 1] * plane.l / 2;
yBounds = plane.y + [-1 1] * plane.w / 2;
rampStart = double(options.BumpStart);
rampLength = double(options.RampLength);
crestStart = rampStart + rampLength;
crestEnd = crestStart + double(options.TopLength);
rampEnd = crestEnd + rampLength;
if rampStart <= xBounds(1) || rampEnd >= xBounds(2)
    error('sm_car:PlaneGridBumpOutsidePad', ...
        'The bump must fit inside the Plane Grid X limits [%g, %g] m.', xBounds);
end

% Keep the breakpoints exact. The transverse bump has uniform height in Y.
xg = unique([xBounds, rampStart, crestStart, crestEnd, rampEnd]);
yg = [yBounds(1), plane.y, yBounds(2)];
zProfile = max(0, min([ones(numel(xg),1), (xg(:) - rampStart) / rampLength, ...
    (rampEnd - xg(:)) / rampLength], [], 2)) * double(options.BumpHeight);
scene.Plane_Grid_Bump.gsd = struct('xg', xg, 'yg', yg, ...
    'z_heights', repmat(zProfile, 1, numel(yg)) + plane.z);

vehicle.Chassis.Tire.class.Value = 'MFMbody';
% The existing road mask maps this key to Scene.Plane_Grid_Bump.gsd.
vehicle.Chassis.Tire.roadFile.Value = 'Plane_Grid_Bump.stl';
vehicle = sm_car_vehcfg_checkConfig(vehicle);

in = Simulink.SimulationInput(modelName);
in = in.setVariable('Vehicle', vehicle).setVariable('Scene', scene);
in = in.setBlockParameter(modelName + "/World", 'popup_scene', 'Plane Grid');
in = in.setBlockParameter(modelName + "/Road/Road Surface Height", ...
    'LabelModeActiveChoice', 'None');

% Resolve the four Achilles tire instances, including the inactive MFMbody choices.
tireBlocks = find_system(modelName + "/Vehicle", 'LookUnderMasks', 'all', ...
    'FollowLinks', 'on', 'MatchFilter', @Simulink.match.allVariants, ...
    'Regexp', 'on', 'Name', '^Magic Formula Tire\s+Force and Torque$');
if numel(tireBlocks) ~= 4
    error('sm_car:PlaneGridBumpTireInstances', ...
        'Expected four Achilles MFMbody contact blocks and found %d.', numel(tireBlocks));
end
for tireBlock = string(tireBlocks(:)).'
    in = in.setBlockParameter(tireBlock, 'ContactFrameMethod', 'WeightedPenetration');
    tire = string(get_param(tireBlock, 'Parent'));
    gridBlock = tire + "/Road Surface/Grid Surface/Grid Surface";
    % Supply the grid before the linked road masks initialize on a fresh load.
    in = in.setBlockParameter(gridBlock, 'XGridVector', 'Scene.Plane_Grid_Bump.gsd.xg');
    in = in.setBlockParameter(gridBlock, 'YGridVector', 'Scene.Plane_Grid_Bump.gsd.yg');
    in = in.setBlockParameter(gridBlock, 'ZHeights', 'Scene.Plane_Grid_Bump.gsd.z_heights');
end
% Draw a single copy of the surface shared by all four contact blocks.
firstTire = string(get_param(string(tireBlocks(1)), 'Parent'));
gridBlock = firstTire + "/Road Surface/Grid Surface/Grid Surface";
in = in.setBlockParameter(gridBlock, 'GraphicType', 'FromGeometry');
% The typed root outport describes MFEval. Record the existing vehicle,
% driver and road bus signals directly for this MFMbody test.
in = in.setBlockParameter(modelName + "/Rate Transition", 'Commented', 'on');
in = in.setModelParameter('SaveOutput', 'off', 'SignalLogging', 'on', ...
    'SignalLoggingName', 'logsout_sm_car');

% The standard maximum step can skip the short bump entirely.
if strcmp(get_param(modelName, 'SolverType'), 'Variable-step')
    configuredStep = str2double(get_param(modelName, 'MaxStep'));
    bumpMaxStep = min(0.001, configuredStep);
    in = in.setModelParameter('MaxStep', num2str(bumpMaxStep));
end
end
