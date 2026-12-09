# Balkans speed-profile search

Prepared 2026-11-04, Europe/Bucharest, for Windows / MATLAB R2026b.
Status: user explicitly approved continuation after diagnosed launcher interruption; prior short validation passed.

## User scope
Work only in Dev_Battery. Use the current Balkans event (flat CRG_Balkans_F),
the saved Default controller, native estimator, MFMbody tires and native driver.
Search only the seven speed-profile coefficients in the last section of
Libraries/Event/Scene/CRG_Balkans/data/CRG_Create_Balkans.m.
Keep blend_distance=10 m and decimation=1 fixed. No road/centerline regeneration,
workbook edits, controller tuning, tire changes, solver changes or original-model saves.
The baseline is a saved-file snapshot, not the user's unsaved MATLAB session.

## Objective and cases
Minimize actual simulated lap time among runs that complete exactly one lap
using the actual final-lap stop and no other stop request. Target <70 s if feasible.
This finite search identifies the best tested parameters; it cannot prove a global optimum.
33 initial full cases: R001 is the full-run memory pilot, then R002-R033.
After the initial cases, select the fastest feasible result and test one positive
and one negative local step for each of seven coefficients, within the reviewed
bounds. Skip duplicate/clipped configurations. At most 14 refinements (R034-R047).
No feasible initial case means no refinement; report the tested cases honestly.
Run all reviewed cases even if one beats 70 s. There is no execution-time guarantee.
Model-triggered safety stops are normal unsuccessful candidates; continue with
the next independent configuration. Diagnostic errors, interrupts and low-memory
abort fail the stage, cancel outstanding tasks and require review; no automatic retries.

| Coefficient | Baseline | Search bounds | Refinement step |
| --- | ---: | --- | ---: |
| diff_exp | 1.2 | 0.7 to 1.6 | 0.1 |
| diff_smooth | 8 | 3 to 15 | 2 |
| curv_smooth | 12 | 5 to 25 | 2 |
| lim_smooth | 20 | 5 to 61 | 4 |
| target_shape_smooth | 2 | 1 to 9 | 2 |
| vmax | 26 | 18 to 30 | 1 |
| vmin | 3 | 2.5 to 7 | 0.5 |

Speeds are m/s; smoothing spans are numbers of points; diff_exp is dimensionless.
Use the project's exact current curvature/speed equations. The smooth() function
handles the requested spans as in the original code; do not change its algorithm.
Native Maneuver.vGain=0.90 and off-path vMinTarget=4 m/s stay unchanged.

