function balkans_install_observer(check,L)
%BALKANS_INSTALL_OBSERVER Add a non-feedback sink to an isolated Check copy.
% CHECK is its block path; L is trajectory length in metres.
% No outputs or logging are enabled. The sink keeps twenty doubles only.
% Example: balkans_install_observer('sm_car/Check',836);
mux = [check '/Balkans Status Mux'];
sink = [check '/Balkans Status Observer'];
add_block('simulink/Signal Routing/Mux',mux,'Inputs','10','Position',[650,20,655,220]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',sink, ...
    'FunctionName','balkans_observer_sfun','Parameters',num2str(L,17), ...
    'Position',[710,80,875,135]);
dest = get_param(mux,'PortHandles');
names = ["Product","Product1","Product2","Product3","Product4","Product5","Product6","Product7"];
for j=1:8
    source = get_param([check '/' char(names(j))],'PortHandles');
    add_line(check,source.Outport(1),dest.Inport(j),'autorouting','on');
end
source = get_param([check '/Bus' newline 'Selector1'],'PortHandles');
add_line(check,source.Outport(2),dest.Inport(9),'autorouting','on');
add_line(check,source.Outport(3),dest.Inport(10),'autorouting','on');
source = get_param(mux,'PortHandles');
dest = get_param(sink,'PortHandles');
add_line(check,source.Outport(1),dest.Inport(1),'autorouting','on');
end
