%% Steering sweep
% Moves the steering rack slowly from one lock to the other with the road at 0,
% Ackermann and outside turn diameter, and how the wheel geometry changes
% with steering.
% Saves results/quartercar_steer_sweep.mat (table S) 

for f = {'qc_kinematics', 'qc_test_settings', 'qc_root', 'init_car'}
    if isempty(which(f{1}))
        error('%s.m not found on the path. Put it in scripts/ (or tools/) and open the project.', f{1});
    end
end

init_car;
qc_test_settings;                          
if ~isfield(TEST, 'ss')
    error('qc_test_settings.m has no TEST.ss section - use the new version of the file.');
end

%% Rack input
P  = TEST.ss;
s1 = -P.rack_mm / 1000;                     % [m]
s2 =  P.rack_mm / 1000;
t  = (0:TEST.sim.dt:(P.Tramp + P.Tsweep))';
rk = zeros(size(t));
i1 = t <= P.Tramp;                          % centre -> first lock
rk(i1)  = s1 * (1 - cos(pi * t(i1) / P.Tramp)) / 2;
rk(~i1) = s1 + (s2 - s1) * (t(~i1) - P.Tramp) / P.Tsweep;   %constant speed

rack_in   = timeseries(rk, t);
z_road_in = timeseries(zeros(size(t)), t);  %wheel held at design height

%% Simulation
simOut = sim('suspension_model', 'StopTime', num2str(t(end)), ...
    'MaxStep', num2str(TEST.sim.MaxStep), 'RelTol', num2str(TEST.sim.RelTol));
if ~any(strcmp(simOut.who, 'wc_xyz'))
    error('wc_xyz not logged. Run add_kinematic_sensors once first.');
end

%% Kinematics of the left wheel
S = qc_kinematics(simOut, Hardpoints, Tire);
S.rack_mm = 1000 * interp1(t, rk, S.t_s);
S = S(S.t_s > P.Tramp + 0.2, :);            
[~, iu] = unique(S.rack_mm);
S = S(iu, :);                              
s = S.rack_mm;

%% Steer angles and steering wheel angle
dL  = -S.toe_deg;                           % left wheel: steer angle = -toe
dR  = -interp1(s, dL, -s);                  % right wheel (mirror image)
dir = sign(interp1(s, dL, 0.5*P.rack_mm) - interp1(s, dL, -0.5*P.rack_mm));
sw  = dir * s / P.c_mm_per_rev * 360;       % steering wheel angle [deg]
dm  = (dL + dR) / 2;                        % mean steer angle

S.steer_left_deg  = dL;
S.steer_right_deg = dR;
S.sw_deg          = sw;
S.ratio           = sw ./ dm;             
S.ratio(abs(dm) < 0.5) = NaN;

%% Ackermann and outside turn diameter (left turns; right turns are the mirror)
Lw = P.wheelbase;  Tw = P.track;
left  = sw > 0;
inner = dL;  outer = dR;                    % in a left turn the left wheel is inside
ideal = atand(1 ./ (1 ./ tand(inner) + Tw / Lw));
S.outer_ideal_deg = ideal;
S.ackermann_pct   = 100 * (inner - outer) ./ (inner - ideal);
S.turn_diam_m     = 2 * Lw ./ sind(outer);
S.outer_ideal_deg(~left) = NaN;
S.ackermann_pct(~left | inner < 2) = NaN;   % 0/0 near the centre
S.turn_diam_m(~left | outer < 2)   = NaN;

%% Vertical force change (+ = more load on the wheel)
Fz0 = interp1(s, S.Fz_N, 0);
if Fz0 < 0, S.Fz_N = -S.Fz_N; Fz0 = -Fz0; end
S.dFz_N = S.Fz_N - Fz0;

%% Values at full lock
on  = abs(s) <= 0.25 * P.rack_mm;
pr  = polyfit(dm(on), sw(on), 1);
cand = find(left & isfinite(outer));      % full lock where both wheels are known
[~, j] = max(sw(cand));  iL = cand(j);
fprintf('\n=== Steering sweep (left turn; right turn is the mirror) ===\n');
if dir > 0, fprintf('Rack + steers left\n'); else, fprintf('Rack + steers right\n'); end
fprintf('On-centre steering ratio %.2f (steering wheel deg per wheel deg)\n', pr(1));
fprintf('Full lock: rack %.1f mm, steering wheel %.0f deg\n', abs(s(iL)), sw(iL));
fprintf('  inner %.2f deg, outer %.2f deg (ideal outer %.2f deg)\n', ...
    inner(iL), outer(iL), S.outer_ideal_deg(iL));
fprintf('  Ackermann %.0f %% | outside turn diameter %.2f m\n', S.ackermann_pct(iL), S.turn_diam_m(iL));
fprintf('  left wheel camber %+.2f deg (inner), %+.2f deg (outer, = left wheel at the other lock)\n', ...
    S.camber_deg(iL), interp1(s, S.camber_deg, -s(iL)));
fprintf('  wheel centre height change %+.1f mm | load change %+.0f N\n\n', S.wc_dz_mm(iL), S.dFz_N(iL));