## Expanded initial run list (inputs, not simulation results)
| Run | diff_exp | diff_smooth | curv_smooth | lim_smooth | target_shape_smooth | vmax | vmin |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| R001 | 1.2 | 8 | 12 | 20 | 2 | 26 | 3 |
| R002 | 1 | 5 | 9 | 31 | 3 | 20 | 3 |
| R003 | 1.4 | 11 | 17 | 11 | 1 | 30 | 5 |
| R004 | 0.7 | 8 | 12 | 20 | 2 | 26 | 3 |
| R005 | 1.6 | 8 | 12 | 20 | 2 | 26 | 3 |
| R006 | 1.2 | 3 | 12 | 20 | 2 | 26 | 3 |
| R007 | 1.2 | 15 | 12 | 20 | 2 | 26 | 3 |
| R008 | 1.2 | 8 | 5 | 20 | 2 | 26 | 3 |
| R009 | 1.2 | 8 | 25 | 20 | 2 | 26 | 3 |
| R010 | 1.2 | 8 | 12 | 5 | 2 | 26 | 3 |
| R011 | 1.2 | 8 | 12 | 61 | 2 | 26 | 3 |
| R012 | 1.2 | 8 | 12 | 20 | 1 | 26 | 3 |
| R013 | 1.2 | 8 | 12 | 20 | 9 | 26 | 3 |
| R014 | 1.2 | 8 | 12 | 20 | 2 | 18 | 3 |
| R015 | 1.2 | 8 | 12 | 20 | 2 | 30 | 3 |
| R016 | 1.2 | 8 | 12 | 20 | 2 | 26 | 2.5 |
| R017 | 1.2 | 8 | 12 | 20 | 2 | 26 | 7 |
| R018 | 1.17 | 7 | 19 | 7 | 5 | 21.8 | 2.61 |
| R019 | 1.21 | 11 | 9 | 11 | 1 | 25.47 | 5.53 |
| R020 | 1.34 | 11 | 11 | 51 | 3 | 21.65 | 3.89 |
| R021 | 1.55 | 9 | 7 | 17 | 3 | 23.08 | 6.79 |
| R022 | 1.39 | 13 | 5 | 37 | 5 | 26.02 | 3.02 |
| R023 | 1.53 | 15 | 19 | 45 | 1 | 29.63 | 5.06 |
| R024 | 0.88 | 5 | 21 | 59 | 7 | 29.09 | 6.13 |
| R025 | 1.02 | 11 | 23 | 41 | 3 | 24.56 | 4.72 |
| R026 | 0.71 | 13 | 25 | 27 | 7 | 23.41 | 5.01 |
| R027 | 1.46 | 5 | 11 | 31 | 5 | 19.4 | 3.15 |
| R028 | 0.85 | 5 | 17 | 19 | 9 | 19.52 | 4.05 |
| R029 | 1.07 | 3 | 15 | 51 | 3 | 26.38 | 5.59 |
| R030 | 0.79 | 7 | 9 | 37 | 5 | 28.47 | 4.27 |
| R031 | 0.98 | 13 | 15 | 57 | 7 | 18.27 | 6.59 |
| R032 | 1.31 | 9 | 21 | 23 | 9 | 27.5 | 3.38 |
| R033 | 1.11 | 7 | 13 | 13 | 7 | 20.48 | 6.41 |

## Initialization and one-lap finish
Every process worker extracts a fresh private baseline under this study's .work.
Update MDatabase.CRG_Balkans_F.FSAE_Achilles.Trajectory in memory, then execute
the complete saved hyperlink: Vehicle.Chassis.Tire.class.Value='MFMbody';
sm_car_config_maneuver('sm_car','CRG Balkans').
The selector chooses flat CRG_Balkans_F for either Balkans alias.

Two source inconsistencies were found by saved-file inspection:
- The maneuver script uses the obsolete start_check_time_end_lap argument,
  while Check now exposes start_check_end_lap. Replace that argument name
  only in each temporary project copy, before startup.
- Check/Product6 is gated by Time_Lap_Final and compares nLap > Final_lap.
  Runtime short validation exposed a startup boundary increment of the counter.
  Retain native Final_lap=1, native > comparison and Time_Lap_Final=20 s.
  A physical lap finishes at the next boundary, with counter=2; independently
  require one trajectory length of unwrapped distance before accepting it.
  Disable the redundant lap-wrap finishing request
  with start_check_end_lap=10000 s so the final-lap request is the sole finish.
  Preserve every other native safety threshold and gate.

Verify after initialization: physical driver's vx constant and geometry arrays,
Maneuver profile, MFMbody tire, Default controller, Closed Loop driver, speed
gain/fallback, final-lap criterion, logging reduction and solver/mode identity.
Validation records startup counter values (0/1) and verifies small physical progress with no active stop.
Full-run acceptance additionally requires final counter=2 and unwrapped reference
distance within one driver-update allowance of exactly one trajectory length.
A pure final-lap flag without that distance evidence is an execution error,
not a successful lap. Simulated time starts at t=0 and includes launch/acceleration.
The native 200 s StopTime is a watchdog; reaching it never counts as a completed lap.

