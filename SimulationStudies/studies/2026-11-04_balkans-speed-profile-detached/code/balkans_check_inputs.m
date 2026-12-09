function effective = balkans_check_inputs()
%BALKANS_CHECK_INPUTS Verify the selected profile after model initialization.
% Called in the isolated worker's InitFcn. Returns small readback metadata.
% Reads expected data in that worker's base workspace; writes no files.
% Example: effective = balkans_check_inputs();
expected = evalin('base','balkansExpectedTrajectory');
actual = evalin('base','Maneuver');
assert(isequaln(actual.Trajectory,expected),'Balkans:Profile','Maneuver trajectory was reset.');
assert(actual.vGain.Value == 0.9 && actual.vMinTarget.Value == 4, ...
    'Balkans:DriverSettings','Native speed gain/fallback changed.');
Vehicle = evalin('base','Vehicle');
assert(strcmp(Vehicle.Chassis.Tire.class.Value,'MFMbody'),'Balkans:Tire','Wrong tire class.');
assert(strcmp(get_param('sm_car/Controller','popup_control'),'Default'), ...
    'Balkans:Controller','Saved Default controller changed.');
assert(strcmp(get_param('sm_car/Driver','popup_driver_type'),'Closed Loop'), ...
    'Balkans:Driver','Expected Closed Loop driver.');
block = 'sm_car/Driver/Closed Loop/Maneuver/vx override/Constant5';
speed = slResolve(get_param(block,'Value'),block);
assert(isequaln(speed,expected.vx.Value),'Balkans:PhysicalProfile','Driver speed constant differs.');
geometry = {'x','y','z','aYaw','xTrajectory'};
for k = 1:numel(geometry)
    field = geometry{k};
    blockName = struct('x','x override/Constant3','y','y override/Constant4', ...
        'z','z override/Constant1','aYaw','Constant8','xTrajectory','Constant6');
    path = ['sm_car/Driver/Closed Loop/Maneuver/' blockName.(field)];
    value = slResolve(get_param(path,'Value'),path);
    assert(isequaln(value,expected.(field).Value),'Balkans:Geometry','Driver geometry differs: %s',field);
end
check = 'sm_car/Check';
assert(strcmp(get_param(check,'Final_lap'),'1') && ...
    strcmp(get_param([check '/Less Than6'],'Operator'),'>'), ...
    'Balkans:LapCount','Final-lap criterion is not one completed lap.');
assert(str2double(get_param(check,'start_check_end_lap')) > 200, ...
    'Balkans:Finish','Competing lap-wrap finish is enabled.');
assert(strcmp(get_param('sm_car','SimscapeLogType'),'none'), ...
    'Balkans:Logging','Simscape logging must be off.');
for setting = ["SignalLogging","SaveOutput","SaveTime","SaveState","SaveFinalState","LoggingToFile"]
    assert(strcmp(get_param('sm_car',char(setting)),'off'),'Balkans:Logging','Must be off: %s',setting);
end
loggedPorts = find_system('sm_car','FindAll','on','LookUnderMasks','all', ...
    'FollowLinks','on','Type','port','DataLogging','on');
% Source markers cannot record when the master SignalLogging switch is off.
% The worker additionally requires an empty SimulationOutput data namespace.
effective.markedLoggingPortCount = numel(loggedPorts);
effective.modelOutputs = 'off';
effective.signalLogging = 'off';
effective.simscapeLogging = 'none';
effective.observerStateDoubles = 20;
effective.speedGain = actual.vGain.Value;
effective.fallbackSpeed_mps = actual.vMinTarget.Value;
effective.tire = Vehicle.Chassis.Tire.class.Value;
effective.controller = get_param('sm_car/Controller','popup_control');
effective.solver = get_param('sm_car','Solver');
effective.simulationMode = get_param('sm_car','SimulationMode');
effective.profileMin_mps = min(speed);
effective.profileMax_mps = max(speed);
effective.finalLaps = 1;
effective.trackLength_m = expected.xTrajectory.Value(end);
effective.inputCheckPassed = true;
assignin('base','balkansEffectiveInputs',effective);
end
