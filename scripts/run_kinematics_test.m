%% Kinematics sweep
% Moves the wheel slowly from rebound to bump with the rack at 0
% parallel wheel travel analysis, and plots the suspension kinematics against wheel travel.
% Settings: TEST.kin and TEST.plot in qc_test_settings.m.
% Saves results/quartercar_kin_sweep.mat 

for f = {'qc_kinematics', 'qc_test_settings', 'qc_root', 'init_car'}
    if isempty(which(f{1}))
        error('%s.m not found on the path. Put it in scripts/ (or tools/) and open the project.', f{1});
    end
end

init_car;
qc_test_settings;                          
if ~isfield(TEST, 'kin')
    error('qc_test_settings.m has no TEST.kin section');
end

%% Road input
S  = TEST.kin;
zr = S.travel_mm(1) / 1000;                 % rebound [m]
zb = S.travel_mm(2) / 1000;                 % bump [m]
t  = (0:TEST.sim.dt:(S.Tramp + S.Tsweep))';
z  = zeros(size(t));
i1 = t <= S.Tramp;                          % design -> rebound
z(i1)  = zr * (1 - cos(pi * t(i1) / S.Tramp)) / 2;
i2 = ~i1;                                   % rebound -> bump, constant speed
z(i2)  = zr + (zb - zr) * (t(i2) - S.Tramp) / S.Tsweep;

z_road_in = timeseries(z, t);
rack_in   = timeseries(zeros(size(t)), t);

%% Simulation
simOut = sim('suspension_model', 'StopTime', num2str(t(end)),'MaxStep', num2str(TEST.sim.MaxStep), 'RelTol', num2str(TEST.sim.RelTol));

%% Kinematics
K = qc_kinematics(simOut, Hardpoints, Tire);
K = K(K.t_s > S.Tramp + 0.2, :);            %sweep only

% Wheel rate = dFz/dz.
if all(isnan(K.Fz_N))
    kw = nan(height(K), 1);
else
    [zs, is] = sort(K.travel_mm);
    Fz = K.Fz_N(is);
    if polyfit(zs, Fz, 1) * [1; 0] < 0, Fz = -Fz; end          %pushing the wheel up
    w  = max(5, round(numel(zs) / 50));                       % 1mm
    kw = gradient(movmean(Fz, w), zs);                        % [N/mm]
    % Leave out the first and last 2 mm (start and stop of the motion)
    kw(zs < zs(1) + 2 | zs > zs(end) - 2) = NaN;
    kw(is) = kw;  K.Fz_N(is) = Fz;
end
K.wheel_rate_Nmm = kw;
if isfield(Tire, 'vertical_stiffness')
    kt = Tire.vertical_stiffness.value / 1000;                  % [N/mm]
    K.ride_rate_Nmm = kw .* kt ./ (kw + kt);                    % springs in series
else
    K.ride_rate_Nmm = nan(height(K), 1);
    disp('(ride rate skipped: add Tire / vertical_stiffness [N/m] to the Excel file)');
end
K.ride_steer_degmm  = gradient(K.toe_deg,    K.travel_mm);
K.camber_gain_degmm = gradient(K.camber_deg, K.travel_mm);

%% Values at design position
at0 = @(v) interp1(K.travel_mm, v, 0, 'linear', 'extrap');
fprintf('\n=== Kinematics at design position (travel = 0) ===\n');
fprintf('Toe %+.3f deg | Camber %+.3f deg | Caster %.2f deg | KPI %.2f deg\n', ...
    at0(K.toe_deg), at0(K.camber_deg), at0(K.caster_deg), at0(K.kpi_deg));
fprintf('Caster moment arm %.1f mm | Scrub radius %+.1f mm | Steer axis offset %.1f mm | Hub lead %+.2f mm\n', ...
    at0(K.trail_mm), at0(K.scrub_mm), at0(K.axis_offset_mm), at0(K.hub_lead_mm));
fprintf('FVSA %.0f mm, %+.2f deg\n', at0(K.fvsa_len_mm), at0(K.fvsa_ang_deg));
fprintf('Ride steer %+.4f deg/mm | Camber gain %+.4f deg/mm | Wheel rate %.1f N/mm\n\n', ...
    at0(K.ride_steer_degmm), at0(K.camber_gain_degmm), at0(K.wheel_rate_Nmm));

%% Plots
style = 'light';
if isfield(TEST, 'plot') && isfield(TEST.plot, 'style'), style = TEST.plot.style; end
x    = K.travel_mm;
figs = gobjects(3, 1);

figs(1) = newFigure('Kinematics - alignment', style);
oneLine(x, K.toe_deg,           'Toe angle',           'Toe [deg] (+ toe-in)',   style);
oneLine(x, K.camber_deg,        'Camber angle',        'Camber [deg] (+ top out)', style);
oneLine(x, K.ride_steer_degmm,  'Ride steer',          'd toe / d travel [deg/mm]', style);
oneLine(x, K.caster_deg,        'Caster angle',        'Caster [deg]',           style);
oneLine(x, K.kpi_deg,           'Kingpin inclination', 'KPI [deg]',              style);
oneLine(x, K.camber_gain_degmm, 'Camber gain',         'd camber / d travel [deg/mm]', style);

