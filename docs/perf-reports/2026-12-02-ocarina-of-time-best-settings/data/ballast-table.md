Memory-ballast checks of 2026-12-02: `village-camera`, one run each, with `ballast.py` holding memory so the Mac behaves, for the run, like one with less (it reproduces the memory pressure and the swap, not the CPU, the GPU or the SSD of a smaller Mac; the apps open on the Mac, about 10 GB, count as load). The numbers are read from each run's `report.json` and its per-second `util` samples in `ballast/`. `fps` is the mean of the measured segment.

| Ballast | Configuration | Valid | fps | GPU p50 (ms) | p99 (ms) | Over budget | Game's peak (MiB) | Max pressure | Min free memory | Swap (MB) |
|---|---|---|---|---|---|---|---|---|---|---|
| none (`g2`, 2 runs) | file mode, Potato, Texture Memory Saver | yes | 57.0 | 8.27 | 19.18 | 0 | 7923 | 1 | 38 % | stable |
| 5 GB | `b1` file mode, Potato, Texture Memory Saver (cap 8 GB) | yes | 55.7 | 8.44 | 20.10 | 3 | 7877 | 2 | 24 % | 3727 to 4667 |
| 5 GB | `b3` file mode, 720p, 16x, MetalFX, Texture Memory Saver (cap 8 GB) | yes | 54.3 | 13.18 | 36.16 | 20 | 8292 | 2 | 21 % | 4667 to 4827 |
| 5 GB | `b0` default mode, Potato (cap 16 GB) | yes | 52.1 | 8.70 | 52.42 | 32 | 13272 | **4** | 20 % | 4819 to 8989 |
| 8 GB | `b1` | yes | 49.4 | 8.74 | 67.71 | 37 | 7536 | **4** | 22 % | 3344 to 5918 (peak 7332) |
| 8 GB | `b3` | no: the ballast was released by critical pressure about 33 s into the run | | | | | | | | |
| 8 GB | `b0` | no: the ballast was already released | | | | | | | | |

Two earlier attempts at 8 GB were not valid: in the first, the ballast was released by critical memory pressure 49 s into `b0` (default mode, 13.5 GB), so the two file-mode runs after it had no ballast (`ballast/out_ballast8`); in the second, the same happened during `b3`. The order of the configurations was then changed to put the default mode last.
