# Ocarina of Time on the Mac: best launcher settings

Measured on 2026-12-01 and 2026-12-02 with the Mac app's performance test ([the performance test in the Mac app](../development.md#the-performance-test-in-the-mac-app)), on an Apple M3 Pro, 18 GB, macOS 26.6, always on AC power, screen awake, with the build of branch `feature/mac-recovery` that includes the 30 fps pacing fix under the deterministic clock (`fd1ba26`). The question: which launcher configuration gives the best picture while avoiding slowdowns and the memory saturation that crashes the game (the `DM_MEM_CAP_GB` watchdog, 16 in these tests). Tables and crops are in `2026-12-02-ocarina-of-time-best-settings/data/`; the scripts that ran the battery are in `dm/tools/perf/battery/`.

> **Update, 2 December afternoon.** This report is about the default memory mode. The `DM_GUEST_FILE=1` switch (file mode) halves the game's counted memory (13 GB to 6.6 to 8.8 GB), keeps the Mac's memory pressure normal and lets the game run under an 8 GB memory cap, which the default mode does not; the memory ranking below does not apply to it. [The tests and the ladder of settings](2026-12-02-ocarina-of-time-tests-and-settings-ladder.md) measure each step in file mode.

> **Update, 2 December evening.** The first Ultra Potato runs (render scale 0.2778) ran at full size because of a host bug and were redone on the fixed host: Ultra Potato is only 0.4 ms lighter than half size, so the answer below is unchanged. See [the redone runs](2026-12-02-ocarina-of-time-tests-and-settings-ladder.md#redone-on-the-fixed-host-2-december-evening).

## Answer

| Use | Configuration | Why |
|---|---|---|
| **Default (recommended)** | 60 fps, render scale 0.8889 (720p), Anisotropic filtering 16x, Final image upscaling = MetalFX (`DM_RENDER_SCALE=0.8888889 DM_NVN_ANISO=16 DM_PRESENT_UPSCALE=metalfx`) | Sharper than the base at no measurable cost: same GPU time, same frame time, same memory |
| Mac with other heavy apps open, or crashes from memory | Same, plus Texture Memory Saver 512 (`DM_NVN_TEX_MIP_SKIP=512`) | 150 to 600 MiB lower peak and the best free-memory floor (21 to 27 %), at a visibly lower texture detail than the default |
| Best picture, Mac otherwise idle | Render scale 1.0 (1440x810) with the same filtering and upscaling | Sharpest picture, but +1.5 ms p99 on running, the highest memory (14.2 GB peak over the village) and the largest swap growth |

Leave the others at their defaults: Metal 4 pipelines on, game upscaler off, HDR off, frame buffering off, encode thread off, window mode.

## Method

1. **Screening** (19 configurations, 3 routes, 1 run each): display mode, render scale (0.5, 0.6667, 0.8889, 1.0), anisotropic filtering (4x, 16x), the game's upscaler, MetalFX on the final image, HDR, Metal 4 pipelines off, frame buffering, encode thread, 16:10 picture shape, Texture Memory Saver. The base is `dm/tools/perf/perf_common.env` at 0.8889: 60 fps, game upscaler on, encode thread off, Metal 4 on, filtering off, HDR off, window mode (`data/screening-table.md`).
2. **Finalists** (5 configurations, 3 routes, 3 runs each, medians): the table below.
3. Each run records the GPU and frame times, the game's memory, the GPU utilization, the system's free-memory percentage and memory-pressure level, swap growth and the Mac's power draw (`AppleSmartBattery` `SystemLoad`), once a second. The three routes (`plain-run`, `gate-camera`, `village-camera`) use the shortened menu prelude (`dm/tools/perf/battery/perf_support_override.tsv`), the same for every run.
4. Picture quality is the mean step between neighbouring pixels (fine detail) as a fraction of the reference (100 % + 16x, no MetalFX), plus a visual check of the crops. SSIM was kept in the tables but does not discriminate: two identical settings score about 0.8 because the time of day drifts between runs.

## Finalists, median of 3 runs (plain-run / gate-camera / village-camera)

| Configuration | GPU p50 ms | Frame p99 ms | Over budget | Peak mem MiB | Mem growth MiB | Min free mem % | Swap growth MB | Detail vs reference |
|---|---|---|---|---|---|---|---|---|
| c0 base (720p) | 13.88 / 9.78 / 9.66 | 21.16 / 18.66 / 18.88 | 7 / 1 / 1 | 13408 / 12696 / 13584 | 424 / 21 / 1357 | 22 / 23 / 20 | 70 / 110 / 427 | 0.80 |
| c3 16x | 13.91 / 9.82 / 9.69 | 21.00 / 18.75 / 19.02 | 6 / 0 / 1 | 13379 / 12983 / 13589 | 364 / 322 / 1416 | 22 / 23 / 20 | -64 / -32 / 404 | 0.95 |
| **c1 16x + MetalFX final (recommended)** | 13.78 / 9.87 / 9.66 | 21.25 / 18.22 / 18.77 | 7 / 1 / 1 | 13100 / 12765 / 13665 | 296 / 235 / 1143 | 23 / 22 / 20 | 175 / 472 / 490 | 1.82 |
| c5 c1 + Texture Memory Saver 512 | 13.87 / 9.82 / 9.67 | 20.06 / 18.63 / 18.80 | 6 / 0 / 0 | 12922 / 12613 / 13287 | 421 / 245 / 1268 | 25 / 27 / 21 | -56 / 0 / 191 | 1.61 |
| c2 c1 at render scale 1.0 | 14.90 / 10.85 / 10.66 | 22.59 / 18.85 / 19.53 | 7 / 1 / 1 | 13187 / 13072 / 14158 | 326 / 311 / 1706 | 22 / 23 / 19 | 81 / -16 / 668 | 1.97 |

Every run ended well (status ok), every configuration held 56.5 to 58.5 fps in the capped route and reached memory-pressure level 2 (warning), which also happens on the base: on this 18 GB Mac the pressure level does not separate configurations. Red lines: 2 on `plain-run` for c1 and c0, 3 for c3, none elsewhere (not analysed one by one; the base has them too).

## Rankings

**Visual quality** (detail against the reference and side-by-side crops of the same region): c2 (100 % + MetalFX) > c1 (720p + MetalFX) > c5 (c1 with lower texture detail) > c3 (16x only) > c0 (base). The MetalFX final image gives clearly crisper foliage and stone edges at 720p and 1.0; it over-sharpens a little at high-contrast edges and in dark grass (seen in the crops; they show the game's own picture and are not kept in the repository), so a detail ratio above 1 is partly sharpening, not extra real detail. 16x filtering is a real gain over the base for no cost.

**Smoothness** (frame p99, over-budget frames, GPU p50): c5 ≈ c1 ≈ c3 ≈ c0 (within 1.1 ms p99 and 0.1 ms GPU p50, below the noise of about 3 to 4 %) > c2 (+1.5 ms p99 running, +1 ms GPU p50). All finalists hold the 60 fps frame time except for a few over-budget frames per route.

**Memory** (peak against the 16 GB cap, free-memory floor, growth, swap): c5 (peak 12.6 to 13.3 GB, floor 21 to 27 %) > c3 ≈ c0 ≈ c1 (13.0 to 13.7 GB, floor 20 to 23 %) > c2 (up to 14.2 GB, floor 19 %, +1.7 GB growth and +668 MB swap over the village). Headroom to 16 GB is 2.7 GB for c5 and 1.8 GB for c2 at their worst route.

**Overall** (best picture among the configurations that are not worse on smoothness and memory): c1 first. c5 first if memory is the constraint, c2 only on an idle Mac.

## What did not help (screening)

- **Metal 4 pipelines off**: 722 s of pipeline recompilation at every start and a worse p99.
- **Frame buffering** (`DM_PRESENT_SNAP=1`): p99 of 25.2 ms.
- **Encode thread**: +330 to +540 MiB of memory for no gain.
- **HDR**: no measured gain; its picture is brighter by design and does not compare.
- **The game's upscaler against MetalFX final**: slower and less sharp (detail 0.76).
- **Render scale below 0.8889**: 0.6667 keeps 0.68 of the reference's detail and 0.5 keeps 0.60, for a GPU time 15 to 30 % lower; worth it only on a slower Mac.
- **Full screen**: 3 runs of c1 in full screen (`DM_FULLSCREEN=1`, same day as the finalists) give a p99 0.3 to 1.0 ms higher on every route (22.24 / 19.01 / 19.06 ms against 21.25 / 18.22 / 18.77), GPU p50 0.1 to 0.3 ms higher and no memory gain: not better than the window, so not a finalist (the single run that had shown 26.5 ms was not reproduced, the real difference is small).
- **16:10**: the picture costs 10 % less GPU but is not the same window, so it does not compare.

## Frame Generation (60 fps, 30 fps, 30 fps with Frame Generation)

After the 30 fps pacing fix (`fd1ba26`; before it a "30 fps" test ran at 60 fps under the deterministic clock), 3 runs of each: the Mac's power draw is 27 to 31 W at 60 fps, 17.2 W at 30 fps and 19.4 W at 30 fps with Frame Generation, so about 35 % less than 60 fps. The 99th percentile frame time is 48 ms at 30 fps and 39 ms with Frame Generation. GPU time and utilization cannot compare 30 and 60 fps (the GPU lowers its clock and the host counts the time command buffers wait: 31 ms and 94 % at 30 fps). Whether Frame Generation looks better than 60 fps is not answered: at 60 fps the game is fluid at no extra cost on this Mac, and Frame Generation is for saving power or reaching a smooth picture on a weaker Mac. Its input latency and artefacts were not measured.

## Not measured, and limits

- HDR picture quality, Frame Generation latency and artefacts, the real full-screen mode, and the picture-shape options other than 16:10.
- The screening (19 configurations, 1 run each) and the Frame Generation runs were taken on 2026-12-01, with `mediaanalysisd` using a core; the finalists, `c1 plain-run` (redone) and the full-screen check on 2026-12-02, when it was idle. The base measured on both days agrees within 1 % on GPU, 4 % on p99 and 3 % on memory, and `c1 plain-run` redone the second day agrees with its first-day values (GPU 13.78 against 13.77 ms, p99 21.25 against 21.07 ms, peak 13.10 against 13.34 GB). Screening-only results (render scales, upscaler, HDR, frame buffering, encode thread, Metal 4, Frame Generation) were not redone because none of them can become a finalist.
- `village-camera` GPU p50 was bimodal (8.5 or 14 ms) in single-run screening; with 3 runs every finalist sits at 9.7 to 10.7 ms, so that was not a setting effect. The cause of the bimodality is not looked into.
- One Mac, one scene set (a plain, a gate and a village, in the evening), 3 runs; differences of 3 to 4 % are not significant, and the Mac power numbers vary by 5 W between identical runs, so they are used only for the 30 fps comparison where the difference is 10 W or more.
- The scripts under `dm/tools/perf/battery/` are tied to Ocarina of Time and its launcher settings; they are the record of the procedure, not a general tool.
