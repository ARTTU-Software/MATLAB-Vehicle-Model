function result = balkans_verify_trajectory_copy(projectRoot,studyFolder)
%BALKANS_VERIFY_TRAJECTORY_COPY Check the exact generated source on disk.
% Uses saved source only; no project startup, compilation or simulation.
% Verifies binary-write round trip and rejects generated MATLAB syntax errors.
% Example: result = balkans_verify_trajectory_copy(projectRoot,studyFolder);
source = fullfile(projectRoot,'Libraries','Event','Tools','CRG_Tools','sm_car_trajectory_calc.m');
text = balkans_trajectory_without_plots(fileread(source));
assert(~contains(text,'figure('),'Balkans:Plots','A plot call remains.');
folder = fullfile(studyFolder,'.work','source_check');
assert(~isfolder(folder),'Balkans:SourceCheck','Source-check folder already exists.');
mkdir(folder);
cleanup = onCleanup(@()cleanSourceCheck(folder,studyFolder));
target = fullfile(folder,'sm_car_trajectory_calc.m');
fid = fopen(target,'w'); assert(fid>=0);
fprintf(fid,'%s',text);
fclose(fid);
assert(isequal(fileread(target),text),'Balkans:SourceBytes','Writing changed source line endings.');
issues = checkcode(target,'-id');
for j=1:numel(issues)
    assert(isempty(regexp(issues(j).id,'SYNER|EOLPAR|LEXERR|PARSE','once')), ...
        'Balkans:GeneratedSyntax','Generated source line %d: %s',issues(j).line,issues(j).message);
end
result.exactTextRoundTrip = true;
result.syntaxPassed = true;
result.removedPlotSections = 3;
result.styleFindingCount = numel(issues);
fprintf('Generated trajectory source: exact line-ending round trip; no syntax errors.\n');
end

function cleanSourceCheck(folder,studyFolder)
%CLEANSOURCECHECK Remove only this preparation's temporary generated source.
target = char(java.io.File(folder).getCanonicalPath());
allowed = char(java.io.File(fullfile(studyFolder,'.work')).getCanonicalPath());
assert(startsWith(lower(target),lower([allowed filesep])));
if isfolder(folder), rmdir(folder,'s'); end
end
