function text = balkans_trajectory_without_plots(text)
%BALKANS_TRAJECTORY_WITHOUT_PLOTS Remove only the three named plot sections.
% TEXT is saved MATLAB source, not executed code. Return the remaining source.
% Section boundaries preserve every non-plot computation byte-for-byte.
% Example: plain = balkans_trajectory_without_plots(fileread(sourceFile));
starts = regexp(text,'(?m)^%%[^\r\n]*','start');
headings = strtrim(string(regexp(text,'(?m)^%%[^\r\n]*','match')));
pathPlots = headings == "%% Plot driver path with track centerline";
finalPlot = headings == "%% Plot Trajectory";
assert(nnz(pathPlots)==2 && nnz(finalPlot)==1,'Balkans:Source', ...
    'Expected exactly the three known trajectory plot sections.');
remove = find(pathPlots | finalPlot);
for k = fliplr(remove)
    first = starts(k);
    if k<numel(starts), last=starts(k+1)-1; else, last=numel(text); end
    text = [text(1:first-1),text(last+1:end)];
end
end
