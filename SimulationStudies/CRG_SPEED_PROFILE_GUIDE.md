# Repeat the Balkans speed-profile search on another CRG track

Use this guide for a **closed circuit** in the `sm_car` project. The question is which tested speed profile completes one physical lap fastest without a safety stop. Lap time starts at simulation time zero and includes launch. A flying lap or a point-to-point course needs a different timing and finish rule.

**Start with the [completed Balkans study](studies/2026-11-04_balkans-speed-profile-detached/study_plan.md).** Its [inputs](studies/2026-11-04_balkans-speed-profile-detached/study_inputs.json), [MATLAB implementation](studies/2026-11-04_balkans-speed-profile-detached/code/) and [results](studies/2026-11-04_balkans-speed-profile-detached/tables/run_results.csv) belong together. The earlier attempts document fixes. Use the final detached study as the reference. Changing the track name in JSON alone will fail because the MATLAB code also checks the event, trajectory, driver and finish.

## 1. Fill in the new track before writing code

Copy this brief into the new study plan. Resolve names from the saved model and project sources. Do not derive them by changing the capitalization of a track name.

| What to record | New track | Balkans example |
| --- | --- | --- |
| Track and variant | ___ | Flat, no elevation |
| Create script and saved coefficients | ___ | `Libraries/Event/Scene/CRG_Balkans/data/CRG_Create_Balkans.m` |
| Trajectory generator input | ___ | `CRG_Balkans_f` |
| Destination in the base workspace | ___ | `MDatabase.CRG_Balkans_F.FSAE_Achilles.Trajectory` |
| Maneuver hyperlink, in order | ___ | Select `MFMbody`, then `sm_car_config_maneuver('sm_car','CRG Balkans')` |
| Reference length, start position and wrap convention | ___ | 836 m, counter advanced at startup |
| Driver, controller, estimator, tires, solver and mode | ___ | Closed Loop, Default, native estimator, MFMbody, ode23t, accelerator |
| Fixed geometry and driver settings | ___ | Blend 10 m, decimation 1, gain 0.90, fallback 4 m/s |
| Target and simulation time limit | ___ | Strictly under 70 s, 200 s watchdog |
| Host and execution mode | ___ | Windows, process workers sized after one pilot |

Use the [model guide](MODEL_WORKSPACE.md) and [workflow](WORKFLOW.md) for the current project rules. During authorized preparation, verify the saved inventory with the [inventory instructions](tools/README.md). Refresh stale or missing records and dependencies. Read the actual top-level maneuver hyperlink, its selector and the chosen track's trajectory source. Check whether the track uses these seven fields and the same units. If it loads a different database, generates a profile during selection or uses another driver, trace that path before adapting the runner.

**Keep the road fixed.** Read defaults from saved source. Calling a Create function without an output can regenerate road and STL files. Inspect its side effects even with an output. The search needs only the speed profile. Do not regenerate the centerline or change the workbook, controller, tires, physics, solver or safety thresholds to make a case finish.

## 2. Build the candidate list

Start from the new track's saved defaults. Choose bounds that include its baseline and suit its curvature, sampling interval and speed range. A smoothing span counts points, so the same span can cover different distances on two tracks. Keep spans positive integers and require finite values with `0 < vmin < vmax`. The table gives the original experiment and a worked result, not recommended limits for every track.

| Field | Role | Balkans baseline | Bounds | Local step | Winner R045 |
| --- | --- | ---: | ---: | ---: | ---: |
| `diff_exp` | Curvature response exponent | 1.2 | 0.7–1.6 | 0.1 | 0.98 |
| `diff_smooth` | Difference smoothing, points | 8 | 3–15 | 2 | 13 |
| `curv_smooth` | Curvature smoothing, points | 12 | 5–25 | 2 | 15 |
| `lim_smooth` | Speed-limit smoothing, points | 20 | 5–61 | 4 | 57 |
| `target_shape_smooth` | Final target smoothing, points | 2 | 1–9 | 2 | 7 |
| `vmax` | Profile maximum, m/s | 26 | 18–30 | 1 | 19.27 |
| `vmin` | Profile minimum, m/s | 3 | 2.5–7 | 0.5 | 6.59 |

Keep `blend_distance` and `decimation` at the new track's defaults. The profile minimum and the driver's off-path fallback are separate settings.

