function balkans_run_stage(studyFolder,stage,approvalNote)
%BALKANS_RUN_STAGE Run one explicitly approved stage in a fresh batch.
% Validation: one 1.3 s changed case on one isolated process worker.
% Full: baseline full-lap pilot first, memory sizing, 32 coarse candidates,
% then up to 14 local refinements. Saves only the three-column CSV and
% compact state, never a SimulationOutput, signal log, plot or transcript.
% Example: rerun_study('validation','user approved short validation').
assert(batchStartupOptionUsed,'Balkans:Batch','Use a separate MATLAB -batch process.');
assert(ispc && any(strcmp(stage,{'validation','full'})) && strlength(string(approvalNote))>0);
assert(isempty(gcp('nocreate')),'Balkans:Pool','Start a fresh process without an existing pool.');
assert(isempty(find_system('Type','block_diagram')),'Balkans:Models','Start without loaded models.');
saved = load(fullfile(studyFolder,'state.mat'));
cfg = saved.cfg; state = saved.state;
assert(isequaln(cfg,balkans_config(fullfile(studyFolder,'study_inputs.json'))), ...
    'Balkans:Changed','JSON changed; prepare and review a new study.');
assert(isequal(state.scope,study_scope(studyFolder)) && strcmp(state.host,computer), ...
    'Balkans:Changed','Code, plan, host or baseline changed; prepare again.');
if strcmp(stage,'validation')
    assert(strcmp(state.status,'prepared'),'Balkans:State','Validation already attempted; prepare a new study.');
else
    assert(state.validationPassed && strcmp(state.status,'validation_passed'), ...
        'Balkans:Validation','Passed short validation and separate full approval are required.');
end
assert(~isempty(ver('parallel')) && license('test','Distrib_Computing_Toolbox'), ...
    'Balkans:Parallel','Parallel Computing Toolbox is unavailable; no silent mode change.');
