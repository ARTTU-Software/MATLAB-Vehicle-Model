function r = qc_root
%QC_ROOT Root folder of the quarter car project (the folder with new_model.prj).
%   Used by the scripts to find results/ from any current folder.
here = fileparts(mfilename('fullpath'));
r = here;
while ~isfile(fullfile(r, 'new_model.prj'))
    up = fileparts(r);
    if strcmp(up, r), r = here; return; end
    r = up;
end
end