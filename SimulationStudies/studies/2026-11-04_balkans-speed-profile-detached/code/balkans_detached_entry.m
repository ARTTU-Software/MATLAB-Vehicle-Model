function balkans_detached_entry
%BALKANS_DETACHED_ENTRY Run the explicitly resumed study outside Codex's process tree.
% Retains only compact launcher status, not a console transcript or signal data.
folder = fileparts(fileparts(mfilename('fullpath')));
statusFile = fullfile(folder,'launcher_status.json');
record = struct('status','starting','pid',matlabProcessID, ...
    'startedAt',char(datetime('now','TimeZone','Europe/Bucharest')), ...
    'studyFolder',folder);
writeStatus(statusFile,record);
try
    cd(folder);
    rerun_study('full','Can you continue the study — user explicitly authorized restart after the confirmed Codex session-shutdown interruption. Same validated simulation code, inputs, baseline, logging-off settings, one-lap finish and memory policy; detached launcher only.');
    record.status = 'completed';
catch exception
    record.status = 'failed';
    record.errorIdentifier = exception.identifier;
    record.errorMessage = exception.message;
end
record.finishedAt = char(datetime('now','TimeZone','Europe/Bucharest'));
writeStatus(statusFile,record);
end

function writeStatus(file,record)
%WRITESTATUS Persist a fixed-size status record, never simulation histories.
fid = fopen(file,'w');
assert(fid>=0,'Balkans:LauncherStatus','Cannot write launcher status.');
cleanup = onCleanup(@()fclose(fid));
fprintf(fid,'%s',jsonencode(record));
end