stageFolder = fullfile(studyFolder,'.work',stage);
stageDirectory = java.io.File(stageFolder);
assert(stageDirectory.mkdirs(),'Balkans:ExistingStage','Refusing to reuse an execution stage.');
pool = []; active = parallel.FevalFuture.empty(0,1); memorySummary = struct();
cleanup = onCleanup(@()cleanStage(studyFolder,stageFolder));
state.status = [stage '_running'];
state.(stage).approval = char(approvalNote);
state.(stage).startedAt = char(datetime('now','TimeZone','Europe/Bucharest'));
state.(stage).workerCount = 1;
saveState();
try
    [pool,pids] = makePool(1);
    if strcmp(stage,'validation')
        % R002 is a changed multi-parameter configuration, same model structure.
        records = collect(cfg.runs(2,:),cfg.validationSeconds);
        state.validationResult = records{1};
        assert(strlength(records{1}.error)==0,'Balkans:ValidationFailed','%s',records{1}.error);
        state.validationPassed = true;
        state.status = 'validation_passed';
        state.validationMemory = memorySummary;
        saveState();
        fprintf('1.3 s validation passed. Review findings before separate full approval.\n');
    else
        % Full-run pilot is a study result, never a full-length validation.
        [~,system] = memory;
        reserveBytes = max(6*2^30,0.20*system.PhysicalMemory.Total);
        assert(system.PhysicalMemory.Available > reserveBytes+2*2^30, ...
            'Balkans:Memory','Insufficient free RAM for even the single pilot.');
        records = collect(cfg.runs(1,:),cfg.stopTime_s);
        pilot = records{1};
        assert(strlength(pilot.error)==0,'Balkans:Pilot','%s',pilot.error);
        [~,system] = memory;
        process = System.Diagnostics.Process.GetProcessById(pids(1));
        process.Refresh(); idleResident = double(process.WorkingSet64); process.Dispose();
        perWorkerBytes = max([2*2^30,1.5*pilot.peakPrivateBytes, ...
            1.5*pilot.peakWorkingSetBytes,1.5*memorySummary.peakWorkerPrivateBytes]);
        memoryCount = floor((system.PhysicalMemory.Available+idleResident-reserveBytes)/perWorkerBytes);
        cluster = parcluster('Processes');
        cpuCount = max(1,floor(feature('numcores')/2));
        workerCount = min([memoryCount,cpuCount,cluster.NumWorkers,height(cfg.runs)-1]);
        % Keep the already-proven single worker when it fits with reserve
        % and 10% peak growth; require the 1.5x budget for extra workers.
        availableForWorkers = system.PhysicalMemory.Available+idleResident-reserveBytes;
        singleWorkerBudget = 1.1*max(pilot.peakPrivateBytes,pilot.peakWorkingSetBytes);
        if workerCount<1 && availableForWorkers>=singleWorkerBudget, workerCount=1; end
        assert(workerCount>=1,'Balkans:Memory','Even the measured single worker cannot fit with reserve.');

        state.memorySizing = struct('pilotRun',1,'pilot',memorySummary, ...
            'reserveBytes',reserveBytes,'perWorkerBudgetBytes',perWorkerBytes, ...
            'availableAfterPilotBytes',system.PhysicalMemory.Available,'singleWorkerBudgetBytes',singleWorkerBudget,'workers',workerCount);
        state.full.workerCount = workerCount;
        saveState();
        fprintf('Pilot measured; selected %d worker(s), %.2f GiB per worker, %.2f GiB reserve.\n', ...
            workerCount,perWorkerBytes/2^30,reserveBytes/2^30);
        if workerCount ~= 1
            delete(pool); pool = [];
            [pool,pids] = makePool(workerCount);
        end
        collect(cfg.runs(2:end,:),cfg.stopTime_s);
        refinement = refinementRows();
        state.refinementRuns = refinement;
        saveState();
        if ~isempty(refinement), collect(refinement,cfg.stopTime_s); end
        completed = find(cellfun(@(r)r.completedLap,state.results));
        state.bestRun = [];
        if ~isempty(completed)
            times = cellfun(@(r)r.LapTime_s,state.results(completed));
            [~,best] = min(times);
            state.bestRun = state.results{completed(best)};
        end
        state.status = 'completed';
        state.full.finishedAt = char(datetime('now','TimeZone','Europe/Bucharest'));
        state.full.totalRuns = numel(state.results);
        saveState();
        tableFile = fullfile(studyFolder,'tables','run_results.csv');
        actual = readtable(tableFile,'TextType','string');
        assert(isequal(actual.Properties.VariableNames,{'RunNumber','StopCondition','LapTime_s'}) && ...
            height(actual)==numel(state.results),'Balkans:Export','CSV verification failed.');
        disp(actual);
    end
catch exception
    state.status = [stage '_failed'];
    state.(stage).error = string(exception.identifier)+": "+string(exception.message);
    saveState();
    rethrow(exception);
