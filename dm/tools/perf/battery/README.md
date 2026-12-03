# Settings battery: finding the best launcher configuration for a game

A battery runs the Mac app's performance test ([the performance test in the Mac app](../../../../docs/development.md#the-performance-test-in-the-mac-app)) once or several times for each of a list of launcher configurations, on one build, and ranks them by picture quality, smoothness and memory risk. It was written for Ocarina of Time on an M3 Pro with 18 GB; the result is in [the report of 2026-12-02](../../../../docs/perf-reports/2026-12-02-ocarina-of-time-best-settings.md).

The scripts find the repository from their own location and test the app at `BATTERY_APP` (default `/Applications/Ocarina of Time.app`). They are tied to Ocarina of Time (title ID `0400486024DEC000` in `mkprelude.py` and in the commands below) and to the settings of its launcher: a record of the procedure and a starting point, not a general tool.

## What is here

| File | Role |
|---|---|
| `run_battery.py OUT CONFIGS ROUTES RUNS` | Runs each configuration of `CONFIGS` on each route of `ROUTES` (comma separated) `RUNS` times, through [`perf_versions.py run`](../perf_versions.py), and records a once-a-second sample file next to the reports. Writes `OUT/index.tsv` (`name`, `route`, report folder) |
| `analyse.py OUT [REF]` | A table from `OUT/index.tsv`: the median over the runs of each configuration and route, and the picture quality against the configuration `REF` ([`perf_quality.py`](../perf_quality.py)) |
| `base.env` | The launch environment every configuration starts from: 60 fps, handheld, Render scale 0.8888889 (1280x720), MetalFX as the game's upscaler, no final-image upscaling, no HDR, no filtering override, window mode, Metal 4 pipelines on, encode thread off, frame buffering off, memory cap 16 GB |
| `configs_screen.tsv`, `configs_fg.tsv`, `configs_final.tsv` | `name`, a tab, then `KEY=VALUE` pairs on top of `base.env`. The screening list, the frame-rate list and the finalists |
| `perf_support_override.tsv`, `mkprelude.py` | A shortened menu prelude for the route tables (below) |

## Method

