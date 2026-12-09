function cfg = balkans_config(inputFile)
%BALKANS_CONFIG Read the editable speed-profile candidates and bounds.
% CFG = balkans_config(INPUTFILE) reads JSON only; no project is initialized.
% Candidates have run number and seven scalar speed-only coefficients.
% Example: cfg = balkans_config(fullfile(pwd,'study_inputs.json'));
cfg = jsondecode(fileread(inputFile));
cfg.runs = struct2table(cfg.candidates);
cfg.runs = sortrows(cfg.runs,'RunNumber');
cfg.parameterNames = string(fieldnames(cfg.baseline))';
assert(strcmp(cfg.model,'sm_car') && strcmp(cfg.maneuver,'CRG Balkans'));
assert(strcmp(cfg.execution,'parallel-after-pilot'));
assert(cfg.finalLaps == 1 && cfg.validationSeconds == 1.3 && cfg.stopTime_s == 200);
assert(height(cfg.runs) >= 2 && isequal(cfg.runs.RunNumber,(1:height(cfg.runs))'));
assert(all(ismember(cfg.parameterNames,string(cfg.runs.Properties.VariableNames))));
for name = cfg.parameterNames
    limits = cfg.bounds.(name);
    values = cfg.runs.(name);
    assert(all(isfinite(values) & values >= limits(1) & values <= limits(2)));
end
assert(all(cfg.runs.vmin < cfg.runs.vmax));
assert(cfg.fixed.blend_distance == 10 && cfg.fixed.decimation == 1);
end
