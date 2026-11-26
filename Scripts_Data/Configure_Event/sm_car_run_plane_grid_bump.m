function sm_car_run_plane_grid_bump(modelName)
%SM_CAR_RUN_PLANE_GRID_BUMP Prompt for the bump position and run the test.
answer = inputdlg('Distance ahead of the starting position along X (m)', ...
    'Plane Grid Bump Test', [1 44], {'15'});
if isempty(answer)
    return
end

distance = str2double(answer{1});
if ~isreal(distance) || ~isfinite(distance) || distance <= 0
    errordlg('Enter a positive distance in metres.', 'Plane Grid Bump Test', 'modal');
    return
end

init = evalin('base', 'Init');
bumpStart = init.Chassis.sChassis.Value(1) + distance;
try
    in = sm_car_config_plane_grid_bump(modelName, BumpStart=bumpStart);
catch exception
    if strcmp(exception.identifier, 'sm_car:PlaneGridBumpOutsidePad')
        errordlg(exception.message, 'Plane Grid Bump Test', 'modal');
        return
    end
    rethrow(exception)
end

out = sim(in);
assignin('base', 'out', out);
end