%% Plots
style = 'light';
if isfield(TEST, 'plot') && isfield(TEST.plot, 'style'), style = TEST.plot.style; end
xs   = 'Steering wheel angle [deg] (+ left)';
xa   = 'Inner wheel steer angle [deg]';
figs = gobjects(2, 1);

figs(1) = newFigure('Steering - angles', style);
plotLines(sw, [dL dR], 'Steer angle', xs, 'Steer angle [deg] (+ left)', {'Left wheel', 'Right wheel'}, style);
plotLines(s,  [dL dR], 'Steer angle vs rack', 'Rack travel [mm]', 'Steer angle [deg] (+ left)', {'Left wheel', 'Right wheel'}, style);
plotLines(sw, S.ratio, 'Steering ratio (overall)', xs, 'Steering wheel / wheel [-]', {}, style);
plotLines(inner(left), [outer(left) ideal(left)], 'Outer wheel vs ideal Ackermann', xa, ...
    'Outer wheel steer angle [deg]', {'Actual', 'Ideal (100 %)'}, style);
plotLines(inner(left), S.ackermann_pct(left), 'Ackermann', xa, 'Ackermann [%]', {}, style);
plotLines(sw(left), S.turn_diam_m(left), 'Outside turn diameter (estimate)', xs, 'Diameter [m]', {}, style);

figs(2) = newFigure('Steering - wheel geometry (left wheel)', style);
plotLines(sw, S.camber_deg, 'Camber', xs, 'Camber [deg] (+ top out)', {}, style);
plotLines(sw, [S.trail_mm S.scrub_mm], 'Caster moment arm and scrub radius', xs, 'Length [mm]', ...
    {'Caster moment arm', 'Scrub radius'}, style);
plotLines(sw, S.wc_dz_mm, 'Wheel centre vertical change', xs, 'Change [mm] (+ up)', {}, style);
plotLines(sw, [S.wc_dx_mm S.wc_dy_mm], 'Wheel centre travel', xs, 'Change [mm]', ...
    {'Longitudinal (+ forward)', 'Lateral (+ left)'}, style);
plotLines(sw, [S.cp_dx_mm S.cp_dy_mm], 'Tyre contact patch position', xs, 'Change [mm]', ...
    {'Base change (X)', 'Track change (Y)'}, style);
plotLines(sw, S.dFz_N, 'Wheel load change from steering', xs, '\DeltaF_z [N] (+ more load)', {}, style);

%% Save
bgPng = 'white'; if strcmpi(style, 'dark'), bgPng = 'black'; end
resDir = fullfile(qc_root, 'results');
if ~isfolder(resDir), mkdir(resDir); end
save(fullfile(resDir, 'quartercar_steer_sweep.mat'), 'S', 'TEST');
tags = {'angles', 'geometry'};
for i = 1:numel(figs)
    exportgraphics(figs(i), fullfile(resDir, ['quartercar_steer_' tags{i} '.png']), ...
        'Resolution', 200, 'BackgroundColor', bgPng);
end
disp('Saved results/quartercar_steer_sweep.mat and results/quartercar_steer_*.png');

function C = plotColours(style)

if strcmpi(style, 'dark')
    C.bg = [0 0 0];  C.fg = [1 1 1];  C.grid = [0.75 0.75 0.75];
    C.line = [0.35 0.75 1.00; 1.00 0.60 0.20];
else
    C.bg = [1 1 1];  C.fg = [0 0 0];  C.grid = [0.20 0.20 0.20];
    C.line = [0.00 0.32 0.75; 0.85 0.33 0.00];
end
end

function f = newFigure(name, style)

C = plotColours(style);
f = figure('Name', name, 'Color', C.bg, 'Position', [60 60 1300 760]);
try, theme(f, lower(style)); catch, end
f.Color = C.bg;
tl = tiledlayout(f, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, name, 'FontSize', 15, 'FontWeight', 'bold', 'Color', C.fg);
end

function plotLines(x, Y, ttl, xl, yl, names, style)

C  = plotColours(style);
ax = nexttile;
hold(ax, 'on');
set(ax, 'Color', C.bg, 'XColor', C.fg, 'YColor', C.fg, 'GridColor', C.grid, ...
    'GridAlpha', 0.20, 'MinorGridColor', C.grid, 'MinorGridAlpha', 0.08, ...
    'FontSize', 11, 'LineWidth', 1, 'Box', 'on', 'TickDir', 'out');
grid(ax, 'on');  grid(ax, 'minor');
title(ax, ttl, 'FontSize', 13, 'FontWeight', 'bold', 'Color', C.fg);
xlabel(ax, xl, 'Color', C.fg);
ylabel(ax, yl, 'Color', C.fg);
for j = 1:size(Y, 2)
    plot(ax, x, Y(:, j), '-', 'Color', C.line(j, :), 'LineWidth', 2.4);
end
if min(x) < 0 && max(x) > 0
    xline(ax, 0, ':', 'Color', C.fg, 'LineWidth', 1, 'HandleVisibility', 'off');
end
if ~isempty(names)
    legend(ax, names, 'Location', 'best', 'TextColor', C.fg, 'Color', C.bg, ...
        'EdgeColor', C.grid, 'FontSize', 10);
end
ok = isfinite(x);
if any(ok), xlim(ax, [min(x(ok)) max(x(ok))]); end
end
