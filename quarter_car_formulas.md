# Quarter Car (New QC) – Formulas used in the simulations



## 0. Conventions

| Item | Convention |
|---|---|
| Axes | x forward, y left, z up (front-left corner, `side = +1`; right corner `side = -1`) |
| Units | Excel in m; plots and tables in mm and deg |
| Wheel travel | z = vertical displacement of the wheel centre, + = bump (compression) |
| Rack travel | s, + = rack moves to +y (left) |
| Toe | + = toe-in |
| Camber | + = top of the wheel outward |
| Caster | + = steer axis top rearward |
| KPI | + = steer axis top inboard |
| Scrub radius | + = steer axis meets the ground inboard of the contact patch |
| Steer angle | δ = −toe (left wheel); + = steering to the left |

---

## 1. Inputs (test rig)

### 1.1 Road / contact patch input
The chassis is fixed to the world (shaker rig). The contact patch is driven vertically:

$$z_{CP}(t) = z_{road}(t) + 0.025\ \text{m}$$

(the 0.025 m bias puts the tyre at the design position at t = 0).

### 1.2 Bump test (dynamic, `plot_with_tie_rod.m`)
$$z_{road}(t) = A \sin(2\pi f t), \qquad A = 0.025\ \text{m},\ f = 0.5\ \text{Hz},\ T = 5\ \text{s}$$

### 1.3 Steering test (dynamic, `run_steering_test.m`)
$$s(t) = A_s \sin(2\pi f t), \qquad A_s = 0.010\ \text{m},\ f = 0.5\ \text{Hz},\ z_{road}=0$$

### 1.4 Quasi-static sweeps (`run_kinematics_test.m`, `run_steering_sweep.m`)
Smooth cosine ramp to the start point, then a constant-speed linear sweep:

$$
q(t)=\begin{cases}
q_0\,\dfrac{1-\cos(\pi t/T_{ramp})}{2}, & 0\le t<T_{ramp}\\[6pt]
q_0 + (q_1-q_0)\,\dfrac{t-T_{ramp}}{T_{sweep}}, & T_{ramp}\le t\le T_{ramp}+T_{sweep}
\end{cases}
$$

| Sweep | q | q₀ → q₁ | T_ramp | T_sweep | Speed |
|---|---|---|---|---|---|
| Wheel travel | z | −25 → +25 mm | 2 s | 20 s | 2.5 mm/s |
| Steering | s | −40 → +40 mm | 2 s | 20 s | 4 mm/s |

**Why slow (quasi-static):** at constant speed v the damper force is constant,

$$F_{damper} = c\,\dot x = c\,v = \text{const} \;\Rightarrow\; \frac{dF_{damper}}{dz}=0,$$

so the slopes (rates, gains) are purely kinematic/elastic, and the inertia forces $m\ddot z \approx 0$. This matches Adams parallel wheel travel (fixed body, negligible inertia).

### 1.5 Solver settings
MaxStep = 1e-3 s, RelTol = 1e-5, logging dt = 1e-3 s.

---

## 2. Rigid-body pose of the upright

Upright + wheel = one rigid body. With c = body origin (midpoint of the ball joints) and R = rotation matrix (world ← upright):

$$\mathbf P(t) = \mathbf c(t) + \mathbf R(t)\,(\mathbf P_{design} - \mathbf c_{design})$$

This gives every point on the upright (ball joints UBJ/LBJ, tie rod outer TO, wheel centre W, pushrod outer) at any time.

Rotation from an axis-angle vector **θ** (Rodrigues), with k = θ/|θ|, K = [k]ₓ:

$$\mathbf R = \mathbf I + \sin\theta\,\mathbf K + (1-\cos\theta)\,\mathbf K^2$$

---

## 3. Analytic kinematics solver (`qc_solve.m`)

Unknowns: x = [θ (3), Δc (3)]. Six constraints (link lengths stay constant):

$$
\begin{aligned}
&|U - C_{uf}| = \ell_{uf}, \quad |U - C_{ur}| = \ell_{ur} &&\text{(upper wishbone)}\\
&|L - C_{lf}| = \ell_{lf}, \quad |L - C_{lr}| = \ell_{lr} &&\text{(lower wishbone)}\\
&|TO - (TI + [0\ s\ 0])| = \ell_{tr} &&\text{(tie rod + rack)}\\
&c_z - c_{0,z} = z &&\text{(imposed travel)}
\end{aligned}
$$