## Minimal evidence and exact output
Per the user's explicit logging change, SignalLogging=off, SaveOutput=off,
SaveTime=off, SaveState=off, SaveFinalState=off, LoggingToFile=off and
SimscapeLogType=none. Disable scope/ToFile/ToWorkspace sinks in each temporary copy.
No model-output arrays, signal datasets, streaming histories or plots are kept.
A study-owned, input-only Level-2 MATLAB S-function observes the eight actual
gated stop requests plus reference distance/counter. It has NO output ports,
keeps a fixed twenty-double work vector and accumulates unwrapped distance at
major steps. At termination it returns only final scalar metrics to the worker.
The observer does not feed back to the vehicle or alter solver/controller settings.
ReturnWorkspaceOutputs is used only for SimulationMetadata; out.who must be empty.
The original three trajectory plot sections are removed only in the copied source.

The only simulation-result deliverable is tables/run_results.csv:
| RunNumber | StopCondition | LapTime_s |
| --- | --- | --- |

Failed/incomplete laps have NaN lap time. Compact state records actual termination
time, final stop flags, unwrapped progress, memory, warnings count and parameters.
No SimulationOutput, signal traces, plot files or console transcripts are saved.
Labels come from actual stop requests; multiple requests disqualify a clean lap.

## Validation and full-stage approvals
First approval: ONE changed R002 configuration, 1.3 s, on ONE process worker.
Confirm licensed Parallel Computing Toolbox, worker isolation, initialization,
effective profile/finish settings, absence of plots and minimal signal extraction.
This cannot establish later safety behavior, a full lap or peak full-lap memory.
Present findings and stop for separate full-study approval.

Second approval: R001 full-run pilot first on ONE process worker. Measure Windows
worker process peak private memory/working set and sample free physical RAM.
Only then select concurrency using the larger of 2 GiB and 1.5 times measured
worker peak memory, reserve at least 6 GiB or 20% of physical RAM (whichever larger),
and cap by available physical cores / 2 and the process profile worker limit.
Recreate the pool at that size if needed; independent private projects/caches
prevent workers writing into one another's files. Retain the pilot as R001.
If only one worker fits, continue sequentially on that worker. Abort if free RAM
drops below 3 GiB. No more than the selected count runs concurrently.
No parallel mode or memory claim is considered verified until those stages pass.

## Inventory and baseline
Project-only saved inventory was refreshed and integrity verification passed:
104 saved project model/library records, 485 fingerprints, 4,209 sm_car blocks.
The old archive came from a different host/branch and was stale.
Installed MATLAB toolbox library definitions are outside this project-only
inventory; their 4,158 unresolved reference entries are explicit coverage gaps
(many are repeated standard-library block instances), not evidence that those
toolboxes are absent. Licensed dependency resolution and worker startup remain
short-validation checks. Opaque saved objects are not runtime verification.
Shared inventory stays in SimulationStudies/inventory/saved; no study-local copy.

Rerun: edit JSON and call rerun_study('prepare') to prepare a new dated study.
Initial preparation may use the current folder before state.mat exists.
Run stages require fresh MATLAB -batch processes and explicit current approvals.
After either stage, close only study-owned worker models/projects and remove the
stage's .work copies/cache/job files. Preserve earlier unrelated studies and
unsaved interactive MATLAB work.

## Corrected validation preparation
Prior attempt: ../2026-11-04_balkans-speed-profile/state.mat.
Its one-worker pool started, but the final plot-section source guard failed
BEFORE project startup, compilation or simulation. No simulated time elapsed.
The pool and temporary validation project were cleaned up. No automatic retry.
This new attempt replaces the end-anchor expression with explicit MATLAB section
boundaries, removes only the three named plotting sections, and checks the actual
saved source transformation during preparation. No simulation inputs or physics
are changed. Renewed approval is required for the same one-case 1.3 s validation.

