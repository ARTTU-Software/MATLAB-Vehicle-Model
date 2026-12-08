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
TEST.kin.travel_mm = [-25 25];  % [mm]rebound, bump
TEST.kin.Tramp     = 2;         % [s] move from design to rebound
TEST.kin.Tsweep    = 20;        % [s] rebound to bump at constant speed

%% Steering sweep (slow rack travel from lock to lock, road at 0)
TEST.ss.rack_mm      = 40;      % [mm]rack travel each side of centre
TEST.ss.Tramp        = 2;       % [s] move from centre to the first lock
TEST.ss.Tsweep       = 20;      % [s]lock to lock at constant speed
TEST.ss.c_mm_per_rev = 80;      % [mm] rack travel per steering wheel turn 
TEST.ss.wheelbase    = 1.575;   % [m]
TEST.ss.track        = 1.28;    % [m]front track

%% Plots
TEST.plot.style = 'light';     