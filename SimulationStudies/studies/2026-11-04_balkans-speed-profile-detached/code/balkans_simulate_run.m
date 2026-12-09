function result = balkans_simulate_run(studyFolder,cfg,row,duration,stage)
%BALKANS_SIMULATE_RUN Execute one isolated case and return scalar metadata.
% RESULT = balkans_simulate_run(FOLDER,CFG,ROW,DURATION,STAGE) initializes
% a private saved baseline in a process worker. DURATION is simulated
% seconds (1.3 validation; 200 full watchdog). A fixed-size observer retains
% only final scalar metrics in RAM; no signal logs, figures or MAT results
% are saved. Every case starts from fresh data. The original project is
% never loaded, edited or saved.
% Example: called through parfeval by balkans_run_stage.
codeFolder = fullfile(studyFolder,'code');
root = fullfile(studyFolder,'.work',stage,sprintf('R%03d',row.RunNumber),'project');
assert(~isfolder(root),'Balkans:ExistingRun','Refusing to reuse a run folder.');
mkdir(root);
cleanup = onCleanup(@()cleanRun(root,codeFolder,studyFolder));
result = struct('RunNumber',row.RunNumber,'StopCondition',"",'LapTime_s',NaN, ...
    'actualStop_s',NaN,'completedLap',false,'progress_m',NaN,'error',"");