## Windows source-writing correction
The second attempt reached project initialization but failed while parsing the
generated trajectory function; simulation did not start. The source writer used
Windows text mode on already-CRLF source, doubling carriage returns and breaking
MATLAB continuation statements. Both temporary source writes now use binary mode.
Preparation now writes the exact plot-free function to an isolated scratch file,
verifies an exact text round trip and runs MATLAB's parser on that generated file.
Only this study-owned scratch source is removed afterward. No original source,
equations, candidate values or simulation physics change. Renewed short-validation
approval is pending; neither a retry nor full execution occurs during preparation.

## Runtime lap-counter correction and authorized short retry
The windows-fix attempt reached 1.3 s and passed effective profile, geometry,
tire/controller/driver, logging and signal checks. Its final assertion failed
because startup lap counting did not stay zero. Restore the native > comparison
with Final_lap=1; short validation permits counter 0/1 only and records min/max,
initial/final counter and unwrapped progress. Full acceptance requires counter=2
AND exactly one physical trajectory length, without any other stop request.
Retain validation result metadata even on an assertion failure.
User explicitly approved runner-only fixes and retries at 1.3 s; that approval
applies to this retry only within that short duration, not full execution.

## Full pilot and user-authorized logging revision
The preceding full pilot ended with a low-speed stop and produced R001 only.
Its conservative memory gate then stopped the stage before further candidates.
The user explicitly requested model outputs and Signal logging off; this fresh
attempt changes collection to a bounded, input-only status observer. Revalidate
it for 1.3 s under the existing runner-fix authorization, then restart the
already-approved full study with a fresh R001 memory pilot; do not reuse the
old logging-on pilot to select concurrency or as a new-study result.

Memory policy clarification: retain the 1.5x measured peak budget for additional
workers. If that budget fits zero workers, retain the already-measured single
worker only when it fits the same >=6 GiB / 20% physical-RAM reserve plus 10%
peak-growth allowance. The 3 GiB low-memory abort remains. This avoids rejecting
a proven single-worker run solely because the extra-worker safety factor was
applied to it. If even one worker cannot fit, stop rather than change physics.
Full approval persists for the same candidate list and the user's logging-off
steering. First report the bounded-collector validation findings, then resume
full execution in a fresh process; no additional approval is inferred or needed.

## Logging-off configuration guard repair
The first no-logging attempt stopped in InitFcn before simulation. This revision
sets logging/output options directly on the isolated model as well as its
SimulationInput, uses character-vector parameter names, and retains nested
exception causes as compact failure metadata. A tiny 0.2 s runner-only probe
checks the observer and actual logging settings before another vehicle compile.
No vehicle physics or candidate values change; short retries remain authorized.

The 0.2 s isolated runner probe passed in accelerator mode: all master output/
logging settings off, empty SimulationOutput data namespace, correct scalar
distance/counter/stop packet. Master SignalLogging=off is the decisive logging
guard; any source-port markers are metadata only and cannot record signals.
The vehicle run also requires an empty output-data namespace. No source marker
is deliberately enabled by the study. Full study remains approved for restart
after the logging-off short vehicle validation passes.

## Explicit continuation after Codex session teardown

The user asked "Can you continue the study" after diagnosis showed that Codex
shut down the task session at 12:38:21 local time and terminated its attached
MATLAB command with exit -1. No full-run result or failure record was returned.
The prior attempt is retained unchanged in the no-logging-v2 sibling folder.
This continuation copies its exact baseline, inputs, wrapper and simulation
code, and retains the actual passed 1.3-second validation as provenance.
Only an independent launcher/status entry point is added; no simulation,
observer, solver, safety, physics or logging configuration changes.
All 3,835 original source hashes were verified unchanged before continuation.
Restart R001 as the full memory pilot; it previously had no completed result.
The new MATLAB batch is created by Windows WMI, outside Codex's process tree,
with a hidden window. No system scheduled task, console transcript, plots or
signal history is created. Compact launcher_status.json records only PID,
status, timestamps and an exception message if the launcher returns an error.
The user-approved 15-minute automation will follow this continuation folder.