Newton iteration with a finite-difference Jacobian (h = 1e-7):

$$\mathbf x_{k+1} = \mathbf x_k - \mathbf J^{-1}\mathbf f(\mathbf x_k), \qquad J_{ij}=\frac{f_i(\mathbf x+h\mathbf e_j)-f_i(\mathbf x)}{h}$$

Continuation: each pose starts from the previous solution. Converged when max|f| < 1e-10 mm (≈ 0.17 ms per pose).

### 3.1 Pushrod and rocker (bellcrank)
- The pushrod outer point rotates with the lower wishbone about the axis $C_{lf}C_{lr}$ (angle from the new LBJ position).
- The rocker rotates by angle φ about the normal of its plane:
$$\mathbf n = \frac{(B_{push}-B_{piv})\times(B_{shock}-B_{piv})}{|\dots|}$$
- φ is found with `fzero` so that the pushrod length stays constant:
$$|B_{push}(\varphi) - P_{out}| = \ell_{pushrod}$$
- Shock length: $\ell_{shock} = |B_{shock}(\varphi) - S_{chassis}|$

---

## 4. Kinematic metrics (`qc_kinematics.m` / `qc_solve.m`)

### 4.1 Basic vectors
| Quantity | Formula |
|---|---|
| Steer axis | $\mathbf u = \dfrac{UBJ - LBJ}{\lVert UBJ - LBJ\rVert}$ |
| Spin axis (outward) | $\mathbf a = side\cdot \mathbf R_{(:,2)}$ |
| Heading | $\mathbf h = side\cdot(\mathbf a \times \mathbf e_z)$, normalised |
| Lateral outward | $\mathbf l = side\cdot(\mathbf e_z \times \mathbf h)$ |
| Ground height | $z_g = W_z - r\,R_{33}$ |
| Contact patch | $CP = W + r\,\dfrac{-\mathbf e_z + (\mathbf e_z\cdot\mathbf a)\mathbf a}{\lVert\dots\rVert}$ |
| Steer axis ground point | $G = LBJ + t\,\mathbf u,\quad t=\dfrac{z_g - LBJ_z}{u_z}$ |
| Kingpin point at hub height | $K_p = LBJ + t'\mathbf u,\quad t'=\dfrac{W_z - LBJ_z}{u_z}$ |

### 4.2 Alignment angles
$$\text{toe} = side\cdot\arctan\frac{a_x}{a_y}\ (\text{left: } \arctan2(a_x,a_y))$$
$$\text{camber} = \arctan\frac{-a_z}{\sqrt{a_x^2+a_y^2}}$$
$$\text{caster} = \arctan\frac{-u_x}{u_z}, \qquad \text{KPI} = \arctan\frac{-side\cdot u_y}{u_z}$$

### 4.3 Steer-axis offsets
| Quantity | Formula |
|---|---|
| Mechanical trail | $t = (G - CP)\cdot\mathbf h$ |
| Scrub radius | $r_s = (CP - G)\cdot\mathbf l$ |
| Steer axis offset (at hub) | $(W - K_p)\cdot\mathbf l$ |
| Hub lead | $(W - K_p)\cdot\mathbf h$ |

### 4.4 Front view swing arm (FVSA) and roll centre
- Wishbone planes cut by the plane x = W_x → two lines in the y–z plane; their intersection is the instant centre IC.
- FVSA length: $\lVert IC - CP\rVert_{yz}$ (+ = IC inboard)
- FVSA angle: $\arctan\dfrac{IC_z - z_g}{|IC_y - CP_y|}$ (+ = IC above ground)
- Roll centre (2 corners): intersection of the lines $CP_L$–$IC_L$ and $CP_R$–$IC_R$. For one corner, the line $CP$–$IC$ is evaluated at the centreline y = 0.

### 4.5 Gains (slopes vs wheel travel)
$$\text{camber gain} = \frac{d\,\text{camber}}{dz}\ [\text{deg/mm}], \qquad \text{bump steer} = \frac{d\,\text{toe}}{dz}\ [\text{deg/mm}]$$
$$\text{track change} = \Delta W_y,\ \ \text{wheelbase change} = \Delta W_x$$

Slopes = linear fit over |z| ≤ 10 mm, or `gradient` for the curves.

---

## 5. Rates and forces

### 5.1 Motion ratio
$$MR = \frac{d\ell_{shock}}{dz_{wc}}$$
(MR drops with travel: ≈ −0.002 /mm with the 630 N preload.)

