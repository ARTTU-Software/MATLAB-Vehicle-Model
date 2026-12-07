function K = qc_kinematics(simOut, Hardpoints, Tire, side)

%   K = qc_kinematics(simOut, Hardpoints, Tire)
%   K = qc_kinematics(simOut, Hardpoints, Tire, side)   side = +1 left (default), -1 right
%
%   Uses the logged signals wc_xyz (wheel centre) and upright_R (upright rotation).
%   A point fixed to the upright is at  P = c + R*(P_design - c_design).
%   Returns a table with one row per time step: travel, toe, camber, caster, KPI,
%   caster moment arm, scrub radius, steer axis offset, hub lead, kingpin axis points,
%   contact patch movement, FVSA length and angle, Fz.
%
%   Model axes: x forward, y left, z up
%   Signs: toe-in +, camber top out +, caster top rearward +, KPI top inboard +,
%   scrub + when the steer axis meets the ground inboard of the contact patch.

if nargin < 4, side = +1; end

%% Logged signals
t  = simOut.wc_xyz.Time;
N  = numel(t);
wc = vec3(simOut.wc_xyz.Data, N);              % N x 3  [m]
R  = mat33(simOut.upright_R.Data, N);          % 3 x 3 x N

Fz = nan(N, 1);
try, Fz = interp1(simOut.Fz_contact.Time, squeeze(simOut.Fz_contact.Data), t); catch, end

%% Hardpoints
hp  = @(n) Hardpoints.(n).value(:);
c0  = hp('wheel_center');
oU  = hp('hp_upright_u') - c0;                 %relativ to wheel centr
oL  = hp('hp_upright_l') - c0;
Cuf = hp('hp_u_chassis_front');  Cur = hp('hp_u_chassis_rear');
Clf = hp('hp_l_chassis_front');  Clr = hp('hp_l_chassis_rear');
r   = Tire.radius.value;
ez  = [0; 0; 1];

%% Geometry at every time step
names = {'toe_deg','camber_deg','caster_deg','kpi_deg','trail_mm','scrub_mm', ...
         'axis_offset_mm','hub_lead_mm','kp_x_mm','kp_y_mm','sag_x_mm','sag_y_mm', ...
         'fvsa_len_mm','fvsa_ang_deg','cp_x','cp_y'};
V = nan(N, numel(names));

for k = 1:N
    c  = wc(k, :)';
    Rk = R(:, :, k);

%steer axis
    U = c + Rk*oU;
    L = c + Rk*oL;
    u = (U - L) / norm(U - L);

    % Spin axis 
    a = side * Rk(:, 2);
    h = side * cross(a, ez);   h = h / norm(h);
    l = side * cross(ez, h);

    % Ground height = height of the model's contact frame
    zg = c(3) - r * Rk(3, 3);

    %contact patch
    d  = -ez + (ez' * a) * a;   d = d / norm(d);
    CP = c + r * d;

    %steer axis at wheel centre height
    G  = L + u * (zg   - L(3)) / u(3);
    Kp = L + u * (c(3) - L(3)) / u(3);

    toe    = atan2d(-side * h(2), h(1));
    camber = -asind(a(3));
    caster = atan2d(-u(1), u(3));
    kpi    = atan2d(-side * u(2), u(3));

    trail  = (G - CP)' * h;                    % caster moment arm
    scrub  = (CP - G)' * l;
    aoff   = (c - Kp)' * l;                    % steer axis offset
    hlead  = (c - Kp)' * h;                    

    % Front view instant centre: wishbone planes cut by the plane x = x_wheel
    nU = cross(Cur - Cuf, U - Cuf);
    nL = cross(Clr - Clf, L - Clf);
    A  = [nU(2) nU(3); nL(2) nL(3)];
    b  = [nU' * Cuf - nU(1) * c(1); nL' * Clf - nL(1) * c(1)];
    if rcond(A) > 1e-12
        IC   = A \ b;                              % [y; z]
        flen = side * (CP(2) - IC(1));
        fang = atan2d(IC(2) - zg, flen);
    else
        flen = Inf; fang = 0;                    %parl wishbones
    end

    V(k, :) = [toe, camber, caster, kpi, 1000*[trail, scrub, aoff, hlead, Kp(1), Kp(2), G(1), G(2)], ...
               1000*flen, fang, 1000*CP(1), 1000*CP(2)];
end

%% Output table
dwc = 1000 * (wc - c0');
cp0 = 1000 * [c0(1), c0(2)];
K = array2table(V, 'VariableNames', names);
K.cp_dx_mm = K.cp_x - cp0(1);
K.cp_dy_mm = K.cp_y - cp0(2);
K = removevars(K, {'cp_x', 'cp_y'});
K = addvars(K, t, dwc(:,3), dwc(:,1), dwc(:,2), dwc(:,3), Fz, 'Before', 1, ...
    'NewVariableNames', {'t_s', 'travel_mm', 'wc_dx_mm', 'wc_dy_mm', 'wc_dz_mm', 'Fz_N'});
end


%% Local functions

function x = vec3(d, N)

d = squeeze(d);
if size(d, 1) ~= N && size(d, 2) == N, d = d.'; end
x = reshape(d, N, 3);
end

function R = mat33(d, N)

if ndims(d) == 3 && size(d, 1) == 3 && size(d, 2) == 3 && size(d, 3) == N
    R = d;
elseif ndims(d) == 3 && size(d, 1) == N
    R = permute(d, [2 3 1]);
else
    error('Unexpected size of upright_R: %s', mat2str(size(d)));
end
end