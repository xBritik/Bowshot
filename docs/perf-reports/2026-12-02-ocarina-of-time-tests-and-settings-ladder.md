# Ocarina of Time on a Mac: the tests of 1 and 2 December 2026, and a ladder of settings

This page does two things: it lists every test made on 1 and 2 December with its result, and it gives a ladder of settings, from the lightest configuration up to the best picture, with the cost of each step you add. The ladder starts with what saves performance and memory, then adds what costs nothing, and ends with what costs GPU time. The shorter answer, with rankings, is in [the best-settings report](2026-12-02-ocarina-of-time-best-settings.md). Everything here comes from the tables and run reports in [its data folder](2026-12-02-ocarina-of-time-best-settings/data/); how the measurements are made is in [the battery's README](../../dm/tools/perf/battery/README.md).

> **Correction and redo.** Every run of the first low-memory tests that asked for Ultra Potato (`DM_RENDER_SCALE=0.2777778`: `lt1`, `lt2`, `lt3`, `lt4`, `lt6`, `lt7`) ran at the game's full size: the host refused any render scale below 0.5 and kept the game's size ([A render scale below 0.5 kept the game's full size](../reference/frame-rate.md#a-render-scale-below-05-kept-the-games-full-size), fixed). Their GPU time (14.9 / 11.0 / 10.8 ms) is `c2`'s (Native). Before redoing anything, every archived run (230 of them) was checked: the settings the launcher reported for each run match the configuration that was asked for, and the GPU times follow the render scale from 0.5 to 1.0 (11.7, 12.6, 13.1, 13.9, 15.1 ms), so no other setting was dropped silently; the memory, power and picture figures of the other settings move as they should. The six Ultra Potato configurations were then **run again on 2 December evening on the fixed host** (section [Redone on the fixed host](#redone-on-the-fixed-host-2-december-evening)), together with a control of `c1` on that host. The old rows of `lt1`, `lt2`, `lt3`, `lt7` below are kept as what they measured: Native, not Ultra Potato.

## What to take away

- **Every setting held 56 to 58.5 fps at the 60 fps target** on an M3 Pro with 18 GB. The GPU never limited the frame rate, so the settings change the picture, the memory and the slowest frames, not the average speed.
- **The game's memory is the real limit, and one switch halves it.** In the default mode the game's footprint peaks at 12.6 to 14.2 GB. With `DM_GUEST_FILE=1` ("file mode", not in the launcher: it goes in the app's `env.txt`) it peaks at 6.6 to 7.2 GB in the plain and the gate and at 7.8 to 8.8 GB in the village, and the Mac's memory pressure stays normal. It costs slower frames in the plain (a 99th percentile of 23 to 28 ms against 19 ms).
- **Texture Memory Saver belongs at the start of the ladder.** In file mode it lowers the peak by 350 to 450 MiB and costs no GPU time, which is what brings the village under 8 GB at Potato.
- **16x filtering and MetalFX on the final image cost nothing**, at Potato as at 720p (0.1 to 0.2 ms), and raise the picture detail from 0.67 to 1.37 (against a reference). They go before any increase of the render scale.
- **720p costs about 1.1 to 1.3 ms of GPU time, Native a further 1.0 ms and 3 ms on the slowest frames in the plain.** They are the last steps.
- **The render scale stops saving GPU time below half size.** Measured on the fixed host: Ultra Potato (28 %) takes 11.3 / 7.3 / 7.4 ms, half size 11.7 / 7.8 / 7.5 (screening and redo), Potato 12.6 / 8.6 / 8.5, Native 15.0 / 11.0 / 10.8. Ultra Potato saves 0.4 ms against half size for a much blurrier picture, and none of the memory, so no quality stop uses it. The GPU is not what limits a Mac with 8 GB.
- **A Mac with 8 GB was not tested, and the best proxy shows stalls.** With the memory cap an 8 GB Mac gets (8 GB), the default mode stops the game while loading. In file mode the game stays under 8 GB at half size or Potato with Texture Memory Saver, 16x and MetalFX (7.6 to 7.9 GB in the village); 720p and Native exceed it. The memory floor does not move with the render scale, and a stronger Texture Memory Saver (a threshold of 128 pixels and two levels) lowers the village by only 150 MiB. Under a ballast that takes 8 GB from this Mac (about 10 GB left) the game completes but stalls: the **Lightest** mix holds 28 fps (30 asked) with 80 to 113 ms slowest frames, and at 60 fps the village runs at 49 fps (Potato) or 55 fps (half size) with the plain at 45 fps.

## Machine, build and conditions

- Apple M3 Pro (11 cores), 18 GB, macOS 26.6, on AC power, screen awake (`caffeinate -i`), no other game running. About 10 GB of the memory is the owner's open apps.
- One build for every measurement: branch `feature/mac-recovery` at commit `fd1ba26` (the engine of pull request 16 plus the 30 fps pacing fix). The game app was rebuilt on 2 December with the builder `0.2.0-beta-3` for the low-memory runs; no engine code had changed since.
- The route is the Mac app's performance test: three routes (`plain-run`, `gate-camera`, `village-camera`), each played by itself from a copy of a reference save, with the same inputs reaching the game in the same frames (`DM_DETCLOCK`). The first segment of a route is a warm-up and is left out of every number. The menu prelude is shortened (`dm/tools/perf/battery/perf_support_override.tsv`), the same for every run.
- **Base** (every configuration differs from it only in what is named): 60 fps, handheld, Render scale 720p (0.8889), the game's own upscaler (MetalFX), no final-image upscaling, no HDR, no texture-filtering override, window mode, Metal 4 pipelines on, frame buffering off, encode thread off, memory cap 16 GB, `DM_GUEST_FILE=0`.
- **Noise.** The base measured at the start and end of the first day (`B0a`, `B0b`) agrees within 2 % on GPU p50, about 4 % on the 99th percentile and 2 % on memory. Differences under 3 to 4 % are not significant. The Mac's power draw varies by about 5 W between identical runs and is used only where the gap is 10 W or more. `village-camera` GPU time is bimodal in single runs (about 8.5 or 10.6 ms, once 14 ms) with no link to a setting; those figures are marked.
- **Picture detail** is the mean step between neighbouring pixels as a fraction of a reference (Native, 16x, no final-image upscaling): 1 is the reference, above 1 is sharper, which is partly sharpening.

## Timeline

| When | Test | What was run | Result |
|---|---|---|---|
| 30 Nov | Recovery build against 0.1.4 | Three runs of the three routes at 1280x720 and at 960x540 | [Its report](2026-11-30-ocarina-of-time-recovery-build.md) |
| 1 Dec | Frame pacing | A "30 fps" run under the deterministic clock ran at 60 fps | Fixed in `fd1ba26`, then build 3 |
| 1 Dec | Screening | 19 configurations, 3 routes, 1 run each, plus two base controls | Dropped the clearly bad settings |
| 1 Dec | Frame rate and Frame Generation | 60 fps, 30 fps, 30 fps with Frame Generation | Power and slowest frames |
| 1 Dec | Finalists, first attempt | The Mac was unplugged and slept | Stopped; only `c1`'s `plain-run` was kept |
| 2 Dec, 08:06 to 09:08 | Finalists | 5 configurations, 3 routes, 3 runs each | The ranking in the best-settings report |
| 2 Dec | Redo and full screen | `c1` plain-run redone (3 runs); `c1` in full screen (3 runs of 3 routes) | Same as the first day; full screen not better |
| 2 Dec | Game build | Through the builder's window: 16 min 44 | The app in Applications |
| 2 Dec, 11:07 to 12:45 | Low-memory Macs, default mode | Ultra Potato, Potato, Texture Memory Saver, 30 fps, an 8 GB memory cap | Ran at Native, not Ultra Potato (host bug); the game stops at frame 300 under an 8 GB cap |
| 2 Dec, 13:00 | File mode, first runs | `DM_GUEST_FILE=1` under an 8 GB cap, two configurations | The game completes under the cap; see below |
| 2 Dec, 13:10 to 14:16 | File-mode ladder | 7 configurations, 3 routes, 2 runs each | The ladder below |
| 2 Dec, 14:17 to 14:37 | Memory ballast | Two attempts at 8 GB (the first invalid, the second valid for one configuration: the ballast was released by critical pressure), then 5 GB | The ballast table below |
| 2 Dec, 14:38 to 14:57 | File-mode ladder, Potato steps | Potato with 16x, and with 16x and MetalFX, 3 routes, 2 runs each | The cost of the free steps at Potato |
| 2 Dec, 18:11 to 19:00 | Redo on the fixed host | A control of `c1`, the six Ultra Potato configurations, three file-mode mixes under an 8 GB cap; 3 routes, 1 run each | [Redone on the fixed host](#redone-on-the-fixed-host-2-december-evening) |
| 2 Dec, 19:00 to 19:40 | Controls, Texture Memory Saver strengths, ballast of the stops | `c1` plain twice more; 4 saver strengths; `Lightest` and two 60 fps mixes under an 8 GB ballast | The same section |

## Default mode (what the launcher does today)

### Screening (1 December, one run each)

Median GPU p50, 99th percentile frame time and peak memory, `plain-run` / `gate-camera` / `village-camera`. The base measured twice: 13.94 / 9.95 / 9.76 ms and 14.05 / 9.94 / 9.55 ms.

| Setting | GPU p50 (ms) | p99 (ms) | Peak (MiB) | Detail | Verdict |
|---|---|---|---|---|---|
| Base (720p) | 13.94 / 9.95 / 9.76 | 22.14 / 18.72 / 18.96 | 13054 / 12929 / 13532 | 0.81 | |
| Render scale 50 % | 11.70 / 7.77 / 12.98 | 19.61 / 19.20 / 20.27 | 12886 / 12751 / 13060 | 0.60 | Lighter, blurrier |
| Render scale 67 % (Potato) | 12.58 / 8.59 / 8.45 | 22.85 / 19.04 / 19.09 | 12960 / 12808 / 13159 | 0.68 | The default |
| Render scale 78 % | 13.13 / 9.14 / 14.22 | 20.00 / 19.05 / 20.79 | 12977 / 12906 / 13379 | 0.75 | Between the two |
| Render scale 100 % | 15.05 / 10.96 / 10.82 | 21.73 / 18.70 / 19.39 | 13370 / 13018 / 13986 | 0.86 | Sharper, more GPU |
| Texture filtering 16x | 13.79 / 10.10 / 9.87 | 20.17 / 18.73 / 18.98 | 13334 / 12931 / 13471 | 0.95 | No cost |
| MetalFX on the final image | 14.05 / 9.95 / 9.83 | 21.25 / 18.64 / 19.35 | 13379 / 12928 / 13608 | 1.47 | Much sharper, a little over-sharpened |
| The game's own upscaler (instead of MetalFX) | 14.64 / 10.57 / 10.44 | 24.87 / 18.69 / 19.04 | 12976 / 12541 / 13523 | 0.76 | Slower and less sharp |
| HDR | 14.05 / 9.96 / 9.80 | 21.74 / 18.67 / 18.94 | 13280 / 12943 / 13830 | not comparable | No speed change |
| Frame buffering | 14.29 / 10.00 / 14.07 | 25.23 / 18.63 / 20.23 | 13091 / 12957 / 13654 | 0.81 | Worse slowest frames |
| Encode thread | 14.22 / 10.33 / 10.01 | 22.77 / 18.77 / 18.86 | 13387 / 13144 / 14072 | 0.82 | 215 to 540 MiB more memory for nothing |
| Metal 4 pipelines off | 13.85 (plain only) | 25.96 | 13230 | 0.88 | 722 s of recompilation at every start |
| Picture shape 16:10 | 12.48 / 8.82 / 8.65 | 19.21 / 18.96 / 19.09 | 13299 / 12832 / 13519 | | 10 % less GPU, but another window |
| Full screen | 14.11 / 9.95 / 9.85 | 26.53 / 18.99 / 19.09 | 13148 / 12927 / 13565 | 0.80 | One run: not reproduced (below) |

### Frame rate and Frame Generation (1 December)

| Setting | Frame rate | p99 (ms) | Mac power (W) |
|---|---|---|---|
| 60 fps (base) | 57.3 to 58.2 | 22.1 / 18.7 / 19.0 | 30.9 / 31.4 / 32.1 |
| 30 fps | 28.7 to 28.9 | 48.0 / 43.1 / 41.2 | 14.7 / 18.9 / 18.1 |
| 30 fps with Frame Generation | 29.1 to 29.2 | 39.4 / 36.1 / 35.8 | 20.1 / 21.0 / 17.2 |

30 fps takes about 17 W instead of 31 W for the whole Mac. Frame Generation shows 60 pictures a second from a 30 fps game for about 2 W more and shorter slowest frames; its input delay and artefacts were not measured. GPU time and utilization do not compare 30 and 60 fps (the GPU lowers its clock and the host counts the time command buffers wait).

### Finalists (2 December, three runs each)

Medians, `plain-run` / `gate-camera` / `village-camera`; `c1`'s `plain-run` is the same-day redo.

| | Configuration | GPU p50 (ms) | p99 (ms) | Peak (MiB) | Detail |
|---|---|---|---|---|---|
| `c0` | Base (720p) | 13.88 / 9.78 / 9.66 | 21.16 / 18.66 / 18.88 | 13408 / 12696 / 13584 | 0.80 |
| `c3` | `c0` + 16x | 13.91 / 9.82 / 9.69 | 21.00 / 18.75 / 19.02 | 13379 / 12983 / 13589 | 0.95 |
| `c1` | `c3` + MetalFX final image | 13.78 / 9.87 / 9.66 | 21.25 / 18.22 / 18.77 | 13100 / 12765 / 13665 | 1.82 |
| `c5` | `c1` + Texture Memory Saver | 13.87 / 9.82 / 9.67 | 20.06 / 18.63 / 18.80 | 12922 / 12613 / 13287 | 1.61 |
| `c2` | `c1` at Native (100 %) | 14.90 / 10.85 / 10.66 | 22.59 / 18.85 / 19.53 | 13187 / 13072 / 14158 | 1.97 |
| `c6` | `c1` in full screen | 13.86 / 10.14 / 9.97 | 22.24 / 19.01 / 19.06 | 13058 / 12977 / 13552 | |

Full screen: 3 runs of `c1` give a 99th percentile 0.3 to 1.0 ms higher on every route and GPU time 0.1 to 0.3 ms higher, with no memory gain: not better than the window. Texture Memory Saver lowered the default-mode peak by 0.15 to 0.38 GB at 720p (0.28 to 0.59 GB at Ultra Potato).

### Low-memory Macs, default mode (2 December)

Two runs of each 60 fps configuration, one of each 30 fps configuration.

| | Configuration | fps | GPU p50 (ms) | p99 (ms) | Peak (MiB) |
|---|---|---|---|---|---|
| `lt0` | Potato (default) | 58.1 / 56.8 / 56.9 | 12.5 / 8.6 / 11.0 | 19.2 / 19.0 / 19.9 | 13012 / 12792 / 13194 |
| `lt1` | Ultra Potato asked, ran at Native | 56.9 / 57.8 / 57.3 | 14.9 / 11.0 / 10.8 | 22.4 / 18.7 / 20.3 | 13241 / 12874 / 14014 |
| `lt2` | Native + Texture Memory Saver (Ultra Potato asked) | 57.0 / 57.8 / 57.3 | 15.0 / 10.9 / 10.8 | 22.2 / 19.1 / 21.1 | 12654 / 12596 / 13574 |
| `lt3` | `lt2` at 30 fps (ran at Native) | 28.6 / 29.1 / 28.8 | not comparable | 41.6 / 36.8 / 36.1 | 12738 / 12632 / 13352 |
| `lt5` | Potato + Texture Memory Saver at 30 fps (plain only) | 28.8 | not comparable | 49.7 | 12862 |
| `lt6` | `lt3` with `DM_MEM_CAP_GB=8` (plain; Ultra Potato asked, ran at Native) | | | | stopped at frame 300 |

- **Native is heavier than Potato**: +2.4 ms of GPU time in plain, with the same memory (these runs asked for Ultra Potato and ran at Native: the cause that was first "not known" is the host bug in the correction; the redone runs follow).
- **The 8 GB cap** is what the builder gives an 8 GB Mac (`scripts/bowshot_build.sh`: the Mac's memory minus 1 GB, at least 8). With it, the game was stopped by its memory watchdog at frame 300, while loading, with 8,239 MB resident. On an 8 GB Mac, with the default setting, the game would be closed during loading.
- Runs at 30 fps took 11 to 17 minutes per route against 2 minutes for `lt5`; the cause is not known.

## File mode: `DM_GUEST_FILE=1`

The switch puts the game's memory in files that macOS can drop and reload, so those pages are out of the footprint the host's watchdog counts. It is not in the launcher; it goes in `~/Library/Application Support/nxnative/<title ID>/env.txt`. The builder writes `DM_GUEST_FILE=0`. The first two runs under the 8 GB cap, village excluded:

| | Configuration | fps | p99 (ms) | Peak (MiB) |
|---|---|---|---|---|
| `lt7` | Native (Ultra Potato asked) + Texture Memory Saver, 30 fps (redone at Ultra Potato below) | 29.3 / 29.4 | 36 to 39 | 6520 / 6724 |
| `lt8` | Potato, 60 fps | 58.5 / 58.6 | 22.7 / 23.2 | 6817 / 7086 |

Both completed; without the switch the same cap stops the game at frame 300. The same Potato configuration, default mode against file mode (`lt0`, two runs, against `g1`, two runs; `plain-run` / `gate-camera` / `village-camera`):

| | Default mode (`lt0`) | File mode (`g1`) |
|---|---|---|
| Game's peak (MiB) | 13012 / 12792 / 13194 | 7066 / 6988 / 8269 |
| Slowest frames, p99 (ms) | 19.2 / 19.0 / 19.9 | 28.3 / 18.3 / 19.1 |
| Mac's lowest free memory | 22 / 22 / 20 % | 38 / 40 / 36 % |
| Highest memory pressure | 2 (warning) | 1 (normal) |

File mode halves the game's footprint and keeps the Mac's pressure normal, at the price of slower frames in the plain (`lt8` gave 22.7 ms, `g1` 28.3 ms). It was run on an 18 GB Mac, where the pages the game gives to files stay cached in memory; on a Mac with 8 GB they would be dropped and read again from the SSD, which these tests do not show. The project's notes mention a problem of launches stuck in a state where the driver wires memory, on 16 GB Macs with this switch, noted as resolved; it was not looked for here.

## The ladder (file mode)

Start at step 0 and go down, adding one setting at a time. The order is: **what saves performance and memory first, what costs nothing next, what costs GPU time last.** Each row says what the step adds to the previous one (medians of 2 runs, `plain-run` / `gate-camera` / `village-camera`, from [the ladder table](2026-12-02-ocarina-of-time-best-settings/data/file-mode-ladder-table.md)). A cost under 3 to 4 % is noise.

| Step | Add | GPU p50 | Slowest frames (p99) | Game's peak | Picture detail | Verdict |
|---|---|---|---|---|---|---|
| 0 | **File mode** (`DM_GUEST_FILE=1`), at Potato | no change (12.6 / 8.5 ms) | about +3 to +9 ms in the plain, none elsewhere | 13.0 to 7.1 GB in the plain, 13.2 to 8.3 GB in the village | 0.67 | Halves the memory and the pressure; not in the launcher; needs a test on an 8 GB Mac |
| 1 | **Texture Memory Saver** | -0.06 / +0.02 / 0.00 ms (nothing) | -3.0 / +2.3 / 0.0 ms | **-446 / -382 / -346 MiB** | 0.674 to 0.668 | Take it early: it is what brings the village under 8 GB at Potato (7.9 GB). Large textures a little softer close up |
| 2 | **Render scale Potato (67 %)**, the floor of the ladder; 50 % is the lowest useful step | 50 % saves about 0.9 ms (a screening run); Ultra Potato a further 0.4 ms (redone, below) | | 50 %: -0.07 GB (screening); Ultra Potato: none | 50 %: 0.60 | Keep Potato; 50 % for a weak GPU or the 8 GB Mac stop; Ultra Potato is not worth its blur |
| 3 | **Texture filtering 16x** | +0.11 / +0.18 / +0.21 ms | -1.1 / -1.6 / -0.1 ms | -24 / -64 / -167 MiB | 0.668 to 0.739 | Free: take it |
| 4 | **Upscaling: MetalFX** (final image) | +0.02 / +0.02 ms (the village figure of 10.6 ms is the bimodal reading) | +0.5 / -0.1 / +0.4 ms | +14 / +36 / +116 MiB | 0.739 to 1.373; a slight over-sharpening at hard edges and in dark grass | Free and the largest picture gain: take it |
| 5 | **Render scale 720p (89 %)** | +1.28 / +1.07 ms (the village is bimodal) | +0.5 / -0.2 / -0.5 ms | +124 / +148 / +474 MiB | 1.373 to 1.578 | A visible gain for about a tenth more GPU time, and the village goes over 8 GB (8.3 GB) |
| 6 | **Render scale Native (100 %)** | +1.00 / +1.05 / +1.02 ms | **+3.0** / +0.1 / -0.1 ms | +23 / +122 / +244 MiB | 1.578 to 1.827 | Best picture: 56.2 fps in the plain; the village at 8.6 GB |

**The state after each step** (medians of 2 runs, `plain-run` / `gate-camera` / `village-camera`):

| After step | Configuration | fps | GPU p50 (ms) | p99 (ms) | Game's peak (MiB) | Under 8 GB in the village |
|---|---|---|---|---|---|---|
| 0 | `g1` Potato, file mode | 58.4 / 58.2 / 57.2 | 12.57 / 8.46 / 8.27 | 28.32 / 18.32 / 19.14 | 7066 / 6988 / 8269 | no |
| 1 | `g2` + Texture Memory Saver | 58.0 / 56.6 / 57.0 | 12.51 / 8.48 / 8.27 | 25.37 / 20.64 / 19.18 | 6620 / 6606 / 7923 | yes |
| 3 | `g2a` + 16x | 58.0 / 57.0 / 56.8 | 12.62 / 8.66 / 8.48 | 24.27 / 19.01 / 19.09 | 6596 / 6542 / 7756 | yes |
| 4 | `g2b` + MetalFX | 57.9 / 57.1 / 57.3 | 12.64 / 8.68 / 10.59* | 24.73 / 18.93 / 19.45 | 6610 / 6578 / 7872 | yes |
| 5 | `g5` + 720p | 58.0 / 57.5 / 57.3 | 13.92 / 9.75 / 9.64 | 25.18 / 18.69 / 18.93 | 6734 / 6726 / 8346 | no |
| 6 | `g6` + Native | 56.2 / 58.0 / 57.8 | 14.92 / 10.80 / 10.66 | 28.21 / 18.78 / 18.86 | 6757 / 6848 / 8590 | no |

\* The village GPU time is bimodal in single runs, not tied to a setting.

The step 4 state is the best picture that fits under 8 GB in every route (detail 1.37 against 0.67 at the floor). Steps 5 and 6 are the ones to add only on a Mac with memory to spare. The same ladder in the default mode (what the launcher does today) was measured in another order (16x, MetalFX, Texture Memory Saver, Native: the finalists above); its GPU costs are the same, with the peaks about 6 GB higher.

### Settings outside the ladder

| Setting | Cost against the base | Verdict |
|---|---|---|
| 30 fps | -14 W for the Mac (about 17 W against 31 W); slowest frames 41 to 48 ms; 28.7 to 28.9 fps | For heat and battery, not for fluidity |
| 30 fps with Frame Generation | about +2 W against 30 fps; slowest frames 36 to 39 ms | Experimental; delay and artefacts not measured |
| Full screen | slowest frames +0.3 to +1.0 ms; GPU +0.1 to +0.3 ms | Not better than the window |
| HDR | none measured | Changes the picture's brightness on purpose |
| The game's own upscaler | GPU +0.6 to +0.7 ms; slowest frames +2.7 ms in plain; detail 0.76 | Worse than MetalFX |
| Encode thread | GPU +0.3 ms; memory +0.2 to +0.5 GB (default mode) | Leave off |
| Frame buffering | slowest frames +3.1 ms in plain | Leave off |
| Metal 4 pipelines off | 722 s recompiling at every start; slowest frames +3.8 ms | Leave on |

## Redone on the fixed host (2 December evening)

The same app and routes, on the host with the render-scale fix and this checkout's launcher (`dm/tools/perf/battery/configs_redo_ultra.tsv`; one run of each route unless said; [the table](2026-12-02-ocarina-of-time-best-settings/data/redo-ultra-table.md)). `plain-run` / `gate-camera` / `village-camera`.

**Control.** `c1` (720p, 16x, MetalFX) on the new host: GPU p50 14.15 / 10.54 / 9.67 ms against 13.78 / 9.87 / 9.66 on the host of the first day, 99th percentile 25.8 / 18.9 / 18.4 ms against 21.3 / 18.2 / 18.8, peaks 13107 / 12996 / 13580 MiB against 13100 / 12765 / 13665. Two more `plain-run`s: 14.13 ms and a 99th percentile of 23.0 ms. The GPU time is within the noise (3 %), the 99th percentile of the plain is a little higher in all three runs (23.0 to 25.8 ms against 21.3 ms): it was not looked into, and no number of the first day is changed by it.

| | Configuration | fps | GPU p50 (ms) | p99 (ms) | Game's peak (MiB) |
|---|---|---|---|---|---|
| `lt1` | Ultra Potato, default mode, 60 fps | 58.4 / 58.0 / 58.1 | 11.28 / 7.33 / 7.42 | 23.7 / 18.4 / 18.4 | 13212 / 12778 / 13097 |
| `lt2` | `lt1` + Texture Memory Saver | 57.8 / 58.2 / 57.9 | 11.26 / 7.83 / 7.38 | 18.6 / 18.3 / 18.4 | 12741 / 12333 / 12727 |
| `lt3` | `lt2` at 30 fps | 29.1 / 29.1 / 29.1 | not comparable | 39.9 / 36.2 / 36.1 | 12816 / 12443 / 12753 |
| `lt4` | `lt3` + Frame Generation | 29.4 / 29.5 / 29.4 | 25.0 / 23.1 / 22.7 | 35.4 / 35.2 / 35.1 | 12873 / 12512 / 12703 |
| `lt6` | `lt3` under `DM_MEM_CAP_GB=8` | | | | incomplete: the game is stopped by the cap |
| `lt7` | `lt3` in file mode under the 8 GB cap | 29.0 / 29.0 / 29.1 | not comparable | 39.3 / 36.4 / 36.2 | 6548 / 6530 / 7507 |
| `u2` | Ultra Potato, file mode, Texture Memory Saver, 60 fps, 8 GB cap | 58.0 / 56.8 / 56.5 | 11.24 / 7.32 / 7.37 | 21.4 / 19.4 / 19.3 | 6525 / 6495 / 7596 |
| `u3` | `u2` + 16x + MetalFX | 57.9 / 57.9 / 58.0 | 11.61 / 7.32 / 7.25 | 27.7 / 18.5 / 18.4 | 6585 / 6519 / 7800 |
| `u4` | `u3` at half size (50 %) | 58.2 / 56.9 / 56.7 | 11.59 / 7.61 / 7.52 | 27.5 / 19.2 / 19.4 | 6618 / 6580 / 7943 |

- **Ultra Potato is lighter than Potato and than Native, and only a little lighter than half size.** `lt1` takes 11.3 / 7.3 / 7.4 ms against 14.9 / 11.0 / 10.8 at Native (the first, invalid runs) and 12.6 / 8.6 / 8.5 at Potato. `u3` and `u4` (28 % and 50 %, the same free steps) take the same GPU time, 11.6 ms in the plain. The GPU time is flat below half size, so the render scale is not a lever for a weak Mac below that.
- **It saves no memory**: `lt1` peaks at the same 12.8 to 13.2 GB as the other default-mode runs, and the file-mode runs of Ultra Potato peak at the same 6.5 / 6.5 / 7.6 to 7.9 GB as Potato (`g2b`: 6610 / 6578 / 7872).
- **30 fps and Frame Generation behave as with Potato**: 29 fps, slowest frames 36 to 40 ms, and Frame Generation raising the GPU time to 23 to 25 ms: not a step for a weak Mac.
- **The cap**: `lt6` in the default mode is stopped by the 8 GB cap, as the first runs were; file mode (`lt7`, `u2` to `u4`) completes all three routes.
- `u2` and `u4` each had 2 red lines in the plain; they were not looked into.

**A stronger Texture Memory Saver does not lower the floor.** Half size, 16x, MetalFX, file mode, 8 GB cap, `plain-run` / `village-camera`, one run ([table](2026-12-02-ocarina-of-time-best-settings/data/redo-tms-table.md)):

| Threshold, levels skipped | Game's peak (MiB) | GPU p50 (ms) |
|---|---|---|
| 512 px, 1 (the launcher's) | 6618 / 7764 | 11.64 / 7.52 |
| 256 px, 1 | 6598 / 7855 | 11.61 / 8.18 |
| 256 px, 2 (`DM_NVN_TEX_MIP_LEVELS=2`) | 6407 / 7625 | 11.81 / 7.67 |
| 128 px, 2 | 6368 / 7616 | 11.65 / 7.52 |

The village stays at 7.6 to 7.9 GB: what is left is not texture detail, so the launcher's saver stays as it is.

**The stops under an 8 GB ballast** (the first attempt, [`redo-ballast8-stops`](2026-12-02-ocarina-of-time-best-settings/data/redo-ballast8-stops-table.md), kept the ballast for `Lightest` only: critical pressure released it before the others; the others were run again in [`redo-ballast8-stops2`](2026-12-02-ocarina-of-time-best-settings/data/redo-ballast8-stops2-table.md), where the ballast stayed until the end). One run each, `plain-run` / `village-camera`:

| Stop's mix (file mode, 16x, MetalFX, Texture Memory Saver, 8 GB cap) | fps | p99 (ms) | Game's peak (MiB) | Highest pressure | Swap (MB) |
|---|---|---|---|---|---|
| Lightest: 30 fps, 50 % | 27.9 / 28.3 | 113 / 81 | 6316 / 7345 | 2 / 2 | +2615 / +1925 |
| 60 fps, Potato (67 %) | 45.4 / 49.3 | 92 / 75 | 6357 / 7647 | 2 / 2 | +2114 / +2015 |
| 60 fps, 50 % | 45.5 / 55.3 | 111 / 26 | 6306 / 7617 | 4 / 4 | +1843 / +2350 |

None is smooth under that ballast. The 60 fps mixes drop to 45 to 55 fps and the slowest frames reach 75 to 111 ms; Lightest keeps its average at 28 fps with the same stalls, which a 33 ms frame tolerates better. The 50 % mix is the better of the two 60 fps ones in the village (55 fps, 26 ms), the same in the plain, and a millisecond lighter on the GPU, so the launcher's **8 GB Mac** stop moved from 67 % to 50 %; the gap between them is one run and not a proof. The stops are the two the project can offer for a Mac with 8 GB; whether either is playable on one is not shown.

## Under memory pressure (ballast)

`ballast.py` holds memory on the 18 GB Mac so it behaves, for a run, like one with less. It reproduces the memory pressure and the swap, not the CPU, GPU or SSD of a smaller Mac, and the owner's apps (about 10 GB) count as load. `village-camera`, one run each, in the order the ballast stayed up; [the table](2026-12-02-ocarina-of-time-best-settings/data/ballast-table.md) has every figure and the invalid attempts.

| Memory taken | Configuration | fps | p99 (ms) | Over budget | Game's peak (MiB) | Highest pressure | Swap (MB) |
|---|---|---|---|---|---|---|---|
| none | file mode, Potato, Texture Memory Saver (`g2`) | 57.0 | 19.2 | 0 | 7923 | 1 | stable |
| 5 GB | the same (`b1`) | 55.7 | 20.1 | 3 | 7877 | 2 | +940 |
| 5 GB | file mode, 720p, 16x, MetalFX, Texture Memory Saver (`b3`) | 54.3 | 36.2 | 20 | 8292 | 2 | +160 |
| 5 GB | default mode, Potato (`b0`) | 52.1 | 52.4 | 32 | 13272 | 4 (critical) | +4,200 |
| 8 GB | file mode, Potato, Texture Memory Saver (`b1`) | 49.4 | 67.7 | 37 | 7536 | 4 (critical) | +2,600 (peak 7,300) |

- **With 5 GB taken** (about 13 GB left for everything), the floor of the ladder barely suffers (20 ms against 19), the 720p configuration suffers more (36 ms), and the default mode suffers most (52 ms, critical pressure, 4.2 GB of swap).
- **With 8 GB taken** (about 10 GB left), even the floor stutters: 49 fps and 68 ms, under critical pressure. The game completes.
- A Mac with 8 GB has less memory than that, so these runs show the direction, not a result for it.

## What was not measured

- A Mac with 8 GB, or any Mac but this M3 Pro with 18 GB; file mode on a real small Mac; the stuck-launch problem noted for file mode on 16 GB Macs.
- Frame Generation's input delay and artefacts, HDR picture quality, the real full-screen picture and the picture shapes other than 16:10.
- The costs of the encode thread and the game's own upscaler in file mode (measured in default mode only).
- The 30 fps configurations were run once, and without a power measurement in the low-memory runs.
- The ballast results are one run each, one value of ballast each (5 and 8 GB), and the 8 GB attempt for the 720p configuration and for the default mode was invalid.
- A real 8 GB Mac; the Ultra Potato and stop runs of the evening are one run each, and the ballast results one run each at one ballast size.

## Where the data is

[`2026-12-02-ocarina-of-time-best-settings/data/`](2026-12-02-ocarina-of-time-best-settings/data/): the tables (`screening-table.md`, `finalists-table.md`, `rerun-table.md`, `low-memory-table.md`, `file-mode-ladder-table.md`, `ballast-table.md`, and for the evening's redo `redo-ultra-table.md`, `redo-controls-table.md`, `redo-tms-table.md`, `redo-ballast8-stops-table.md`, `redo-ballast8-stops2-table.md`), one folder per phase with its index, environments and per-second samples, and `runs/` with each run's `report.json`. The configurations are in [`dm/tools/perf/battery/`](../../dm/tools/perf/battery/) (`configs_lowtech_*.tsv`, `configs_lowmem_*.tsv`, `configs_lowtech_guestfile.tsv`, `configs_redo_*.tsv`), and `ballast.py` with `run_ballast.sh` hold the memory. The captures and per-frame times of the first day's runs were not kept.