1. **R001** uses all seven native values. It doubles as the full-stage memory pilot.
2. **R002 and R003** are two joint settings, one conservative and one faster. Use the changed conservative case for short validation. It still gets a full run later.
3. **R004–R017** change one coefficient at a time to its lower and upper bounds. Reset the other six to baseline each time.
4. **R018–R033** explore combinations. For a reproducible 16-point stratified design, divide each field's range into 16 equal intervals, draw one value per interval and independently shuffle each field's 16 values before pairing them by row. Set and record the random seed, round spans, check bounds and remove or replace duplicates. Balkans used seed `20261104`. For exact historical values use the saved rows.
5. **Up to 14 refinements** follow the initial results. Freeze the fastest clean initial row. For each field, subtract and add one step while keeping the other six at that same center. Clip to bounds, round spans and skip duplicates. If there is no clean initial lap, stop without refinement. Finish every approved candidate even if the target is beaten early.

**Write the rows explicitly** in `study_inputs.json` under `candidates`, numbered consecutively from 1. The reader consumes these rows directly. Editing `seed`, `bounds` or `baseline` does not rebuild them. Verify R001 matches the baseline. Record the actual initial count and maximum refinement count. The original 33 + 14 design used at most 47 full cases, excluding validation.

## 3. Adapt a fresh study folder

Under `SimulationStudies/studies/<date>_<track>-speed-profile/`, start with the reference `rerun_study.m`, `study_inputs.json`, a rewritten `study_plan.md` and the relevant `code/` files. Keep this folder directly under `studies/` because preparation locates the project root by going up three levels. Leave the historical folder untouched. Do not copy its state, baseline archive, hashes, launcher records, approvals, results or work directories.

| File in the reference | What must change or be checked |
| --- | --- |
| `study_inputs.json`, `balkans_config.m` | Update name, maneuver, fixed values, search design, target, time limit and validation duration together. Replace hard-coded assertions with checks for the new track. |
| `balkans_prepare.m`, `rerun_study.m` | Point to the new Create script, verify numeric defaults and update function calls if renamed. Keep the saved inventory, baseline and scope checks. Ensure the plan describes the new cases before hashing. |
| `balkans_simulate_run.m` | Replace both trajectory calls, the database field and the complete maneuver sequence. Review startup patches, finish gates, length, tolerance and counter assumptions. |
| `balkans_check_inputs.m` | Verify the actual driver block paths and data after initialization. Update expected settings and checks that refer to the old 200 s limit. |
| `balkans_install_observer.m`, `balkans_observer_sfun.m` | Confirm signal sources, flag order, reference coordinate, wrap handling and counter semantics. Keep the observer read-only. |
| `balkans_run_stage.m` | Check validation row, operating system, process isolation, memory limits, refinement logic and CSV export. Keep the wrapper and function names consistent. |
| `balkans_detached_entry.m` | Omit for a directly managed batch. For detached execution, replace the historical approval text and paths. Never replay the old authorization. |

Search the new files for `Balkans`, `CRG_`, `FSAE_Achilles`, `836`, `200`, `10000` and the old approval note. Review each match individually. The [shared runner](runner/README.md) describes the project conventions. Its Constant Steer starter does not implement this CRG search.

### Generate the profile before selecting the maneuver

Each case starts in a fresh private copy of the saved baseline, with separate cache and code-generation directories. Check that the model and functions resolve inside it. In the following MATLAB pattern, `row` is one candidate and `cfg` is the adapted configuration. Replace the three placeholders and follow the new hyperlink's setup order.

```matlab
coeff = cfg.fixed;
for name = cfg.parameterNames
    coeff.(name) = row.(name);
end
trajectory = sm_car_trajectory_calc('<trajectory ID>', coeff);
db = evalin('base','MDatabase');
db.('<event field>').FSAE_Achilles.Trajectory = trajectory;
assignin('base','MDatabase',db);
% Apply the selected hyperlink's prerequisites here, including tire selection.
sm_car_config_maneuver('sm_car','<maneuver label>');
```

