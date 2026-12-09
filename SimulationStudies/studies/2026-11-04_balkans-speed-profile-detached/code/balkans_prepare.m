function studyFolder = balkans_prepare(sourceFolder)
%BALKANS_PREPARE Snapshot saved files and code without loading the project.
% STUDYFOLDER = balkans_prepare(SOURCEFOLDER) prepares in place the first
% time; subsequent calls create a fresh dated sibling from edited JSON.
% Writes baseline.zip, file hashes and compact state; never simulates.
% Example: studyFolder = rerun_study('prepare');
cfg = balkans_config(fullfile(sourceFolder,'study_inputs.json'));
projectRoot = fileparts(fileparts(fileparts(sourceFolder)));
studyFolder = sourceFolder;
if isfile(fullfile(sourceFolder,'state.mat'))
    stamp = char(datetime('now','TimeZone','Europe/Bucharest','Format','yyyy-MM-dd_HHmmss_SSS'));
    studyFolder = fullfile(projectRoot,'SimulationStudies','studies',[stamp '_' cfg.name]);
    assert(~isfolder(studyFolder),'Balkans:Exists','New study folder already exists.');
    mkdir(studyFolder);
    copyfile(fullfile(sourceFolder,'code'),fullfile(studyFolder,'code'));
    copyfile(fullfile(sourceFolder,'rerun_study.m'),studyFolder);
    copyfile(fullfile(sourceFolder,'study_inputs.json'),studyFolder);
    copyfile(fullfile(sourceFolder,'study_plan.md'),studyFolder);
    addpath(fullfile(studyFolder,'code'),'-begin');
end
assert(ispc,'Balkans:Host','This memory-sized parallel runner requires Windows.');
inventory = fullfile(projectRoot,'SimulationStudies','inventory','saved');
verification = jsondecode(fileread(fullfile(inventory,'verification.json')));
assert(verification.passed,'Balkans:Inventory','Refresh and verify the saved inventory.');
fingerprints = readtable(fullfile(inventory,'fingerprints.csv'),'TextType','string');
assert(~any(logical(fingerprints.External)), 'Balkans:InventoryScope', ...
    'This study uses the project-only inventory; review any scope change.');
for k = 1:height(fingerprints)
    assert(strcmpi(file_sha256(fullfile(projectRoot,fingerprints.Path(k))),fingerprints.SHA256(k)), ...
        'Balkans:StaleInventory','Saved inventory is stale: %s',fingerprints.Path(k));
end
files = savedFiles(projectRoot,'');
hashes = strings(numel(files),1);
for k = 1:numel(files), hashes(k) = file_sha256(fullfile(projectRoot,files{k})); end
baseline = table(string(files),hashes,'VariableNames',{'Path','SHA256'});
writetable(baseline,fullfile(studyFolder,'baseline_files.csv'));
zip(fullfile(studyFolder,'baseline.zip'),files,projectRoot);
for k = 1:height(baseline)
    assert(strcmpi(file_sha256(fullfile(projectRoot,baseline.Path(k))),baseline.SHA256(k)), ...
        'Balkans:ConcurrentEdit','Project changed while snapshotting: %s',baseline.Path(k));
end
% Confirm the reviewed numeric defaults directly from the saved Create script.
createText = fileread(fullfile(projectRoot,'Libraries','Event','Scene','CRG_Balkans','data','CRG_Create_Balkans.m'));
for name = [cfg.parameterNames,"blend_distance","decimation"]
    token = regexp(createText,"traj_coeff\."+name+"\s*=\s*([0-9.]+)\s*;",'tokens','once');
    assert(~isempty(token),'Balkans:Create','Cannot read coefficient: %s',name);
    if isfield(cfg.baseline,name), expected=cfg.baseline.(name); else, expected=cfg.fixed.(name); end
    assert(str2double(token{1}) == expected,'Balkans:CreateChanged','Create defaults changed: %s',name);
end
% Regression check is saved-source processing only, with no project startup.
profileSource = fileread(fullfile(projectRoot,'Libraries','Event','Tools','CRG_Tools','sm_car_trajectory_calc.m'));
withoutPlots = balkans_trajectory_without_plots(profileSource);
assert(~contains(withoutPlots,'figure('),'Balkans:PlotRemoval','A figure call remains.');
copyCheck = balkans_verify_trajectory_copy(projectRoot,studyFolder);
state.status = 'prepared';
state.preparationTrajectoryCopy = copyCheck;
state.preparationPlotRemovalPassed = true;
state.validationPassed = false;
state.createdAt = char(datetime('now','TimeZone','Europe/Bucharest'));
state.host = computer;
state.matlabRelease = version('-release');
state.inventorySource = 'SimulationStudies/inventory/saved';
state.inventoryManifestSHA256 = file_sha256(fullfile(inventory,'manifest.json'));
state.scope = study_scope(studyFolder);
state.results = {};
state.userDecisions = {'Seven speed-only coefficients; fixed geometry', ...
    'Final-lap stop after exactly one lap; retain safety settings', ...
    'One full pilot before sizing parallelism; CSV only; no saved signal logs or plots'};
save(fullfile(studyFolder,'state.mat'),'state','cfg');
fprintf('Prepared %s\n33 full candidates, then up to 14 refinements. No simulation executed.\n',studyFolder);
end

function files = savedFiles(root, relative)
%SAVEDFILES Reuse the shared baseline exclusions; return relative file names.
skip = {'.git','.codex','.agents','.aws','SimulationStudies','work','slprj', ...
    'spinfo','codegen','__pycache__','sdireports'};
entries = dir(fullfile(root,relative));
files = {};
for k = 1:numel(entries)
    name = entries(k).name;
    if ismember(name,[{'.','..','.DS_Store'},skip]) || startsWith(name,'~$'), continue; end
    sub = fullfile(relative,name);
    if entries(k).isdir
        files = [files;savedFiles(root,sub)]; %#ok<AGROW>
    else
        [~,~,ext] = fileparts(name);
        if ismember(lower(ext),{'.original','.asv','.slxc','.mp4','.avi','.log'}) || ...
                ~isempty(regexp(ext,'^\.r\d{4}[ab]$','once')), continue; end
        files{end+1,1} = sub; %#ok<AGROW>
    end
end
end