end

    function [newPool,workerPids] = makePool(count)
        % Keep even PCT's transient job files inside this study's work folder.
        jobs = fullfile(stageFolder,'jobs');
        if ~isfolder(jobs), mkdir(jobs); end
        cluster = parcluster('Processes');
        cluster.JobStorageLocation = jobs;
        newPool = parpool(cluster,count,'IdleTimeout',Inf);
        codeFolder = fullfile(studyFolder,'code');
        spmd
            addpath(codeFolder,'-begin');
            workerPid = matlabProcessID;
        end
        workerPids = zeros(1,count);
        for j=1:count, workerPids(j) = workerPid{j}; end
    end

    function records = collect(rows,duration)
        % Schedule at most the measured worker count and persist each scalar row.
        records = {};
        memorySummary = struct('minimumFreePhysicalBytes',Inf, ...
            'peakWorkerPrivateBytes',0,'peakWorkerWorkingSetBytes',0,'samples',0);
        next = 1;
        active = parallel.FevalFuture.empty(0,1);
        while next<=height(rows) || ~isempty(active)
            while next<=height(rows) && numel(active)<pool.NumWorkers
                active(end+1) = parfeval(pool,@balkans_simulate_run,1, ...
                    studyFolder,cfg,rows(next,:),duration,stage); %#ok<AGROW>
                next = next+1;
            end
            [~,sys] = memory;
            memorySummary.minimumFreePhysicalBytes = min( ...
                memorySummary.minimumFreePhysicalBytes,sys.PhysicalMemory.Available);
            memorySummary.samples = memorySummary.samples+1;
            for pid = pids
                proc = System.Diagnostics.Process.GetProcessById(pid);
                proc.Refresh();
                memorySummary.peakWorkerPrivateBytes = max(memorySummary.peakWorkerPrivateBytes,double(proc.PeakPagedMemorySize64));
                memorySummary.peakWorkerWorkingSetBytes = max(memorySummary.peakWorkerWorkingSetBytes,double(proc.PeakWorkingSet64));
                proc.Dispose();
            end
            assert(sys.PhysicalMemory.Available > 3*2^30, ...
                'Balkans:LowMemory','Free physical RAM fell below 3 GiB; cancelling the batch.');
            [index,record] = fetchNext(active,1);
            if isempty(index) || index==0, continue; end
            active(index) = [];
            records{end+1} = record; %#ok<AGROW>
            if strcmp(stage,'full')
                state.results{end+1} = record;
                saveState();
                exportTable();
                fprintf('R%03d: %s; lap time %.6g s\n',record.RunNumber,record.StopCondition,record.LapTime_s);
            end
            if strcmp(stage,'validation'), state.validationResult = record; saveState(); end
            assert(strlength(record.error)==0,'Balkans:RunFailed','R%03d: %s',record.RunNumber,record.error);
        end
    end

    function rows = refinementRows()
        % One local +/- step per speed parameter around the best feasible run.
        feasible = find(cellfun(@(r)r.completedLap,state.results));
        rows = cfg.runs([],:);
        if isempty(feasible), return; end
        times = cellfun(@(r)r.LapTime_s,state.results(feasible));
        [~,k] = min(times);
        center = state.results{feasible(k)}.parameters;
        existing = cfg.runs{:,cellstr(cfg.parameterNames)};
        nextNumber = max(cfg.runs.RunNumber)+1;
        for name = cfg.parameterNames
            for direction = [-1,1]
                candidate = center;
                bounds = cfg.bounds.(name);
                candidate.(name) = min(bounds(2),max(bounds(1), ...
                    center.(name)+direction*cfg.refinementStep.(name)));
                if contains(name,'smooth'), candidate.(name) = round(candidate.(name)); end
                values = zeros(1,numel(cfg.parameterNames));
                for j=1:numel(cfg.parameterNames), values(j)=candidate.(cfg.parameterNames(j)); end
                if any(all(abs(existing-values)<1e-10,2)), continue; end
                candidate.RunNumber = nextNumber;
                entry = struct2table(candidate);
                entry = entry(:,cfg.runs.Properties.VariableNames);
                rows = [rows;entry]; %#ok<AGROW>
                existing(end+1,:) = values; %#ok<AGROW>
                nextNumber = nextNumber+1;
            end
        end
    end

    function saveState()
        save(fullfile(studyFolder,'state.mat'),'state','cfg');
    end

    function exportTable()
        folder = fullfile(studyFolder,'tables');
        if ~isfolder(folder), mkdir(folder); end
        runs = cellfun(@(r)r.RunNumber,state.results)';
        stops = string(cellfun(@(r)char(r.StopCondition),state.results,'UniformOutput',false))';
        times = cellfun(@(r)r.LapTime_s,state.results)';
        results = sortrows(table(runs,stops,times,'VariableNames', ...
            {'RunNumber','StopCondition','LapTime_s'}),'RunNumber');
        writetable(results,fullfile(folder,'run_results.csv'));
    end

end

function cleanStage(studyFolder,stageFolder)
%CLEANSTAGE Close only this batch's pool and remove this stage's work folder.
% Immutable path arguments keep cleanup independent of variable-clear order.
pool = gcp('nocreate');
if ~isempty(pool)
    jobs = char(java.io.File(pool.Cluster.JobStorageLocation).getCanonicalPath());
    expected = char(java.io.File(stageFolder).getCanonicalPath());
    assert(startsWith(lower(jobs),lower([expected filesep])));
    delete(pool); % Cancels any remaining futures before removing their files.
end
cd(fullfile(studyFolder,'code'));
target = char(java.io.File(stageFolder).getCanonicalPath());
permitted = char(java.io.File(fullfile(studyFolder,'.work')).getCanonicalPath());
assert(startsWith(lower(target),lower([permitted filesep])));
if isfolder(stageFolder), rmdir(stageFolder,'s'); end
end