1. **Conditions.** AC power (the report's `machine.power` says so; a run on battery is not kept), screen awake (run under `caffeinate -i`: a sleep failed two passes), no game running, macOS finished scanning a freshly installed app (XProtect), no other heavy work. Do not pause or kill system processes to make the Mac quieter; measure the noise instead (a base run at the start and one at the end, or the same base on two days).
2. **Build once.** Every configuration runs on the same installed app. A rebuild between runs makes them incomparable. The Mac builder reuses an old engine copy (`~/Library/Application Support/Bowshot/engine/<revision>-<version>`) even when the sources changed: delete it before a development build.
3. **Shorter routes.** The menu prelude of the route table (`dm/games/<id>/perf.tsv`) can be overridden by a `perf.tsv` in the game's support folder (`~/Library/Application Support/nxnative/<id>/perf/perf.tsv`). `perf_support_override.tsv` presses A at frames 1500, 1800 and 2100 and starts measuring at 2900 instead of 2000/2300/2600 and 3400, which shortens a run by about 500 frames. Shorter than that, the scene is wrong. **Delete the override when the battery is over**, it also changes the app's own performance tests.
4. **Screening.** One run of each configuration on three routes (`plain-run`, `gate-camera`, `village-camera`): enough to drop the clearly bad (Metal 4 off, frame buffering, encode thread, the game's upscaler, small render scales for a best-picture goal). Differences of 3 to 4 % are noise at one run.
5. **Finalists.** The configurations that can still win, 3 runs of each route, the median in the table. A run takes about 4.5 minutes for the three routes, so about 13.5 minutes per finalist. Take the finalists in one session; a name already in `index.tsv` is skipped and a route already complete on AC power is kept, so a stopped battery resumes.
6. **Reference and ranking.** Quality is measured against a reference configuration that is the best picture the settings can make (here 100 % + 16x, no final upscaling), so it is part of the same battery (`ref_s100_an16`). Add its lines and its `.env` to the finalists' `OUT` before `analyse.py`.
7. **Look at the pictures.** The metric does not tell sharp from over-sharpened: crop the same region from each configuration's `shot_*.png` and compare them by eye (the report has two montages).

## What the samples are

`run_battery.py` writes `OUT/<name>/<route>/util.tsv`, once a second: the epoch, the GPU's Device Utilization % (`ioreg` of `AGXAccelerator`), the host's pid and age (so a sample maps to the run's `@t_s`), the system's free-memory % (`kern.memorystatus_level`), memory-pressure level (`kern.memorystatus_vm_pressure_level`: 1 normal, 2 warning, 4 critical), swap used in MB (`vm.swapusage`) and the whole Mac's power draw in mW (`AppleSmartBattery` `SystemLoad`).

`analyse.py` columns: GPU p50 and p95 and frame p50 and p99 (ms, the measured segments, not the warm-up), over-budget frames, the game's peak memory in MiB (`DM_MEM_CAP_GB` exits the game at the cap), GPU utilization %, memory growth over the segments, the lowest free-memory % and the highest pressure level while the host ran, swap growth in MB, the Mac's mean power in W, red log lines, the frame rate, the power state. Then, for each configuration against the reference, SSIM and the fine-detail ratio.

How to read them:

- **GPU time and GPU utilization do not compare 30 and 60 fps**: the GPU lowers its clock at 30 fps and the host counts the time command buffers wait. Compare frame rates by the Mac's power draw.
- **Power varies by about 5 W between identical runs**; use it only for differences of 10 W or more.
- **SSIM does not discriminate**: two identical settings score about 0.8, the time of day drifts between runs. The detail ratio (mean step between neighbouring pixels against the reference) is less sensitive, but sharpening raises it above 1: a high value is not proof of more real detail.
- **Pressure level 2 on an 18 GB Mac is every run's**, so use the free-memory floor, the peak against the cap, the growth and the swap to separate configurations.

## Procedure, commands

```bash
D=$HOME/perf-battery   # any folder for the results (out_*) and logs; it is not in the repository
cp perf_support_override.tsv "$HOME/Library/Application Support/nxnative/0400486024DEC000/perf/perf.tsv"

# screening, then frame rate, then finalists
caffeinate -i python3 run_battery.py $D/out_screen configs_screen.tsv plain-run,gate-camera,village-camera 1
caffeinate -i python3 run_battery.py $D/out_fg     configs_fg.tsv     plain-run,gate-camera,village-camera 3
caffeinate -i python3 run_battery.py $D/out_final  configs_final.tsv  plain-run,gate-camera,village-camera 3

# reference lines for the quality column, then the table
grep -P '^ref_s100_an16\t' $D/out_screen/index.tsv >> $D/out_final/index.tsv
cp $D/out_screen/ref_s100_an16.env $D/out_final/
python3 analyse.py $D/out_final ref_s100_an16

rm "$HOME/Library/Application Support/nxnative/0400486024DEC000/perf/perf.tsv"
```

The reports themselves (`report.json`, `frames.tsv`, `shot_*.png`) stay where the test writes them, `~/Library/Application Support/nxnative/<id>/perf/reports/` (about 2.4 GB for this battery); `index.tsv` points at them by absolute path, and `analyse.py` needs them, so keep that folder until the battery is analysed.

## Pitfalls met

- A setting the host does not accept is dropped without a trace in the report: the launcher's settings list showed `DM_RENDER_SCALE=0.2777778` while the host kept the game's full size (below 0.5 it was refused until the fix). Check each run's effect (GPU time against the scale) and not only the report's settings.
- A ballast released by critical memory pressure leaves the runs after it unballasted (`run_ballast.sh` prints "released after N s (critical memory pressure)"): run those again.
- A rebuilt app between runs, or the builder's stale engine copy, makes runs incomparable (above).
- A "30 fps" run under `DM_DETCLOCK` ran at 60 fps until `DM_DETCLOCK_PACE` honoured the frame step cap (commit `fd1ba26`); a battery on an older build measures nothing at 30 fps.
- The same `DM_RENDER_SCALE` is not the same size on every engine (1.0 is the game's own size here, 1440x810 handheld; 0.8889 is 1280x720); compare by pixels, not by the value.
- Metal 4 pipelines off recompiles 36,872 pipelines at every start (722 s): a run takes 13 minutes per route.
- Unplugging the Mac or closing the lid during a run failed passes; the reports say `"power" : "AC power"` or not, and `run_battery.py` keeps only routes complete on AC.
- `ps -o etimes` does not exist on macOS (the sampler parses `etime`); complex `sed` patterns inside a zsh function once produced an empty `perf.tsv` and a looping run (use `mkprelude.py`); an unquoted heredoc runs the backticks of a report as commands (quote it: `<<'EOF'`).
- `village-camera` GPU time was bimodal (8.5 or 14 ms) in single-run screening and not tied to a setting; three runs settled it. The cause is not looked into.

## Not covered

HDR picture quality, Frame Generation latency and artefacts, the real full-screen picture and the picture-shape options other than 16:10, other Macs, other games. A Mac with 8 GB was not tested: the game's footprint was 12.6 to 14.2 GB on 18 GB here, part of which macOS can compress or swap.
