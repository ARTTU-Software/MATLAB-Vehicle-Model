
% Compares the analytic kinematics (qc_solve) with the last runs of
% run_kinematics_test and run_steering_sweep, using the same wheel travel
% and rack travel as the simulations. Prints the largest differences and
% plots both. Needs results/quartercar_kin_sweep.mat and
init_car;
H = struct();
f = fieldnames(Hardpoints);
for i = 1:numel(f)
    v = Hardpoints.(f{i}).value;
    if numel(v) == 3, H.(f{i}) = 1000 * v(:)'; end
end
r = 1000 * Tire.radius.value;
res = fullfile(qc_root, 'results');

%% Parallel wheel travel
load(fullfile(res, 'quartercar_kin_sweep.mat'), 'K');
tic;  A = qc_solve(H, r, K.wc_dz_mm, 0);  tA = toc;
q = {'toe', 'toe_deg'; 'camber', 'camber_deg'; 'caster', 'caster_deg'; 'kpi', 'kpi_deg'; ...
     'trail', 'trail_mm'; 'scrub', 'scrub_mm'; 'offset', 'axis_offset_mm'; 'cp_dy', 'cp_dy_mm'};
fprintf('\n=== Wheel travel: qc_solve vs Simscape (%d poses, %.2f s, all converged: %d) ===\n', ...
    height(K), tA, all(A.ok));
for i = 1:size(q, 1)
    fprintf('%-8s max difference %8.4f\n', q{i, 1}, max(abs(A.(q{i, 1}) - K.(q{i, 2}))));
end
fig = figure('Name', 'qc_solve check', 'Color', 'w', 'Position', [80 80 1200 650]);
for i = 1:4
    subplot(2, 4, i);
    plot(K.travel_mm, K.(q{i, 2}), 'r-', 'LineWidth', 2); hold on
    plot(K.travel_mm, A.(q{i, 1}), 'b--', 'LineWidth', 1.5); grid on
    title(q{i, 1}); xlabel('Wheel travel [mm]');
end
legend('Simscape', 'qc\_solve', 'Location', 'best');

%% Steering sweep
load(fullfile(res, 'quartercar_steer_sweep.mat'), 'S');
tic;  B = qc_solve(H, r, S.wc_dz_mm, S.rack_mm);  tB = toc;
fprintf('\n=== Steering: qc_solve vs Simscape (%d poses, %.2f s, all converged: %d) ===\n', ...
    height(S), tB, all(B.ok));
for i = 1:4
    fprintf('%-8s max difference %8.4f\n', q{i, 1}, max(abs(B.(q{i, 1}) - S.(q{i, 2}))));
end
for i = 1:4
    subplot(2, 4, 4 + i);
    plot(S.rack_mm, S.(q{i, 2}), 'r-', 'LineWidth', 2); hold on
    plot(S.rack_mm, B.(q{i, 1}), 'b--', 'LineWidth', 1.5); grid on
    title([q{i, 1} ' (steering)']); xlabel('Rack travel [mm]');
end
