function S = qc_solve(H, r, z, s)
%QC_SOLVE Analytic quasi-static kinematics of the quarter car corner.
%   S = qc_solve(H, r, z)
%   S = qc_solve(H, r, z, s)
%
%   H   hardpoints [mm], struct with one [x y z] field per hardpoint, named as in
%       the Excel file (hp_upright_u, hp_l_chassis_front, wheel_center, ...).
%   r   tyre radius [mm].
%   z   wheel-centre vertical travel [mm], + = bump. Scalar or vector.
%   s   rack travel [mm], + = along +Y. Scalar or vector like z. Default 0.
%
%   S   struct with one element per pose in its column vectors:
%       z, s, toe, camber, caster, kpi [deg], trail, scrub, offset, hub_lead,
%       fvsa_len [mm], fvsa_ang [deg], rc [mm above ground, symmetric estimate],
%       wc_dx, wc_dy, wc_dz, cp_dx, cp_dy [mm], shock [mm], ok (converged),
%       P(k), the hardpoints moved to pose k (same fields as H), and
%       R(:,:,k), the rotation of the upright from the design position.
%
%   Rigid links and ideal joints, chassis fixed. For every pose the upright
%   position c and rotation R are found with Newton's method so that both
%   ball joints keep their distances to the wishbone pivots, the outer tie rod
%   point keeps its distance to the inner one (moved by s), and the wheel
%   centre is at height z. The pushrod moves with the lower wishbone, the
%   rocker turns about the normal of its own plane.
%   Signs as in qc_kinematics: toe-in +, camber top out +, caster top rearward +,
%   KPI top inboard +, scrub + when the steer axis meets the ground inboard.
%
%   See also qc_kinematics, run_kinematics_test, run_steering_sweep.

if nargin < 4, s = 0; end
z = z(:);  s = s(:);
if isscalar(s), s = s * ones(size(z)); end
if isscalar(z), z = z * ones(size(s)); end
N = numel(z);

%% Design geometry
c0  = H.wheel_center;
oU  = H.hp_upright_u  - c0;
oL  = H.hp_upright_l  - c0;
oT  = H.hp_tierod_out - c0;
Cuf = H.hp_u_chassis_front;  Cur = H.hp_u_chassis_rear;
Clf = H.hp_l_chassis_front;  Clr = H.hp_l_chassis_rear;
TI  = H.hp_tierod_in;
len = [norm(H.hp_upright_u - Cuf), norm(H.hp_upright_u - Cur), ...
       norm(H.hp_upright_l - Clf), norm(H.hp_upright_l - Clr), ...
       norm(H.hp_tierod_out - TI)];
Q = struct('c0', c0, 'oU', oU, 'oL', oL, 'oT', oT, 'Cuf', Cuf, 'Cur', Cur, ...
           'Clf', Clf, 'Clr', Clr, 'TI', TI, 'len', len, 'r', r);
upr = {'hp_upright_u', 'hp_upright_l', 'hp_tierod_out', 'wheel_center', 'upright_cg'};
upr = upr(isfield(H, upr));
hasRocker = all(isfield(H, {'hp_pushrod_out', 'hp_bcr_pivot', 'hp_bcr_pushrod', ...
                            'hp_bcr_shock', 'hp_shock_chassis'}));

%% Solve the poses, starting next to the design position (continuation)
names = {'toe', 'camber', 'caster', 'kpi', 'trail', 'scrub', 'offset', 'hub_lead', ...
         'fvsa_len', 'fvsa_ang', 'rc', 'wc_dx', 'wc_dy', 'wc_dz', 'cp_dx', 'cp_dy', 'shock', 'ok'};
