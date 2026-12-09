function studyFolder = rerun_study(stage, approvalNote)
%RERUN_STUDY Prepare a fresh Balkans study, or execute an approved stage.
% From this folder: rerun_study('prepare') performs saved-file preparation.
% After review: rerun_study('validation','actual user approval text').
% After a separate approval: rerun_study('full','actual user approval text').
% Existing results are never overwritten. Default stage is prepare.
studyFolder = fileparts(mfilename('fullpath'));
addpath(fullfile(studyFolder,'code'),'-begin');
if nargin < 1, stage = 'prepare'; end
if strcmp(stage,'prepare')
    studyFolder = balkans_prepare(studyFolder);
else
    assert(nargin == 2,'Balkans:Approval','Supply the actual approval text.');
    balkans_run_stage(studyFolder,stage,approvalNote);
end
end
