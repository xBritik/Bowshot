# Ocarina of Time on a Mac: the tests of 1 and 2 December 2026, and a ladder of settings

This page does two things: it lists every test made on 1 and 2 December with its result, and it gives a ladder, from the lightest configuration up to the best picture, with the cost of each step you add. The shorter answer, with rankings, is in [the best-settings report](2026-12-02-ocarina-of-time-best-settings.md). Everything here comes from the tables and run reports in [its data folder](2026-12-02-ocarina-of-time-best-settings/data/); how the measurements are made is in [the battery's README](../../dm/tools/perf/battery/README.md).

## What to take away

- **Every setting held 56.5 to 58.5 fps at the 60 fps target** on an M3 Pro with 18 GB. The GPU never limited the frame rate, so the settings below change the picture, the memory and the slowest frames, not the average speed.
- **The picture costs little.** From 720p, 16x texture filtering and MetalFX on the final image add no measurable GPU time and make the picture much sharper. The Native render scale (100 %) is the only step that costs a visible amount: about 1 ms of GPU time and 0.6 to 1.3 ms on the slowest frames.
- **Memory is the real limit, and settings barely move it.** The game's peak was 12.6 to 14.2 GB in every run. Texture Memory Saver is the only setting that lowers it clearly (150 to 600 MiB, depending on the route).
- **Ultra Potato is not a lighter step than Potato.** Its GPU time is higher (14.9 ms against 12.5 ms in the plain), and its memory is the same.
- **With the memory cap an 8 GB Mac gets, the game stops while loading**, even with every setting reduced. A Mac with 8 GB was not tested.

## Machine, build and conditions

- Apple M3 Pro (11 cores), 18 GB, macOS 26.6, on AC power, screen awake (`caffeinate -i`), no other game running.
- One build for every measurement: branch `feature/mac-recovery` at commit `fd1ba26` (the engine of pull request 16 plus the 30 fps pacing fix). The game app was rebuilt on 2 December with the builder `0.2.0-beta-3` for the low-memory runs; no engine code had changed since.
- The route is the Mac app's performance test: three routes (`plain-run`, `gate-camera`, `village-camera`), each played by itself from a copy of a reference save, with the same inputs reaching the game in the same frames (`DM_DETCLOCK`). The first segment of a route is a warm-up and is left out of every number.
- Menu prelude shortened for all of these runs (`dm/tools/perf/battery/perf_support_override.tsv`), the same for every run.
- **Base** (every configuration differs from it only in what is named): 60 fps, handheld, Render scale 720p (0.8889), the game's own upscaler (MetalFX), no final-image upscaling, no HDR, no texture-filtering override, window mode, Metal 4 pipelines on, frame buffering off, encode thread off, memory cap 16 GB.
- **Noise.** The base measured at the start and end of the first day (`B0a`, `B0b`) agrees within 2 % on GPU p50, 4 % on the 99th percentile and 2 % on memory. Differences under 3 to 4 % are not significant. The Mac's power draw varies by about 5 W between identical runs and is used only where the gap is 10 W or more.

## Timeline

| When | Test | What was run | Result |
|---|---|---|---|
| 30 Nov | Recovery build against 0.1.4 | Three runs of the three routes at 1280x720, and at 960x540 | [Its report](2026-11-30-ocarina-of-time-recovery-build.md). First version of that report compared different sizes and was corrected |
| 1 Dec | Frame pacing | A "30 fps" run under the deterministic clock ran at 60 fps | Fixed in `fd1ba26`, then build 3 |
| 1 Dec | Screening | 19 configurations, 3 routes, 1 run each, plus two base controls | Dropped the clearly bad settings; see below |
| 1 Dec | Frame rate and Frame Generation | 60 fps, 30 fps, 30 fps with Frame Generation, 3 runs of 3 routes | Power and slowest frames; see below |
| 1 Dec | Finalists, first attempt | The Mac was unplugged and slept during it | Stopped. Only `c1`'s `plain-run` (3 runs on AC power) was kept |
| 2 Dec, 08:06 to 09:08 | Finalists | 5 configurations, 3 routes, 3 runs each (45 runs) | The ranking in the best-settings report |
| 2 Dec | Redo | `c1` plain-run redone the same day (3 runs) | Same as the first day: GPU 13.78 against 13.77 ms, p99 21.25 against 21.07 ms |
| 2 Dec | Full screen | `c1` plus full screen, 3 runs of 3 routes | Not better than the window; see below |
| 2 Dec | Game build | The game built through the builder's window: 16 min 44, 8 steps reused, 4 made | The app in Applications, to be played by the owner |
| 2 Dec, 11:07 to 12:45 | Low-memory Macs | 6 configurations on Ultra Potato, Potato, Texture Memory Saver, 30 fps and an 8 GB memory cap | The 8 GB section below. `lt4` (30 fps with Frame Generation) was stopped after 1.5 minutes: runs at 30 fps took 11 to 17 minutes a route |

## Screening (1 December, one run each)

Median GPU p50, 99th percentile frame time and peak memory, `plain-run` / `gate-camera` / `village-camera`. The base measured twice: 13.94 / 9.95 / 9.76 ms and 14.05 / 9.94 / 9.55 ms. `village-camera` GPU time is bimodal in single runs (about 8.5 or 14 ms) with no link to a setting; three runs settled it for the finalists.

| Setting | GPU p50 (ms) | p99 (ms) | Peak (MiB) | Picture detail against the reference | Verdict |
|---|---|---|---|---|---|
| Base (720p) | 13.94 / 9.95 / 9.76 | 22.14 / 18.72 / 18.96 | 13054 / 12929 / 13532 | 0.81 | |
| Render scale 50 % | 11.70 / 7.77 / 12.98 | 19.61 / 19.20 / 20.27 | 12886 / 12751 / 13060 | 0.60 | Lighter, blurrier |
| Render scale 67 % (Potato) | 12.58 / 8.59 / 8.45 | 22.85 / 19.04 / 19.09 | 12960 / 12808 / 13159 | 0.68 | The default |
| Render scale 78 % | 13.13 / 9.14 / 14.22 | 20.00 / 19.05 / 20.79 | 12977 / 12906 / 13379 | 0.75 | Between the two |
| Render scale 100 % | 15.05 / 10.96 / 10.82 | 21.73 / 18.70 / 19.39 | 13370 / 13018 / 13986 | 0.86 | Sharper, more GPU |
| Texture filtering 4x | 13.73 / 9.71 / 9.58 | 20.90 / 18.65 / 18.89 | 13311 / 12933 / 13879 | 0.95 | No cost |
| Texture filtering 16x | 13.79 / 10.10 / 9.87 | 20.17 / 18.73 / 18.98 | 13334 / 12931 / 13471 | 0.95 | No cost |
| MetalFX on the final image | 14.05 / 9.95 / 9.83 | 21.25 / 18.64 / 19.35 | 13379 / 12928 / 13608 | 1.47 | Much sharper, a little over-sharpened |
| The game's own upscaler (instead of MetalFX) | 14.64 / 10.57 / 10.44 | 24.87 / 18.69 / 19.04 | 12976 / 12541 / 13523 | 0.76 | Slower and less sharp |
| HDR | 14.05 / 9.96 / 9.80 | 21.74 / 18.67 / 18.94 | 13280 / 12943 / 13830 | not comparable | No speed change |
| Frame buffering | 14.29 / 10.00 / 14.07 | 25.23 / 18.63 / 20.23 | 13091 / 12957 / 13654 | 0.81 | Worse slowest frames |
| Encode thread | 14.22 / 10.33 / 10.01 | 22.77 / 18.77 / 18.86 | 13387 / 13144 / 14072 | 0.82 | 215 to 540 MiB more memory for nothing |
| Metal 4 pipelines off | 13.85 (plain only) | 25.96 | 13230 | 0.88 | 722 s of recompilation at every start |
| Picture shape 16:10 | 12.48 / 8.82 / 8.65 | 19.21 / 18.96 / 19.09 | 13299 / 12832 / 13519 | | 10 % less GPU, but another window: no comparison |
| Full screen | 14.11 / 9.95 / 9.85 | 26.53 / 18.99 / 19.09 | 13148 / 12927 / 13565 | 0.80 | One run: not reproduced (below) |

Picture detail is the mean step between neighbouring pixels as a fraction of the reference (100 % with 16x, no final-image upscaling). Above 1 means sharper than the reference, which is partly sharpening.

## Frame rate and Frame Generation (1 December)

| Setting | Frame rate | p99 (ms) | Mac power (W) |
|---|---|---|---|
| 60 fps (base) | 57.3 to 58.2 | 22.1 / 18.7 / 19.0 | 30.9 / 31.4 / 32.1 |
| 30 fps | 28.7 to 28.9 | 48.0 / 43.1 / 41.2 | 14.7 / 18.9 / 18.1 |
| 30 fps with Frame Generation | 29.1 to 29.2 | 39.4 / 36.1 / 35.8 | 20.1 / 21.0 / 17.2 |

30 fps takes about 17 W instead of 31 W for the whole Mac. Frame Generation shows 60 pictures a second from a 30 fps game for about 2 W more and shorter slowest frames. Its input delay and its artefacts were not measured. GPU time and utilization do not compare 30 and 60 fps: the GPU lowers its clock and the host counts the time command buffers wait.

## Finalists (2 December, three runs each)

Medians, `plain-run` / `gate-camera` / `village-camera`; `c1`'s `plain-run` is the same-day redo.

| | Configuration | GPU p50 (ms) | p99 (ms) | Peak (MiB) | Mem growth (MiB) | Detail |
|---|---|---|---|---|---|---|
| `c0` | Base (720p) | 13.88 / 9.78 / 9.66 | 21.16 / 18.66 / 18.88 | 13408 / 12696 / 13584 | 424 / 21 / 1357 | 0.80 |
| `c3` | `c0` + 16x | 13.91 / 9.82 / 9.69 | 21.00 / 18.75 / 19.02 | 13379 / 12983 / 13589 | 364 / 322 / 1416 | 0.95 |
| `c1` | `c3` + MetalFX final image | 13.78 / 9.87 / 9.66 | 21.25 / 18.22 / 18.77 | 13100 / 12765 / 13665 | 296 / 235 / 1143 | 1.82 |
| `c5` | `c1` + Texture Memory Saver | 13.87 / 9.82 / 9.67 | 20.06 / 18.63 / 18.80 | 12922 / 12613 / 13287 | 421 / 245 / 1268 | 1.61 |
| `c2` | `c1` at Native (100 %) | 14.90 / 10.85 / 10.66 | 22.59 / 18.85 / 19.53 | 13187 / 13072 / 14158 | 326 / 311 / 1706 | 1.97 |
| `c6` | `c1` in full screen | 13.86 / 10.14 / 9.97 | 22.24 / 19.01 / 19.06 | 13058 / 12977 / 13552 | 351 / 272 / 1130 | |

Full screen: 3 runs of `c1` in full screen give a 99th percentile 0.3 to 1.0 ms higher on every route and GPU time 0.1 to 0.3 ms higher, with no memory gain. The 26.5 ms of the single run of 1 December was not reproduced, but full screen is not better than the window.

## The ladder: from the lightest to the best picture

Start at the lightest step and go down the table, adding one setting at a time. Each row says what the step adds to the previous one, from the tables above (same-day finalists where there are some; otherwise the screening, single runs, marked). A cost under 3 to 4 % is noise.

| Step | Add | GPU p50 | Slowest frames (p99) | Peak memory | Picture | Verdict |
|---|---|---|---|---|---|---|
| 0 | **Render scale 50 %** (the lowest useful step; Ultra Potato is not lighter) | the floor: 11.7 / 7.8 ms in plain and gate (screening, 1 run) | 19.6 / 19.2 ms | 12.9 / 12.8 GB | blurriest: detail 0.60 | For a weak GPU only |
| 1 | **Potato (67 %)**, the default | +0.9 ms against 50 % in plain, +0.8 in gate (screening; the village is unreliable) | no clear difference (single runs) | +0.1 GB | detail 0.68 | The lightest step that is not blurry |
| 2 | **720p (89 %)** | +1.2 to +1.4 ms in plain and gate, same day: 13.9 against 12.5 and 9.8 against 8.6 | within 2 ms | +0.4 GB in plain (13.4 against 13.0), the same in gate | detail 0.80 | A visible gain for about a tenth more GPU time |
| 3 | **Texture filtering 16x** | +0.03 ms (nothing) | within 0.2 ms | within noise (13.4, 13.0 and 13.6 GB) | detail 0.80 to 0.95 | Free: take it |
| 4 | **Upscaling: MetalFX** (final image) | -0.13 to +0.05 ms (nothing) | within 0.6 ms | -0.3 to +0.1 GB | detail 0.95 to 1.82; a slight over-sharpening at hard edges and in dark grass | Free and the largest picture gain: take it |
| 5 | **Texture Memory Saver** (only if memory is the problem) | +0.1 ms (nothing) | -1.2 to +0.4 ms (best plain-run of all: 20.1 ms) | -0.15 to -0.38 GB against step 4 (-0.28 to -0.59 GB on Ultra Potato) | detail 1.82 to 1.61: large textures a little softer close up | The only setting that lowers memory |
| 6 | **Render scale Native (100 %)** | +1.0 to +1.1 ms (about 8 % of the frame) | +0.6 to +1.3 ms | +0.1 to +0.5 GB; village memory growth +0.56 GB, swap +0.18 GB | detail 1.82 to 1.97 | Best picture, most memory: for a Mac with 16 GB or more and nothing else open |

**How to use the ladder.**
- **Best picture** (16 GB or more, idle Mac): steps 0 to 4, then 6.
- **Best balance (what to pick by default)**: steps 0 to 4, stop at 720p.
- **Smoothest and lightest on memory**: steps 0 to 5. It had the lowest slowest-frame time of the finalists and the lowest memory.
- **Lowest power or heat**: add 30 fps at any step (below).

### Settings outside the ladder

| Setting | Cost against the base | Verdict |
|---|---|---|
| 30 fps | -14 W for the Mac (about 17 W against 31 W); slowest frames 41 to 48 ms; 28.7 to 28.9 fps | For heat and battery, not for fluidity |
| 30 fps with Frame Generation | about +2 W against 30 fps; slowest frames 36 to 39 ms | Experimental; delay and artefacts not measured |
| Full screen | slowest frames +0.3 to +1.0 ms; GPU +0.1 to +0.3 ms | Not better than the window |
| HDR | none measured | Changes the picture's brightness on purpose; quality not measured |
| The game's own upscaler | GPU +0.6 to +0.7 ms; slowest frames +2.7 ms in plain; detail 0.76 | Worse than MetalFX |
| Encode thread | GPU +0.3 ms; memory +0.2 to +0.5 GB | Leave off |
| Frame buffering | slowest frames +3.1 ms in plain | Leave off |
| Metal 4 pipelines off | 722 s recompiling at every start; slowest frames +3.8 ms | Leave on |

## Low-memory Macs (2 December)

The question: can a Mac with less memory play, by lowering the launcher's settings. Run on the 18 GB Mac, so the memory pressure and swap of a smaller Mac are not simulated. Two runs of each 60 fps configuration, one run of each 30 fps configuration.

| | Configuration | fps | GPU p50 (ms) | p99 (ms) | Peak memory (MiB) |
|---|---|---|---|---|---|
| `lt0` | Potato (default) | 58.1 / 56.8 / 56.9 | 12.5 / 8.6 / 11.0 | 19.2 / 19.0 / 19.9 | 13012 / 12792 / 13194 |
| `lt1` | Ultra Potato | 56.9 / 57.8 / 57.3 | 14.9 / 11.0 / 10.8 | 22.4 / 18.7 / 20.3 | 13241 / 12874 / 14014 |
| `lt2` | Ultra Potato + Texture Memory Saver | 57.0 / 57.8 / 57.3 | 15.0 / 10.9 / 10.8 | 22.2 / 19.1 / 21.1 | 12654 / 12596 / 13574 |
| `lt3` | `lt2` at 30 fps | 28.6 / 29.1 / 28.8 | 23.3 / 12.4 / 11.0 (not comparable) | 41.6 / 36.8 / 36.1 | 12738 / 12632 / 13352 |
| `lt5` | Potato + Texture Memory Saver at 30 fps (plain only) | 28.8 | 31.3 (not comparable) | 49.7 | 12862 |
| `lt6` | `lt3` with `DM_MEM_CAP_GB=8` (plain) | | | | stopped at frame 300 |

- **Ultra Potato is heavier than Potato**, not lighter: +2.4 ms of GPU time in plain, with the same memory. I do not know why; GPU time seems to be dominated by costs the picture size does not change.
- **Memory hardly depends on the render scale or the frame rate.** Texture Memory Saver lowers the peak by 0.3 to 0.6 GB on Ultra Potato (13.24 to 12.65 GB in plain, 12.87 to 12.60 in the gate, 14.01 to 13.57 in the village). Nothing brings the game near 8 GB.
- **The 8 GB cap** is what the builder gives an 8 GB Mac (`scripts/bowshot_build.sh`: the Mac's memory minus 1 GB, at least 8). With it, the game was stopped by its own memory watchdog at frame 300, while loading, with 8,239 MB resident: `memory watchdog: resident 8239 MB over the limit of 8 GB`. On an 8 GB Mac, with the default setting, the game would be closed during loading. Raising or turning off the cap (`DM_MEM_CAP_GB`, `0` turns it off) lets it run, but macOS would then have to compress or swap most of it. That was not tested, and playing on 8 GB is not shown by these tests.
- Runs at 30 fps took 11 to 17 minutes per route against 2 minutes for `lt5`; the cause is not known. One run of `lt2` also had a gap of about 16 minutes. All the runs ended well (status ok), apart from `lt6`.

## What was not measured

- A Mac with 8 GB, or any Mac but this M3 Pro with 18 GB.
- Frame Generation's input delay and artefacts, HDR picture quality, the real full-screen picture and the picture shapes other than 16:10.
- The 30 fps configurations were run once; the low-memory 30 fps runs have no power measurement.
- Ultra Potato's GPU cost was measured, but not why it is higher than Potato's.

## Where the data is

[`2026-12-02-ocarina-of-time-best-settings/data/`](2026-12-02-ocarina-of-time-best-settings/data/): the tables (`screening-table.md`, `finalists-table.md`, `rerun-table.md`, `low-memory-table.md`), one folder per phase with its index, environments and per-second samples, and `runs/` with each run's `report.json`. The configurations are in [`dm/tools/perf/battery/`](../../dm/tools/perf/battery/) (`configs_lowtech_60.tsv`, `configs_lowtech_30.tsv`, `configs_lowtech_30b.tsv`). The captures and per-frame times of the first day's runs were not kept.
