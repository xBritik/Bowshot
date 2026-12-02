# Performance reports

Measurements of Bowshot on a Mac, made with the performance test of the Mac app ([the performance test in the Mac app](../development.md#the-performance-test-in-the-mac-app)). Each report is a page and a folder of data with the same name. All were measured on an Apple M3 Pro with 18 GB.

| Report | What it answers | Data |
|---|---|---|
| [The tests of 1 and 2 December and a ladder of settings](2026-12-02-ocarina-of-time-tests-and-settings-ladder.md) | Every test of those two days with its result, and the settings added step by step from the lightest to the best picture, with the cost of each, and what a Mac with less memory can do | the data folder below |
| [Best launcher settings, 2026-12-02](2026-12-02-ocarina-of-time-best-settings.md) | Which settings give the best picture, the smoothest game and the least memory risk, with rankings and the settings for a Mac with 8 GB | [`2026-12-02-ocarina-of-time-best-settings/data/`](2026-12-02-ocarina-of-time-best-settings/data/) |
| [The recovery build against 0.1.4, 2026-11-30](2026-11-30-ocarina-of-time-recovery-build.md) | How the engine move compares with 0.1.4 at the same picture size | the reports in the folder below |
| [Bowshot 0.1.1 and 0.1.4, 2026-11-30](2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4.md) | The first comparison of released versions, and its method | [`2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data/`](2026-11-30-ocarina-of-time-bowshot-0.1.1-0.1.4/data/) |

How the measurements are made, and the tools: [Tests and benchmarks](../testing-and-benchmarks.md), [the settings battery](../../dm/tools/perf/battery/README.md).

## What the data folder of the best-settings report holds

`2026-12-02-ocarina-of-time-best-settings/data/`:

| Path | Content |
|---|---|
| `screening-table.md`, `finalists-table.md`, `rerun-table.md`, `low-memory-table.md`, `file-mode-ladder-table.md`, `ballast-table.md` | The tables of medians the report is written from (`analyse.py` output): the screening, the finalists, and the same-day redo of c1 with the full-screen check |
| `crops-plain-run-night.png`, `crops-village-camera.png` | The same region of each finalist's picture, side by side |
| `screening/`, `frame-rate/`, `finalists/`, `rerun-c1/`, `rerun-fullscreen/`, `low-memory/`, `file-mode-first-runs/`, `file-mode-ladder/`, `ballast/` | One folder per phase of the battery: `index.tsv` (configuration, route, run folder), one `.env` per configuration (the complete launch environment), `util/<configuration>/<route>.tsv` (samples taken each second) |
| `runs/<date_time>/` | One run: `report.json` (the test's report: per segment frame time, GPU time, memory, settings, the Mac) and `<route>/mem.tsv` (the game's memory over the run) |

`util.tsv` columns, once a second: epoch, GPU Device Utilization %, the host's pid and age in seconds, the system's free-memory %, memory-pressure level (1 normal, 2 warning, 4 critical), swap used in MB, the whole Mac's power draw in mW.

The captures (`shot_*.png`) and the per-frame times (`frames.tsv`, 830 MB) of these runs were not kept: the tables and `report.json` hold the numbers, the two crop montages the pictures. That means `analyse.py` cannot be run again on this archive for the picture-quality and GPU-utilization columns; the other columns can be recomputed from `report.json`.