V = nan(N, numel(names));
P = repmat(H, N, 1);
X = zeros(6, N);
Rall = repmat(eye(3), 1, 1, N);
[~, k0] = min(abs(z) + abs(s));
order = [k0:N, k0-1:-1:1];
phi = zeros(N, 1);
for k = order
    if k == k0
        x = zeros(6, 1);  n = max(1, ceil(max(abs(z(k)), abs(s(k))) / 5));
        for j = 1:n, [x, ok] = newton(x, z(k) * j / n, s(k) * j / n, Q); end   % ramp from design
        phiPrev = 0;
    else
        if k > k0, kp = k - 1; else, kp = k + 1; end
        [x, ok] = newton(X(:, kp), z(k), s(k), Q);
        phiPrev = phi(kp);
    end
    X(:, k) = x;
    c = c0 + x(1:3)';  R = rodrigues(x(4:6));  Rall(:, :, k) = R;

    % Points moved with the upright
    Pk = H;
    for i = 1:numel(upr), Pk.(upr{i}) = c + (R * (H.(upr{i}) - c0)')'; end

    % Pushrod (on the lower wishbone), rocker and shock length
    shock = NaN;
    if hasRocker
        a  = (Clr - Clf) / norm(Clr - Clf);
        v0 = H.hp_upright_l - Clf;  v = Pk.hp_upright_l - Clf;
        p0 = v0 - (v0 * a') * a;     p = v - (v * a') * a;
        th = atan2(a * cross(p0, p)', p0 * p');
        Pk.hp_pushrod_out = Clf + (rodrigues(a * th) * (H.hp_pushrod_out - Clf)')';
        B  = H.hp_bcr_pivot;
        nb = cross(H.hp_bcr_pushrod - B, H.hp_bcr_shock - B);  nb = nb / norm(nb);
        Lp = norm(H.hp_pushrod_out - H.hp_bcr_pushrod);
        g  = @(f) norm(Pk.hp_pushrod_out - (B + (rodrigues(nb * f) * (H.hp_bcr_pushrod - B)')')) - Lp;
        try
            phi(k) = fzero(g, phiPrev);
        catch
            phi(k) = NaN;
        end
        if isfinite(phi(k))
            Rb = rodrigues(nb * phi(k));
            Pk.hp_bcr_pushrod = B + (Rb * (H.hp_bcr_pushrod - B)')';
            Pk.hp_bcr_shock   = B + (Rb * (H.hp_bcr_shock   - B)')';
            shock = norm(Pk.hp_bcr_shock - H.hp_shock_chassis);
        end
    end
    P(k) = Pk;
    V(k, :) = [metrics(c, R, Pk, Q), shock, ok];
end

for i = 1:numel(names), S.(names{i}) = V(:, i); end
S.ok = logical(S.ok);
S.z = z;  S.s = s;
S.P = P;
S.R = Rall;


end


%% Local functions

function [x, ok] = newton(x, zk, sk, Q)
% Newton's method with a finite-difference Jacobian.
ok = false;
for it = 1:30
    f = residual(x, zk, sk, Q);
    if max(abs(f)) < 1e-9, ok = true; return; end
    J = zeros(6);  h = 1e-7;
    for j = 1:6
        e = zeros(6, 1);  e(j) = h;
        J(:, j) = (residual(x + e, zk, sk, Q) - f) / h;
    end
    x = x - J \ f;
end
ok = max(abs(residual(x, zk, sk, Q))) < 1e-6;
end

function f = residual(x, zk, sk, Q)
% Constraint errors [mm] for the upright pose x = [dc; rotation vector].
c = Q.c0' + x(1:3);  R = rodrigues(x(4:6));
U = c + R * Q.oU';  L = c + R * Q.oL';  T = c + R * Q.oT';
f = [norm(U - Q.Cuf') - Q.len(1);  norm(U - Q.Cur') - Q.len(2)
     norm(L - Q.Clf') - Q.len(3);  norm(L - Q.Clr') - Q.len(4)
     norm(T - Q.TI' - [0; sk; 0]) - Q.len(5)
     c(3) - Q.c0(3) - zk];
end

function m = metrics(c, R, Pk, Q)
% Alignment and steer axis quantities of one pose (as in qc_kinematics).
U = Pk.hp_upright_u;  L = Pk.hp_upright_l;  r = Q.r;
u  = (U - L) / norm(U - L);
ez = [0 0 1];
a  = R(:, 2)';
h  = cross(a, ez);  h = h / norm(h);
l  = cross(ez, h);
zg = c(3) - r * R(3, 3);
d  = -ez + (ez * a') * a;  d = d / norm(d);
CP = c + r * d;
G  = L + u * (zg   - L(3)) / u(3);
Kp = L + u * (c(3) - L(3)) / u(3);
nU = cross(Q.Cur - Q.Cuf, U - Q.Cuf);
nL = cross(Q.Clr - Q.Clf, L - Q.Clf);
A  = [nU(2) nU(3); nL(2) nL(3)];
b  = [nU * Q.Cuf' - nU(1) * c(1); nL * Q.Clf' - nL(1) * c(1)];
if rcond(A) > 1e-12
    IC = A \ b;
    flen = CP(2) - IC(1);
    fang = atan2d(IC(2) - zg, flen);
    rc   = (IC(2) - zg) * CP(2) / (CP(2) - IC(1));
else
    flen = Inf;  fang = 0;  rc = 0;
end
m = [atan2d(-h(2), h(1)), -asind(a(3)), atan2d(-u(1), u(3)), atan2d(-u(2), u(3)), ...
     (G - CP) * h', (CP - G) * l', (c - Kp) * l', (c - Kp) * h', flen, fang, rc, ...
     c - Q.c0, CP(1) - Q.c0(1), CP(2) - Q.c0(2)];
end

function R = rodrigues(w)
% Rotation matrix of the rotation vector w [rad].
t = norm(w);
if t < 1e-12, R = eye(3); return; end
k = w(:) / t;
K = [0 -k(3) k(2); k(3) 0 -k(1); -k(2) k(1) 0];
R = eye(3) + sin(t) * K + (1 - cos(t)) * K * K;
end
