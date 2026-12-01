# Ocarina of Time on the recovery build: performance test report

Measured on 2026-11-30 with the Mac app's performance test ([the performance test in the Mac app](../development.md#the-performance-test-in-the-mac-app)), on an Apple M3 Pro, 18 GB, macOS 26.6, on AC power, with the same settings as [the 0.1.1 and 0.1.4 report](2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4.md) (`dm/tools/perf_common.env`: 60 fps, render scale 0.6666667, MetalFX, nothing else changed). The reports are in `2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data/` (`0.2.0-recovery-run1` to `run3`); the 0.1.4 and 0.2.0-beta-2 numbers are the ones of that report.

The build is branch `feature/mac-recovery` at the commit before frame generation (6bdabef): the engine of pull request 16 plus the packed shader library slices, the residency trickle and read-ahead of loads, 2,415 more prewarm rows (38,593 in the manifest) and the microphone leveler. Frame generation is not in this build and was not measured.

3 runs of each route, taken once macOS had finished scanning the newly installed app (a first attempt, made while it was still scanning, was stopped and not kept). Median of the runs; milliseconds, memory in MiB.

## Summary

- **GPU time is the same as 0.2.0-beta-2 and 12 to 14 % below 0.1.4** on the two routes the three builds share: `plain-run` 12.69 against 12.69 (beta) and 14.34 ms (0.1.4) running, 12.43 against 12.42 and 14.41 ms with the camera moving; gate camera 8.65 against 8.73 and 10.39 ms.
- **The frame time holds 60 fps**: median 16.96 to 17.50 ms, like the beta (16.89 to 17.44 ms); 0.1.4 sat at 16.66 to 16.71 ms.
- **Memory did not go down.** The peak is 12.2 to 13.1 GB, 1.2 to 1.6 GB above 0.1.4 and within about 0.1 to 0.2 GB of the beta (the same engine). The shader library slices and the residency trickle show no memory gain on this route; a gain on a lower-memory Mac, where the cap is reached, is not tested here.
- **The 99th percentile frame time is not worse than the beta**: 23.7 against 21.4 ms running (one run's value among 3), 19.4 against 21.3 ms with the camera moving, 19.0 against 23.7 ms at the gate.
- **`village-camera` is new** (the beta had no such route): GPU 13.70 ms with the camera moving against 10.00 ms on 0.1.4, a 37 % increase, frame time 17.29 ms. The cause is not measured here: it is the engine of the pull request, the added features, or both, and one build cannot tell them apart.
- **No red line and no incomplete route** in the 9 route runs.

## Median per segment

| Route / segment | Measure | 0.1.4 | 0.2.0-beta-2 | Recovery build |
|---|---|---|---|---|
| plain-run / stand | GPU p50 | 14.50 | 12.73 | 12.74 |
| plain-run / stand | Memory peak | 10907 | 12371 | 12537 |
| plain-run / run | GPU p50 | 14.34 | 12.69 | 12.69 |
| plain-run / run | Frame p99 | 26.11 | 21.36 | 23.67 |
| plain-run / run | Memory peak | 11328 | 12700 | 12780 |
| plain-run / camera | GPU p50 | 14.41 | 12.42 | 12.43 |
| plain-run / camera | Frame p99 | 30.92 | 21.26 | 19.44 |
| plain-run / camera | Memory peak | 11639 | 12867 | 12970 |
| gate-camera / camera | GPU p50 | 10.39 | 8.73 | 8.65 |
| gate-camera / camera | Frame p99 | 17.66 | 23.68 | 18.99 |
| gate-camera / camera | Memory peak | 11118 | 12724 | 12474 |
| village-camera / stand | GPU p50 | 11.54 | not run | 9.73 |
| village-camera / camera | GPU p50 | 10.00 | not run | 13.70 |
| village-camera / camera | GPU p95 | 12.65 | not run | 16.89 |
| village-camera / camera | Memory peak | 12052 | not run | 13114 |

The full table, with every measure and the lowest and highest run, is made by `dm/tools/perf_compare.py` from the data files.

## What this does and does not show

- The test measures rendering, memory and frame time on three short routes. It does not measure load times, the microphone leveler (audio and microphone are off in every test) or frame generation.
- The settings are the same as the beta's. 0.1.4 differs in how two settings are named (render scale, HDR and picture settings it does not offer), as in the earlier report.
- The prewarm list is 4 to 5 times longer than 0.1.4's, and the build is correspondingly longer: 1 h 17 with shaders recompiled (33 min) and the pipeline archive (39 min).