figs(2) = newFigure('Kinematics - steer axis', style);
oneLine(x, K.trail_mm,       'Caster moment arm',               'Length [mm]', style);
oneLine(x, K.scrub_mm,       'Scrub radius',                    'Length [mm]', style);
oneLine(x, K.axis_offset_mm, 'Steer axis offset (lateral)',     'Length [mm]', style);
oneLine(x, K.hub_lead_mm,    'Wheel load lever arm (hub lead)', 'Length [mm]', style);
twoLines(x, K.kp_x_mm, K.sag_x_mm, 'Kingpin axis points, X', 'X [mm] (+ forward)', ...
    {'At wheel-centre height', 'Steer axis - road plane'}, style);
twoLines(x, K.kp_y_mm, K.sag_y_mm, 'Kingpin axis points, Y', 'Y [mm] (+ left)', ...
    {'At wheel-centre height', 'Steer axis - road plane'}, style);

figs(3) = newFigure('Kinematics - wheel motion and rates', style);
twoLines(x, K.wc_dx_mm, K.wc_dy_mm, 'Wheel centre travel', 'Travel [mm]', ...
    {'Longitudinal (+ forward)', 'Lateral (+ left)'}, style);
twoLines(x, K.cp_dx_mm, K.cp_dy_mm, 'Tyre contact patch position', 'Change [mm]', ...
    {'Base change (X)', 'Track change (Y)'}, style);
oneLine(x, K.fvsa_len_mm / 1000, 'Front view swing arm length', 'Length [m]',  style);
oneLine(x, K.fvsa_ang_deg,       'Front view swing arm angle',  'Angle [deg]', style);
oneLine(x, K.wheel_rate_Nmm,     'Wheel rate',                  'Rate [N/mm]', style);
if all(isnan(K.ride_rate_Nmm))
    ax = styledAxes('Ride rate', 'Rate [N/mm]', style);
    text(ax, 0.5, 0.5, {'Add Tire / vertical\_stiffness [N/m]', 'to the Excel file'}, ...
        'Units', 'normalized', 'HorizontalAlignment', 'center', 'FontSize', 11, 'Color', ax.XColor);
    xlim(ax, [min(x) max(x)]);
else
    oneLine(x, K.ride_rate_Nmm, 'Ride rate', 'Rate [N/mm]', style);
end
bgPng = 'white'; if strcmpi(style, 'dark'), bgPng = 'black'; end

%% Save
resDir = fullfile(qc_root, 'results');
if ~isfolder(resDir), mkdir(resDir); end
save(fullfile(resDir, 'quartercar_kin_sweep.mat'), 'K', 'TEST');
tags = {'alignment', 'steer_axis', 'motion_rates'};
for i = 1:numel(figs)
    exportgraphics(figs(i), fullfile(resDir, ['quartercar_kin_' tags{i} '.png']), ...
        'Resolution', 200, 'BackgroundColor', bgPng);
end
disp('Saved results/quartercar_kin_sweep.mat and results/quartercar_kin_*.png');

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

function ax = styledAxes(ttl, yl, style)

C  = plotColours(style);
ax = nexttile;
hold(ax, 'on');
set(ax, 'Color', C.bg, 'XColor', C.fg, 'YColor', C.fg, 'GridColor', C.grid, ...
    'GridAlpha', 0.20, 'MinorGridColor', C.grid, 'MinorGridAlpha', 0.08, ...
    'FontSize', 11, 'LineWidth', 1, 'Box', 'on', 'TickDir', 'out');
grid(ax, 'on');  grid(ax, 'minor');
title(ax, ttl, 'FontSize', 13, 'FontWeight', 'bold', 'Color', C.fg);
xlabel(ax, 'Wheel travel [mm] (bump +)', 'Color', C.fg);
ylabel(ax, yl, 'Color', C.fg);
xline(ax, 0, ':', 'Color', C.fg, 'LineWidth', 1, 'HandleVisibility', 'off');
end

function oneLine(x, y, ttl, yl, style)

C  = plotColours(style);
ax = styledAxes(ttl, yl, style);
plot(ax, x, y, '-', 'Color', C.line(1,:), 'LineWidth', 2.4);
[xu, iu] = unique(x);
y0 = interp1(xu, y(iu), 0, 'linear', NaN);
if ~isnan(y0)
    plot(ax, 0, y0, 'o', 'MarkerSize', 7, 'MarkerFaceColor', C.line(1,:), 'MarkerEdgeColor', C.fg);
end
xlim(ax, [min(x) max(x)]);
end

function twoLines(x, y1, y2, ttl, yl, names, style)

C  = plotColours(style);
ax = styledAxes(ttl, yl, style);
plot(ax, x, y1, '-', 'Color', C.line(1,:), 'LineWidth', 2.4);
plot(ax, x, y2, '-', 'Color', C.line(2,:), 'LineWidth', 2.4);
legend(ax, names, 'Location', 'best', 'TextColor', C.fg, 'Color', C.bg, ...
    'EdgeColor', C.grid, 'FontSize', 10);
xlim(ax, [min(x) max(x)]);
end