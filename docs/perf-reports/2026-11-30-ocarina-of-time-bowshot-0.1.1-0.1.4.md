# Ocarina of Time on Bowshot 0.1.1 and 0.1.4: performance test report

Measured on 2026-11-30 with the Mac app's performance test ([the performance test in the Mac app](../development.md#the-performance-test-in-the-mac-app), [Ocarina of Time's note](../../dm/games/0400486024DEC000/README.md#performance-test)). The raw reports are listed under [Data](#data).

## Summary

- **0.1.1 and 0.1.4 perform the same.** In every segment the median GPU time differs by 1.7 % or less (14.54 against 14.50 ms standing, 14.36 against 14.34 ms running, 10.22 against 10.39 ms at the gate, 10.01 against 10.00 ms in the village) and the memory peak by 1 % or less. Both are built on the same engine revision (`bowshot-0.1.0-nxnative-8c94bd1e`) and the same shader chain (`e52917b72fcf`), so no difference was expected, and none was found.
- **The 99th percentile frame time is the one number that moved between them,** in the first two segments of `plain-run`: 21.6 against 18.1 ms standing (the ranges, 21.3 to 22.6 and 18.0 to 19.6 ms, do not overlap), and 42.5 against 30.9 ms with the camera turning (the ranges overlap). Three runs of 300 to 500 frames each give a noisy 99th percentile, so this is an observation. The cause is not known.
- **Both versions hold 60 fps** at these settings (median frame time 16.64 to 16.73 ms) with the GPU at 10 to 14.6 ms of the 16.7 ms.
- **A reference build, 0.2.0-beta-2, used less GPU time and more memory:** the median GPU time of `plain-run` was 12.4 to 12.7 ms against 14.3 to 14.5 ms (12 to 14 % less), 8.7 against 10.2 to 10.4 ms for the gate camera (15 to 16 % less), and the memory peak 12.4 to 12.9 GB against 10.9 to 11.6 GB. That build is **not** a version of the series. It is the owner's own local build (Bowshot `0.2.0-beta-2`, engine revision `8c94bd1e`, shader chain `b2e6e3d5287f`), measured earlier the same day with the app's own defaults (which equal the values below) and not in the same batch. It no longer exists, so it cannot be measured again. Take it as an indication, not as a measurement made under the same conditions.

## What was run

- **Mac:** Apple M3 Pro (11 cores, 18 GB), macOS 26.6, on AC power, thermal state nominal, Low Power Mode off.
- **Builds:** each version was built by its own `scripts/bowshot_build.sh` at its tag (`v0.1.1`, `v0.1.4`) from the maintainer's own game dump, into one shared build folder (the game's extracted files and, for the same shader chain, the compiled shaders are reused). The 0.1.1 script writes to a folder called `Bowshot-local`, which was pointed at the shared folder for this build (a change to a scratch copy of the script, not to the repository).
- **Launcher under test:** neither version has the performance test, so the launcher of the branch that adds it (`dm/mac/launcher.c`, `PerfTest.swift`) was put around each version's own `dmhost` and resources, with the same reference saves. The host, the shader libraries, the rewritten modules and the version's own `launcher.json` and `env.txt` are the version's.
- **Routes** ([`perf.tsv`](../../dm/games/0400486024DEC000/perf.tsv)): `plain-run` (adult Link at dusk in Hyrule Field: 300 frames standing as a warm-up, 700 frames running along the road, 500 frames standing with the camera turning), `gate-camera` (the gate of Hyrule Field at sunset: warm-up, then 800 frames of camera turning) and `village-camera` (the gate of Kakariko Village in daylight: warm-up, then 800 frames of camera turning). Every input is in frames under `DM_DETCLOCK=16666667` with `DM_DETCLOCK_PACE=1`, from a copy of the maintainer's own save of each place (the saves are not in the repository). Each repetition is one launch of the host per route.
- **Settings:** the same values in every run, set in the launch environment so they win over each version's own defaults: 60 fps, render scale `0.6666667`, dynamic resolution off, handheld console mode, upscaling standard, the game's upscaler MetalFX, HDR off, texture filtering default, picture fit, 16:9, frame buffering off, Metal 4 pipelines on, pipeline prebuild on, encode thread off, Texture Memory Saver off, Hold frames when late off, performance HUD off, language `en-US`, `DM_TEX_RELEASE=0`, `DM_GUEST_FILE=0`, `DM_FOCUS_KEEP=1`, `DM_PRESENT_INTERVAL=display`, `DM_MEM_CAP_GB=16`. Audio, microphone and cloud saves were off. Each run's log says `3D views rendered at 0.67 of the game's size` with a 1920x1080 crop in a 2560x1440 window, in both versions. A setting a version's launcher does not offer is listed below. The switch still reaches the host through the environment; whether each version's host reads it was not checked.
- **Repetitions:** three for each of 0.1.1 and 0.1.4; six reports for the reference build (five of `plain-run`, one of `plain-run` and `gate-camera`). A table cell is the median of the runs with the lowest and highest in brackets.

## Results

| Build | Runs | Mac | Bowshot in the report |
|---|---|---|---|
| 0.1.1 | 3 | Apple M3 Pro, 18 GB, Version 26.6 (Build 25G72), AC power | n/a |
| 0.1.4 | 3 | Apple M3 Pro, 18 GB, Version 26.6 (Build 25G72), AC power | n/a |
| 0.2.0-beta-2 (reference) | 6 | Apple M3 Pro, 18 GB, Version 26.6 (Build 25G72), AC power | n/a |

Settings that differ between the builds (every other setting is the same):

- Controller layout: 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = Nintendo Switch
- Dynamic resolution: 0.1.1 = Off, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = not offered
- Dynamic resolution (100 % render scale only): 0.1.1 = not offered, 0.1.4 = Off, 0.2.0-beta-2 (reference) = Off
- HDR: 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = Off
- Picture: 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = Fit
- Picture shape: 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = 16:9 (Switch)
- Render scale: 0.1.1 = 0.6666667, 0.1.4 = 0.6666667, 0.2.0-beta-2 (reference) = not offered
- Render scale (before upscale): 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = 0.6666667
- Texture filtering: 0.1.1 = not offered, 0.1.4 = not offered, 0.2.0-beta-2 (reference) = Game default

## plain-run

| Segment | Measure | 0.1.1 | 0.1.4 | 0.2.0-beta-2 (reference) |
|---|---|---|---|---|
| stand | GPU p50 (ms) | 14.54 (14.52 to 14.55) | 14.5 (14.47 to 14.55) | 12.73 (12.7 to 12.79) |
| stand | GPU p95 (ms) | 15.44 (15.36 to 15.51) | 15.41 (15.4 to 15.43) | 13.52 (13.49 to 13.62) |
| stand | Frame p50 (ms) | 16.66 (16.66 to 16.66) | 16.66 (16.66 to 16.66) | 17.04 (17.02 to 17.06) |
| stand | Frame p99 (ms) | 21.61 (21.27 to 22.61) | 18.07 (18.0 to 19.62) | 18.06 (17.94 to 18.15) |
| stand | Memory peak (MiB) | 10995.0 (10946.0 to 11044.0) | 10906.5 (10848.0 to 10965.0) | 12371.0 (12231.0 to 12560.0) |
| run | GPU p50 (ms) | 14.36 (14.32 to 14.4) | 14.34 (14.31 to 14.34) | 12.69 (12.67 to 12.75) |
| run | GPU p95 (ms) | 15.35 (15.34 to 15.36) | 15.29 (15.27 to 15.34) | 13.59 (13.5 to 13.67) |
| run | Frame p50 (ms) | 16.67 (16.64 to 16.67) | 16.67 (16.65 to 16.67) | 17.02 (17.01 to 17.03) |
| run | Frame p99 (ms) | 22.66 (22.6 to 24.01) | 26.11 (22.42 to 28.47) | 21.36 (19.53 to 24.13) |
| run | Memory peak (MiB) | 11307.5 (11291.0 to 11324.0) | 11328.0 (11282.0 to 11374.0) | 12700.0 (12623.0 to 12863.0) |
| camera | GPU p50 (ms) | 14.36 (14.28 to 14.39) | 14.41 (14.4 to 14.5) | 12.42 (12.36 to 12.53) |
| camera | GPU p95 (ms) | 16.29 (16.22 to 16.39) | 16.26 (16.08 to 16.28) | 13.67 (13.59 to 13.72) |
| camera | Frame p50 (ms) | 16.71 (16.71 to 16.72) | 16.71 (16.7 to 16.73) | 17.05 (17.04 to 17.08) |
| camera | Frame p99 (ms) | 42.53 (32.65 to 44.92) | 30.92 (26.51 to 36.71) | 21.26 (19.78 to 22.91) |
| camera | Memory peak (MiB) | 11634.0 (11599.0 to 11669.0) | 11638.5 (11525.0 to 11752.0) | 12866.5 (12805.0 to 13083.0) |

## gate-camera

| Segment | Measure | 0.1.1 | 0.1.4 | 0.2.0-beta-2 (reference) |
|---|---|---|---|---|
| stand | GPU p50 (ms) | 14.56 (14.49 to 14.62) | 14.58 (14.51 to 14.62) | 12.79 (12.79 to 12.79) |
| stand | GPU p95 (ms) | 15.39 (15.36 to 15.44) | 15.46 (15.42 to 15.46) | 13.7 (13.7 to 13.7) |
| stand | Frame p50 (ms) | 16.67 (16.66 to 16.68) | 16.66 (16.65 to 16.66) | 16.89 (16.89 to 16.89) |
| stand | Frame p99 (ms) | 17.75 (17.72 to 18.57) | 17.92 (17.71 to 18.27) | 17.86 (17.86 to 17.86) |
| stand | Memory peak (MiB) | 10895.0 (10879.0 to 10909.0) | 10900.0 (10875.0 to 10921.0) | 12466.0 (12466.0 to 12466.0) |
| camera | GPU p50 (ms) | 10.22 (10.18 to 10.54) | 10.39 (10.27 to 10.44) | 8.73 (8.73 to 8.73) |
| camera | GPU p95 (ms) | 14.17 (14.08 to 14.28) | 14.11 (14.0 to 14.14) | 12.57 (12.57 to 12.57) |
| camera | Frame p50 (ms) | 16.67 (16.67 to 16.68) | 16.67 (16.66 to 16.67) | 17.44 (17.44 to 17.44) |
| camera | Frame p99 (ms) | 17.58 (17.23 to 17.66) | 17.66 (17.63 to 17.99) | 23.68 (23.68 to 23.68) |
| camera | Memory peak (MiB) | 11118.0 (11113.0 to 11140.0) | 11118.0 (11082.0 to 11163.0) | 12724.0 (12724.0 to 12724.0) |

## village-camera

| Segment | Measure | 0.1.1 | 0.1.4 | 0.2.0-beta-2 (reference) |
|---|---|---|---|---|
| stand | GPU p50 (ms) | 11.52 (11.5 to 11.55) | 11.54 (11.53 to 11.57) | n/a |
| stand | GPU p95 (ms) | 12.4 (12.26 to 12.48) | 12.26 (12.2 to 12.27) | n/a |
| stand | Frame p50 (ms) | 16.65 (16.65 to 16.67) | 16.67 (16.64 to 16.68) | n/a |
| stand | Frame p99 (ms) | 17.48 (16.99 to 17.71) | 17.41 (17.37 to 17.52) | n/a |
| stand | Memory peak (MiB) | 10603.0 (10595.0 to 10662.0) | 10625.0 (10620.0 to 10634.0) | n/a |
| camera | GPU p50 (ms) | 10.01 (9.97 to 10.15) | 10.0 (9.96 to 10.17) | n/a |
| camera | GPU p95 (ms) | 12.55 (12.54 to 12.66) | 12.65 (12.55 to 12.66) | n/a |
| camera | Frame p50 (ms) | 16.67 (16.64 to 16.67) | 16.68 (16.67 to 16.68) | n/a |
| camera | Frame p99 (ms) | 19.31 (18.85 to 21.43) | 19.3 (18.74 to 26.0) | n/a |
| camera | Memory peak (MiB) | 11969.0 (11914.0 to 12024.0) | 12052.0 (12006.0 to 12068.0) | n/a |

## Limits

- Three runs per version, one Mac, one set of settings. The numbers are for this Mac at 60 fps and at render scale 0.67; they say nothing about 30, 40 or 120 fps (the clock step of the test is fixed for 60), nor about the maintainer's own saved settings.
- The first segment of each route is a warm-up (cold caches) and is left out of any reading of the other segments. It is reported because its 99th percentile is where the versions differed.
- The memory of `plain-run` is missing from the first run of each version (the first route of the first launch): the memory sampling ended at 123 s in the 0.1.4 run, whose first frame came at 208 s because a first start prepares its pipelines first. The cause of the early end was not looked into. The medians use the runs that have it.
- The reference build's numbers come from a different batch (see the summary), and no `village-camera` report exists for it.
- Why the reference build uses less GPU time and more memory is not established here.

## Data

The reports are in [`2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data`](2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data) as `<version>-run<N>.json` (the format `report.json` of the performance test, `schema` 1). The runs were made with `dm/tools/perf/perf_versions.py` (see [Comparing builds](../development.md#the-performance-test-in-the-mac-app)) and the settings of `dm/tools/perf/perf_common.env`. The tables come from:

```bash
python3 dm/tools/perf/perf_compare.py "0.1.1=<its three reports>" "0.1.4=<its three reports>" "0.2.0-beta-2 (reference)=<its six reports>"
```