### 5.2 Spring
$$F_{spring} = k_s\,(\ell_{free} - \ell_{shock}), \qquad k_s = 78\,807\ \text{N/m},\ \ell_{free}=0.185697\ \text{m}$$
$$F_{damper} = c_d\,\dot\ell_{shock}, \qquad c_d = 4000\ \text{N s/m}$$

### 5.3 Wheel rate
Virtual work (spring force projected to the wheel):

$$F_{wheel} = MR\cdot F_{spring} \;\Rightarrow\; k_w = \frac{dF_{wheel}}{dz} = k_s\,MR^2 + F_{spring}\,\frac{dMR}{dz}$$

So $k_w \ne k_s MR^2$ when MR changes with travel (30.5 N/mm simulated vs 31.9 N/mm from $k_sMR^2$).

Spring rate at the wheel (first term only): $k_s\,MR^2$.

From the simulation (quasi-static):
$$k_w = \frac{dF_z}{dz}$$

From the dynamic bump test (damper separated), least-squares fit over |x| ≤ 10 mm, t > 1 s:
$$F_z = F_0 + k\,x + c\,\dot x$$

### 5.4 Ride rate (tyre in series)
$$k_{ride} = \frac{k_w\,k_t}{k_w + k_t}, \qquad k_t = 77\,858.6\ \text{N/m}$$

### 5.5 Vertical load
$F_z$ = Transform/force sensor at the contact patch (`Fz_contact`) = Adams "Vertical Input at Jack".

---

## 6. Steering sweep (`run_steering_sweep.m`)

### 6.1 Steer angles of both wheels (mirroring)
Only the left corner is simulated. The right wheel is the mirror image with the rack reversed:

$$\delta_L(s) = -\text{toe}_L(s), \qquad \delta_R(s) = -\delta_L(-s)$$

### 6.2 Steering wheel angle and ratio
$$\delta_{sw} = \frac{s}{c}\cdot 360^\circ, \qquad c = 80\ \text{mm/rev (rack c-factor)}$$
$$i_{steer} = \frac{\delta_{sw}}{(\delta_L+\delta_R)/2}$$

### 6.3 Ackermann
Ideal (100 %) Ackermann, wheelbase L = 1575 mm, track T = 1280 mm:

$$\cot\delta_{o,ideal} - \cot\delta_i = \frac{T}{L} \;\Rightarrow\; \delta_{o,ideal} = \operatorname{arccot}\!\left(\cot\delta_i + \frac{T}{L}\right)$$

Percentage Ackermann:

$$\text{Ack}\,[\%] = \frac{\delta_i - \delta_o}{\delta_i - \delta_{o,ideal}}\cdot 100$$

- 100 % = ideal Ackermann, 0 % = parallel steer, < 0 = anti-Ackermann (outer wheel steers more).
- Inner wheel = the wheel on the side of the turn (left wheel when δ > 0).

### 6.4 Turning diameter (outer wheel, kinematic)
$$D_{turn} = \frac{2L}{\sin\delta_o}$$

### 6.5 Effect of the steering arm (front rack)
Moving `hp_tierod_out` outward (relative to the steer axis at tie rod height) increases Ackermann:
+5 mm ≈ +6 %, +10 mm ≈ +16 %, +15 mm ≈ +25 % (geometric estimate).

---

## 7. Hardpoint Editor (roll and right corner)

Roll angle φ with bump z and half track T/2:

$$z_L = z - \frac{T}{2}\tan\varphi, \qquad z_R = z + \frac{T}{2}\tan\varphi$$

Right corner = mirrored left solve with the rack reversed:

$$\mathbf R_{right} = \mathbf M\,\mathbf R\,\mathbf M, \qquad \mathbf M = \operatorname{diag}(1,-1,1)$$

Roll centre = intersection of the two $CP$–$IC$ lines (Section 4.4).

---

## 8. Validation summary (New QC vs Old QC, 17 Nov 2026)

| Quantity | New QC | Old QC (main model) |
|---|---|---|
| Camber gain [deg/mm] | −0.04095 | −0.0411 |
| Bump steer [deg/mm] | 0.00506 | 0.00483 |
| Motion ratio [–] | 0.6323 | 0.6358 |
| Wheel rate [N/mm] | 30.47 | 30.45 |
| Spring rate at wheel [N/mm] | 50.05 | 50.07 |

`qc_solve` vs Simscape: toe and camber match within numerical noise on both sweeps.