result.parameters = table2struct(row);
result.pid = matlabProcessID;
try
    unzip(fullfile(studyFolder,'baseline.zip'),root);
    baseline = readtable(fullfile(studyFolder,'baseline_files.csv'),'TextType','string');
    for j = 1:height(baseline)
        assert(strcmpi(file_sha256(fullfile(root,baseline.Path(j))),baseline.SHA256(j)), ...
            'Balkans:Baseline','Baseline mismatch: %s',baseline.Path(j));
    end
    % Fix a renamed mask argument in this COPY only, including startup calls.
    % Saved Check has start_check_end_lap; the maneuver script uses the old name.
    configFile = fullfile(root,'Scripts_Data','Configure_Event','sm_car_config_maneuver.m');
    text = fileread(configFile);
    assert(contains(text,'''start_check_time_end_lap'''));
    writeText(configFile,strrep(text,'''start_check_time_end_lap''','''start_check_end_lap'''));
    % Remove only the three plotting sections from the COPY's CRG function.
    % Its geometry, curvature/speed equations and requested-output branch remain.
    profileFile = fullfile(root,'Libraries','Event','Tools','CRG_Tools','sm_car_trajectory_calc.m');
    text = balkans_trajectory_without_plots(fileread(profileFile));
    writeText(profileFile,text);
    cd(root);
    set(groot,'defaultFigureVisible','off');
    Simulink.fileGenControl('set','CacheFolder',fullfile(root,'work','cache'), ...
        'CodeGenFolder',fullfile(root,'work','codegen'),'createDir',true);
    openProject(fullfile(root,'SSVT_FSAE.prj'));
    addpath(codeFolder,'-begin');
    load_system(cfg.model);
    for name = {'sm_car','sm_car_config_maneuver','sm_car_trajectory_calc'}
        dependency = char(java.io.File(which(name{1})).getCanonicalPath());
        assert(startsWith(lower(dependency),lower([root filesep])), ...
            'Balkans:Isolation','Dependency resolves outside the copied baseline: %s',name{1});
    end
    % Recompute the profile with the project's exact equations, in memory.
    coeff = cfg.fixed;
    for name = cfg.parameterNames, coeff.(name) = row.(name); end
    trajectory = sm_car_trajectory_calc('CRG_Balkans_f',coeff);
    assert(all(isfinite(trajectory.vx.Value)) && all(diff(trajectory.xTrajectory.Value)>0));
    % Geometry must match the same fixed-coefficient baseline on every run.
    referenceCoeff = cfg.fixed;
    for name = cfg.parameterNames, referenceCoeff.(name) = cfg.baseline.(name); end
    reference = sm_car_trajectory_calc('CRG_Balkans_f',referenceCoeff);
    for field = ["x","y","z","aYaw","xTrajectory"]
        assert(isequaln(trajectory.(field),reference.(field)), ...
            'Balkans:Geometry','A speed-only candidate changed geometry: %s',field);
    end
    assert(isempty(findall(groot,'Type','figure')),'Balkans:Plots','Unexpected figure creation.');
    database = evalin('base','MDatabase');
    database.CRG_Balkans_F.FSAE_Achilles.Trajectory = trajectory;
    assignin('base','MDatabase',database);
    % Complete saved Balkans hyperlink, in its original order.
    Vehicle = evalin('base','Vehicle');
    Vehicle.Chassis.Tire.class.Value = 'MFMbody';
    assignin('base','Vehicle',Vehicle);
    sm_car_config_maneuver('sm_car','CRG Balkans');

    % Preserve the native one-lap comparison. A startup boundary crossing can
    % advance the counter to 1; the next crossing completes the physical lap.
    % Distance evidence below independently rejects a spurious completion.
    check = [cfg.model '/Check'];
    set_param(check,'Final_lap','1','start_check_end_lap','10000');
    set_param([check '/Less Than6'],'Operator','>');
    % All non-finish safety thresholds/gates stay at native scenario settings.
    safetyParameters = {'stop_speed','start_check_time','max_speed','start_check_time_max_speed', ...
        'lat_dev_threshold','start_check_time_ld','Time_Lap_Final','max_dist_threshold','start_check_time_max_dist'};
    for j=1:numel(safetyParameters)
        result.stopSettings.(safetyParameters{j}) = get_param(check,safetyParameters{j});
    end

    % Remove all bus/scope/history logging in the isolated model.
    ports = find_system(cfg.model,'FindAll','on','LookUnderMasks','all', ...
        'FollowLinks','on','Type','port','DataLogging','on');
    if ~isempty(ports), set_param(ports,'DataLogging','off'); end
    scopes = find_system(cfg.model,'LookUnderMasks','all','FollowLinks','on','BlockType','Scope');
    for j=1:numel(scopes), set_param(scopes{j},'Commented','on'); end
    toFiles = find_system(cfg.model,'LookUnderMasks','all','FollowLinks','on','BlockType','ToFile');
    toWorkspace = find_system(cfg.model,'LookUnderMasks','all','FollowLinks','on','BlockType','ToWorkspace');
    for block = [toFiles(:);toWorkspace(:)]'
        set_param(block{1},'Commented','on');
    end
    % Actual gated stop requests: no inferred thresholds or guessed cause.
    labels = ["low speed","lateral deviation","lap-wrap finish","maximum speed", ...
        "maximum distance","battery SOC","final lap reached","excessive roll"];
    balkans_install_observer(check,trajectory.xTrajectory.Value(end));
    assignin('base','balkansLastObservation',[]);
    set_param(cfg.model,'SignalLogging','off','SaveOutput','off','SaveTime','off', ...
        'SaveState','off','SaveFinalState','off','LoggingToFile','off');
    in = Simulink.SimulationInput(cfg.model);
    in = in.setModelParameter('StartTime','0','StopTime',num2str(duration,17), ...
        'ReturnWorkspaceOutputs','on','SignalLogging','off', ...
        'LoggingToFile','off','SaveTime','off','SaveOutput','off','SaveState','off','SaveFinalState','off', ...
        'SimscapeLogType','none','SimscapeLogSimulationStatistics','off', ...
        'SimMechanicsOpenEditorOnUpdate','off');
    assignin('base','balkansExpectedTrajectory',trajectory);
    assignin('base','balkansEffectiveInputs',[]);
    callback = string(get_param(cfg.model,'InitFcn')) + newline + "balkans_check_inputs();";
    in = in.setModelParameter('InitFcn',char(callback));
    out = sim(in);
    assert(isempty(out.ErrorMessage),'Balkans:Simulation','%s',out.ErrorMessage);
    result.effective = evalin('base','balkansEffectiveInputs');
    assert(isstruct(result.effective) && result.effective.inputCheckPassed);
    info = out.SimulationMetadata.ExecutionInfo;
    result.stopEvent = string(info.StopEvent);
    result.actualStop_s = info.StopEventTime;
    result.elapsed_s = out.SimulationMetadata.TimingInfo.TotalElapsedWallTime;
    result.warningCount = numel(info.WarningDiagnostics);
    packet = evalin('base','balkansLastObservation');
    assert(isstruct(packet) && packet.initialized,'Balkans:Observer','No final observation returned.');
    assert(isempty(out.who),'Balkans:Output','Unexpected stored simulation outputs.');
    flags = packet.stopFlags;
    result.stopFlags = flags;
    L = trajectory.xTrajectory.Value(end);
    result.progress_m = packet.progress_m;
    result.trackLength_m = L;
    result.initialDistance_m = packet.initialDistance_m;
    result.initialLapCounter = packet.initialLapCounter;
    result.finalLapCounter = packet.finalLapCounter;
    result.minimumLapCounter = packet.minimumLapCounter;
    result.maximumLapCounter = packet.maximumLapCounter;
    result.finalDistance_m = packet.finalDistance_m;
    result.finalObservationTime_s = packet.finalTime_s;
    result.observerCalls = packet.observerCalls;
    result.storedSignalSamples = 0;
    tolerance_m = max(2,coeff.vmax*0.15); % One 0.1 s driver update plus initialization allowance.
    result.completedLap = result.stopEvent == "ModelStop" && flags(7) && ...
        ~any(flags([1:6,8])) && result.finalLapCounter == 2 && ...
        result.progress_m >= L-tolerance_m && result.progress_m <= L+tolerance_m;
    if any(flags)
        result.StopCondition = strjoin(labels(flags),"; ");
    else
        result.StopCondition = result.stopEvent;
    end
    if result.completedLap, result.LapTime_s = result.actualStop_s; end
    if flags(7) && ~result.completedLap && ~any(flags([1:6,8]))
        error('Balkans:LapEvidence','Final-lap flag did not verify exactly one full lap (progress %.3f/%.3f m, count %.3f).', ...
            result.progress_m,L,result.finalLapCounter);
    end
    if strcmp(stage,'validation')
        assert(result.stopEvent=="ReachedStopTime" && abs(result.actualStop_s-duration)<1e-6, ...
            'Balkans:Validation','Short validation stopped unexpectedly.');
        assert(~any(flags) && result.minimumLapCounter>=0 && result.maximumLapCounter<=1 && ...
            result.progress_m > -tolerance_m && result.progress_m < 0.05*L, ...
            'Balkans:InitialLap','Unexpected initial lap-counter/progress behavior.');
    else
        assert(any(result.stopEvent==["ModelStop","ReachedStopTime"]), ...
            'Balkans:Incomplete','Simulation interrupted or otherwise incomplete.');
    end
    clear out packet in trajectory reference database
