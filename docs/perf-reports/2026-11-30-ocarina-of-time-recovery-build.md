# Ocarina of Time on the recovery build: performance test report

Measured on 2026-11-30 with the Mac app's performance test ([the performance test in the Mac app](../development.md#the-performance-test-in-the-mac-app)), on an Apple M3 Pro, 18 GB, macOS 26.6 (the 0.1.4 and the 540p runs on AC power, the 720p runs of this build on battery: see the last section), with the settings of [the 0.1.1 and 0.1.4 report](2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4.md) (`dm/tools/perf/perf_common.env`: 60 fps, MetalFX, nothing else changed) except the render scale, which is the point of this report (below). The reports are in `2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data/` (`0.2.0-recovery-720p-run1` to `run3`, `0.2.0-recovery-540p-run1` to `run3`); the 0.1.4 and 0.2.0-beta-2 numbers are the ones of that report.

The build is branch `feature/mac-recovery` at the commit before frame generation (6bdabef): the engine of pull request 16 plus the packed shader library slices, the residency trickle and read-ahead of loads, 2,415 more prewarm rows (38,593 in the manifest) and the microphone leveler. Frame generation is not in this build and was not measured.

## The render scale is not the same size on both engines

The same value, `DM_RENDER_SCALE=0.6666667`, gave different sizes. The host log says what MetalFX was given:

| Build | Render scale | MetalFX input | Pixels |
|---|---|---|---|
| 0.1.4 | 0.6666667 | 1280x720 to 1920x1080 | 100 % |
| This build (and the beta, by its GPU times) | 0.6666667 | 960x540 to 1920x1080 | 56 % |
| This build | 0.8888889 | 1280x720 to 1920x1080 | 100 % |

In this engine 1.0 is the game's own size (1440x810 handheld), so 0.6667 is 960x540 (the "Potato" step) and 0.8889 is 720p. A first version of this report compared the 540p numbers with the 0.1.4's 720p ones and found the GPU 12 to 14 % lower: that was mostly the smaller picture, not a gain. **The comparison with 0.1.4 below is at 1280x720 on both** (0.8889 here), and the 540p runs are kept as a separate column. The beta was not run again at 720p (its app is gone), so its column is at 540p only.

3 runs of each route at each size, taken once macOS had finished scanning the newly installed app. Median of the runs; milliseconds, memory in MiB.

## Summary (both at 1280x720)

- **The GPU time is 2.6 to 5.4 % below 0.1.4**, not more: 13.96 against 14.34 ms running, 13.81 against 14.41 ms with the camera moving, 9.83 against 10.39 ms at the gate, 9.66 against 10.00 ms with the camera over the village.
- **The 99th percentile frame time is lower on `plain-run`**: 19.7 against 26.1 ms running and 20.9 against 30.9 ms with the camera moving (25 and 33 % lower). It is within 1.1 ms of 0.1.4 elsewhere (18.2 against 17.7 ms at the gate, 18.2 against 19.3 ms over the village). The longer prewarm may explain it; no run isolated that.
- **Memory is higher**: the peak is 1.6 to 1.8 GB (13 to 17 %) above 0.1.4 in every segment (13.3 against 11.6 GB with the camera moving). The shader library slices and the residency trickle show no memory gain on this Mac (18 GB); a gain where the memory cap is reached is not tested.
- **The frame time holds 60 fps**: median 16.75 to 17.11 ms on all routes (0.1.4: 16.66 to 16.71).
- **`village-camera` is not slower at equal size** (9.66 ms against 10.00 ms). The +37 % of the first version of this report (13.70 ms) was the 540p run: the same route costs more GPU at 960x540 than at 1280x720 here, while the other routes cost less. That is not explained and not looked into.
- **Red lines**: 2 of the 18 route runs logged some. Plain-run in 720p run 2 had 2 (`texture type mismatch`: a shader declares a 2D texture in slot 7, texture 850 is another type; the 0.1.4's logs have the same line 18 to 22 times a run), and gate-camera in 540p run 2 had 1 (`slow residency commit`: one commit of 1,960 pools, 575.5 MB, took 110.9 ms on the queue replay thread, which is the residency work this build changed). The first version of this report said no red line at all; that was wrong for the second. Every route ended well (status ok) in all 18 runs.

## Median per segment: 0.1.4 / this build at 720p / this build at 540p / beta at 540p

Each cell lists the four builds in that order.

| Route / segment | GPU p50 | GPU p95 | Frame p99 | Memory peak |
|---|---|---|---|---|
| plain-run / stand | 14.5 / 14.02 / 12.74 / 12.73 | 15.41 / 14.46 / 13.64 / 13.52 | 18.07 / 17.88 / 18.1 / 18.06 | 10906.5 / 12707.0 / 12537.0 / 12371.0 |
| plain-run / run | 14.34 / 13.96 / 12.69 / 12.69 | 15.29 / 14.53 / 13.61 / 13.59 | 26.11 / 19.71 / 23.67 / 21.36 | 11328.0 / 13054.0 / 12780.0 / 12700.0 |
| plain-run / camera | 14.41 / 13.81 / 12.43 / 12.42 | 16.26 / 15.05 / 13.61 / 13.67 | 30.92 / 20.87 / 19.44 / 21.26 | 11638.5 / 13328.0 / 12970.0 / 12866.5 |
| gate-camera / stand | 14.58 / 13.96 / 12.66 / 12.79 | 15.46 / 14.66 / 13.65 / 13.7 | 17.92 / 18.04 / 18.02 / 17.86 | 10900.0 / 12632.0 / 12237.0 / 12466.0 |
| gate-camera / camera | 10.39 / 9.83 / 8.65 / 8.73 | 14.11 / 13.66 / 12.26 / 12.57 | 17.66 / 18.24 / 18.99 / 23.68 | 11118.0 / 12918.0 / 12474.0 / 12724.0 |
| village-camera / stand | 11.54 / 11.12 / 9.73 / n/a | 12.26 / 11.51 / 10.45 / n/a | 17.41 / 18.06 / 18.75 / n/a | 10625.0 / 12348.0 / 12195.0 / n/a |
| village-camera / camera | 10.0 / 9.66 / 13.7 / n/a | 12.65 / 12.15 / 16.89 / n/a | 19.3 / 18.24 / 21.49 / n/a | 12052.0 / 13644.0 / 13114.0 / n/a |

The full table, with every measure and the lowest and highest run, is made by `dm/tools/perf/perf_compare.py` from the data files. A settings table prints with it: besides the render scale, the beta and this build list settings (HDR, Picture, Texture filtering, Controller layout) that 0.1.4 does not offer, all at their defaults.

## What this does and does not show

- The test measures rendering, memory and frame time on three short routes. It does not measure load times, the microphone leveler (audio and microphone are off in every test) or frame generation.
- 720p and 540p are the two sizes measured; another size, or Native, was not.
- **The 720p runs of this build were taken on battery power**: the reports say so (`machine.power`), and the charger was found unplugged afterwards. The 0.1.4 and the 540p runs were on AC power. The comparison of 720p with 0.1.4 above therefore differs in power state as well as in build; the effect of that was not measured, and a repeat on AC power has not been made. The first version of this report said all runs were on AC power; that was wrong for the 720p ones.
- The prewarm list is 4 to 5 times longer than 0.1.4's, and the build is correspondingly longer: 1 h 17 with shaders recompiled (33 min) and the pipeline archive (39 min).
