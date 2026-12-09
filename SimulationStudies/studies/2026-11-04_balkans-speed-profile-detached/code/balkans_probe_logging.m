function balkans_probe_logging()
%BALKANS_PROBE_LOGGING Exercise only the status sink on a tiny 0.2 s model.
% Runner test only; no vehicle, project startup, saved outputs or signal logs.
name = 'balkans_logging_probe';
assert(~bdIsLoaded(name));
new_system(name);
cleanup = onCleanup(@()bdclose(name));
add_block('simulink/Sources/Constant',[name '/Flags'],'Value','zeros(8,1)');
add_block('simulink/Sources/Ramp',[name '/Distance'],'slope','1','start','0','InitialOutput','0');
add_block('simulink/Sources/Constant',[name '/Lap'],'Value','1');
add_block('simulink/Signal Routing/Mux',[name '/Mux'],'Inputs','3');
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[name '/Observer'], ...
    'FunctionName','balkans_observer_sfun','Parameters','836');
add_line(name,'Flags/1','Mux/1');
add_line(name,'Distance/1','Mux/2');
add_line(name,'Lap/1','Mux/3');
add_line(name,'Mux/1','Observer/1');
for setting = ["SignalLogging","SaveOutput","SaveTime","SaveState","SaveFinalState","LoggingToFile"]
    fprintf('%s before=%s\n',setting,string(get_param(name,char(setting))));
    set_param(name,char(setting),'off');
    assert(strcmp(get_param(name,char(setting)),'off'));
end
set_param(name,'SimulationMode','accelerator','ReturnWorkspaceOutputs','on','StopTime','0.2');
assignin('base','balkansLastObservation',[]);
out = sim(name);
packet = evalin('base','balkansLastObservation');
fprintf('Stored output names: %s\n',jsonencode(out.who));
fprintf('Observer packet: %s\n',jsonencode(packet));
assert(isstruct(packet) && packet.initialized && abs(packet.progress_m-0.2)<1e-6);
assert(isempty(out.who));
fprintf('Logging-off runner probe passed.\n');
end
