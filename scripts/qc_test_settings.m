%% Test settings
%% Solver
TEST.sim.MaxStep = 1e-3;     % [s]
TEST.sim.RelTol  = 1e-5;
TEST.sim.dt      = 1e-3;     % [s] sample time of the input signals

%% Bump test (sine at the contact patch, rack at 0)
TEST.bump.amp  = 0.025;      % [m]
TEST.bump.freq = 0.5;        % [Hz]
TEST.bump.Tend = 5;          % [s]

%% Steering test (sine on the rack, road at 0)
TEST.steer.amp  = 0.010;     % [m]
TEST.steer.freq = 0.5;       % [Hz]
TEST.steer.Tend = 5;         % [s]

%% Kinematics sweep (slow wheel travel from rebound to bump)
TEST.kin.travel_mm = [-25 25];  % [mm] rebound, bump
TEST.kin.Tramp     = 2;         % [s] move from design to rebound
TEST.kin.Tsweep    = 20;        % [s] rebound to bump at constant speed

%% Plots
TEST.plot.style = 'light';      % 'light' = white background, 'dark' = black background