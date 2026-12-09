function balkans_observer_sfun(block)
%BALKANS_OBSERVER_SFUN Keep only a fixed-size stop/distance status packet.
% Level-2 MATLAB sink used only in the temporary Check subsystem.
% Input: eight gated stop requests, reference distance, lap counter.
% Parameter: track length (m). No output ports, files or signal histories.
% Major-step distance increments are accumulated; Terminate returns scalars
% to the worker base workspace as balkansLastObservation.
block.NumDialogPrms = 1;
block.NumInputPorts = 1;
block.NumOutputPorts = 0;
block.SetPreCompInpPortInfoToDynamic;
block.InputPort(1).Dimensions = 10;
block.InputPort(1).DatatypeID = 0;
block.InputPort(1).Complexity = 'Real';
block.InputPort(1).DirectFeedthrough = true;
block.InputPort(1).SamplingMode = 'Sample';
block.SampleTimes = [0,0];
block.SimStateCompliance = 'HasNoSimState';
block.SetAccelRunOnTLC(false);
block.RegBlockMethod('PostPropagationSetup',@allocate);
block.RegBlockMethod('InitializeConditions',@initialize);
block.RegBlockMethod('Outputs',@observe);
block.RegBlockMethod('Terminate',@finish);
end

function allocate(block)
%ALLOCATE Twenty doubles: bounded workspace, independent of run duration.
block.NumDworks = 1;
block.Dwork(1).Name = 'Snapshot';
block.Dwork(1).Dimensions = 20;
block.Dwork(1).DatatypeID = 0;
block.Dwork(1).Complexity = 'Real';
block.Dwork(1).UsedAsDiscState = false;
end

function initialize(block)
%INITIALIZE Start a fresh status packet for every simulation.
block.Dwork(1).Data = zeros(20,1);
end

function observe(block)
%OBSERVE Ignore solver minor-step trials; observe accepted major steps.
if block.IsMajorTimeStep, updateSnapshot(block); end
end

function updateSnapshot(block)
%UPDATESNAPSHOT Accumulate wrapped reference distance without a time series.
u = double(block.InputPort(1).Data(:));
assert(all(isfinite(u)),'Balkans:Observer','Nonfinite observer input.');
s = block.Dwork(1).Data;
if s(18)==0
    s(10) = u(9);
    s(12) = u(10);
    s(14) = u(10);
    s(15) = u(10);
    s(18) = 1;
else
    delta = u(9)-s(9);
    L = block.DialogPrm(1).Data;
    if delta < -L/2, delta = delta+L; end
    if delta > L/2, delta = delta-L; end
    s(11) = s(11)+delta;
end
s(1:8) = double(logical(s(1:8)) | (u(1:8)~=0));
s(9) = u(9);
s(13) = u(10);
s(14) = min(s(14),u(10));
s(15) = max(s(15),u(10));
s(16) = block.CurrentTime;
s(19) = s(19)+1;
block.Dwork(1).Data = s;
end

function finish(block)
%FINISH Return only the final scalar metrics, not logged simulation outputs.
updateSnapshot(block);
s = block.Dwork(1).Data;
packet.stopFlags = logical(s(1:8))';
packet.initialDistance_m = s(10);
packet.finalDistance_m = s(9);
packet.progress_m = s(11);
packet.initialLapCounter = s(12);
packet.finalLapCounter = s(13);
packet.minimumLapCounter = s(14);
packet.maximumLapCounter = s(15);
packet.finalTime_s = s(16);
packet.observerCalls = s(19);
packet.initialized = s(18)~=0;
assignin('base','balkansLastObservation',packet);
end