Replace `FSAE_Achilles` too if the vehicle entry differs. Generate the same track's baseline trajectory separately. Require finite speed, strictly increasing reference distance, and identical `x`, `y`, `z`, `aYaw` and `xTrajectory` arrays. After initialization, compare both `Maneuver.Trajectory` and the physical driver's resolved speed and geometry constants to the candidate. Balkans used `sm_car/Driver/Closed Loop/Maneuver/vx override/Constant5`. A callback can silently restore the old profile even when the JSON looks correct.

## 4. Prove one physical lap

Use the actual gated stop requests in the model's Check subsystem. The original observer read low speed, lateral deviation, lap-wrap finish, maximum speed, maximum distance, battery SOC, final lap and excessive roll, in that order. Verify the wiring on the current model. A generic `ModelStop` alone does not identify a cause.

On Balkans the counter went from 0 to 1 after only 3.763 m. The native `nLap > Final_lap` with `Final_lap = 1` and a 20 s gate therefore finished at counter 2. Changing the comparison to `>=` would have accepted a premature finish. For another track, check startup and the expected first real crossing. Check that the gate allows a legitimate fast lap and that the watchdog allows a slow lap.

- Derive length `L` from the selected reference coordinate. Balkans used `xTrajectory.Value(end)`. Check the origin and period before reusing this formula. Accumulate signed distance increments across the wrap so a boundary crossing does not erase progress.
- Accept a lap only for a normal model stop with the final-lap request alone, the expected final counter and `abs(progress_m - L) <= tolerance_m`. Balkans used `max(2, 0.15 * vmax)` metres, allowing for its driver update interval and initialization. Justify the tolerance for the new track.
- If the sole finish flag conflicts with distance or counter evidence, stop and inspect the setup. A safety request or competing flags disqualify the lap. Keep every observed cause. Reaching the watchdog is not a lap.
- Balkans corrected an obsolete mask argument in the private copy and postponed a redundant lap-wrap finish using `start_check_end_lap = 10000`. Apply neither change blindly. Verify which finish path is authoritative and preserve the safety gates.

For the same CSV-only design, switch off `SignalLogging`, `SaveOutput`, `SaveTime`, `SaveState`, `SaveFinalState` and `LoggingToFile`, set `SimscapeLogType` to `none` and disable recording sinks in the private copy. Check these settings after callbacks and require an empty `out.who`. The input-only observer kept 20 doubles and returned final scalar evidence at termination. Remove plotting sections only in the temporary trajectory function, preserving the equations. On Windows, preserve existing CRLF bytes and check the generated MATLAB syntax before execution.

## 5. Prepare, validate and run in separate stages

These commands assume the adapted Windows wrapper keeps the Balkans interface and MATLAB is on PATH. Replace the paths and approval placeholders. Run one stage at a time. The historical Windows runner uses Parallel Computing Toolbox even with one process worker. A sequential implementation is needed on macOS.

**Prepare.** In PowerShell, point to the new source folder. Preparation reads saved files and builds the snapshot without starting the vehicle model.

```powershell
$source = 'E:\Matlab\Dev_Battery\SimulationStudies\studies\<date>_<track>-speed-profile'
matlab -sd "$source" -batch "prepared = rerun_study('prepare'); disp(prepared)"
```

Use the **printed folder** for both remaining stages. With no existing state the reference prepares in place. Otherwise it creates a dated sibling. Check `baseline.zip`, `baseline_files.csv`, `state.mat`, the candidate rows and the plan. Review the target, finish proof, execution mode, validation duration, refinement rule and output format. Follow the workflow's preview rules unless explicitly waived. Balkans requested CSV only and waived plots and previews. After a scope change, prepare and review again.

**Validate after short-stage approval.** Run one representative changed row on one worker. Balkans used R002 for 1.3 simulated seconds. Confirm this duration is enough to observe initialization on the new track.

```powershell
$prepared = '<absolute folder printed by prepare>'
matlab -sd "$prepared" -batch "rerun_study('validation','<actual short-stage approval>')"
```

Require the intended short stop time, no stop flags, plausible startup progress and counter, correct event and physical driver inputs, unchanged geometry and solver, isolated paths and no stored samples. Present findings and warnings. This check cannot prove the finish or size full-run memory. Resolve failures before asking for separate full-stage approval.

**Run after full-stage approval.** Start one fresh batch from the same reviewed folder. The following is the direct launch option. Keep the host session alive until completion.