catch exception
    result.error = string(getReport(exception,'extended','hyperlinks','off'));
    result.StopCondition = "error: "+string(exception.identifier);
    result.completedLap = false;
    result.LapTime_s = NaN;
end
process = System.Diagnostics.Process.GetCurrentProcess();
process.Refresh();
result.peakPrivateBytes = double(process.PeakPagedMemorySize64);
result.peakWorkingSetBytes = double(process.PeakWorkingSet64);
process.Dispose();
end

function cleanRun(root,codeFolder,studyFolder)
%CLEANRUN Close only this worker's copied project and remove its own folder.
canonical = char(java.io.File(root).getCanonicalPath());
workRoot = char(java.io.File(fullfile(studyFolder,'.work')).getCanonicalPath());
assert(startsWith(lower(canonical),lower([workRoot filesep])));
project = matlab.project.currentProject;
if ~isempty(project)
    projectRoot = char(java.io.File(project.RootFolder).getCanonicalPath());
    assert(strcmpi(projectRoot,canonical),'Balkans:Cleanup','Refusing to close an unrelated project.');
    bdclose('all');
    close(project);
else
    bdclose('all'); % Worker was freshly created for this study.
end
cd(codeFolder);
if isfolder(root), rmdir(root,'s'); end
end

function writeText(file,text)
%WRITETEXT Change only an already-isolated copy's source file.
fid = fopen(file,'w'); % Binary mode preserves existing Windows CRLF bytes. assert(fid>=0);
cleanup = onCleanup(@()fclose(fid));
fprintf(fid,'%s',text);
end