```powershell
matlab -sd "$prepared" -batch "rerun_study('full','<actual full-stage approval>')"
```

For a long unattended Windows run, the successful Balkans attempt instead used a hidden independent WMI `Win32_Process.Create` launcher with the prepared folder as working directory and an adapted entry function that recorded start, completion or failure. An earlier attached process died when its task session closed. **Choose one launch method.** Check the process tree and study status before any recovery. Never launch a second copy to check progress.

- Run R001 alone to its normal termination, even if a safety stop ends it early. Retain the result and measure peak private memory, working set and available physical RAM.
- The reference reserved the larger of 6 GiB and 20% of physical RAM, budgeted at least 2 GiB or 1.5 times measured peak per worker, and capped concurrency by half the physical cores and the pool limit. It retained one measured worker only if the reserve plus 10% growth headroom fit when the larger budget failed. Free RAM below 3 GiB aborted the stage. The 32 GiB Balkans machine selected one worker.
- Save each case independently. Continue after a normal safety stop. For a diagnostic error, interruption or low-memory abort, preserve the evidence and review before retrying. Do not mix rows from different baselines.
- Monitor the CSV and compact state. For detached execution also check `launcher_process.json`, `launcher_status.json` and worker activity. The launcher can say `starting` throughout execution. Use each case's own start time for wall-clock elapsed time. The observer exposes simulated seconds only at termination. CPU time cannot supply them.

## 6. Verify results and recover the winning settings

The result table is `tables/run_results.csv` with `RunNumber,StopCondition,LapTime_s`. Match one row per completed case to `state.results`. A failed lap gets `NaN` even if it stopped quickly. For a valid lap, `LapTime_s` equals `actualStop_s` in simulated seconds. The separate `elapsed_s` measures wall-clock simulation runtime. Rank only valid laps by increasing time and report how many beat the target strictly.

After the batch exits, run this in MATLAB from the prepared folder. The compact state contains the coefficients for refinement rows that were never in the initial JSON.

```matlab
S = load('state.mat','state','cfg');
assert(strcmp(S.state.status,'completed'), 'Study is incomplete.');
T = readtable(fullfile('tables','run_results.csv'));
assert(height(T) == numel(S.state.results));
assert(numel(unique(T.RunNumber)) == height(T));
valid = sortrows(T(isfinite(T.LapTime_s),:),'LapTime_s');
if isempty(valid)
    disp('No verified lap. Review stop causes before changing bounds.')
else
    best = S.state.bestRun;
    assert(best.completedLap && best.RunNumber == valid.RunNumber(1));
    assert(abs(best.actualStop_s - valid.LapTime_s(1)) < 1e-8);
    disp(valid)
    disp(best.parameters)
    disp(sum(valid.LapTime_s < S.cfg.targetLapTime_s))
end
```

**Worked Balkans example.** R031 was the fastest clean initial case at 71.195 s. R045 raised only its `vmax` from 18.27 to 19.27 m/s. The other six values stayed at R031. R045 finished at 68.682617 simulated seconds with only the final-lap flag, counter 2 and 835.002 m of progress against 836 m. The 0.998 m difference was inside the 2.891 m allowance. Of 47 runs, 16 completed clean laps and 4 beat 70 s. The remaining 31 stopped for lateral deviation (12), excessive roll (10) or low speed (9). This establishes the best **tested** configuration.

Verify the original source hashes, actual exports and absence of unexpected logs before removing study-owned temporary files. Retain the baseline, plan, inputs, code, compact state and CSV. To adopt a winner, make a separately requested edit to only the seven assignments in the new track's Create script. Check how that track refreshes its stored trajectory before expecting the driver to use the new values. The search itself leaves project defaults alone.

## Reusable request for the next track

> Prepare a one-lap speed-profile search for **[track and variant]** in Dev_Battery using this guide and the completed detached Balkans study. Use **[target] simulated seconds** as the target and **[execution mode]** on **[host]**. Verify the current maneuver, trajectory source, geometry and lap-count logic. Show me the proposed bounds, expanded candidates, refinement rule, watchdog and short validation case. Keep native safety settings and physics. Use the three-column CSV and compact scalar evidence only, with no plots, previews or saved waveforms. Stop after preparation for my short-validation approval, then show its findings before asking for full execution. Leave the original Create script unchanged until I select a winner.
