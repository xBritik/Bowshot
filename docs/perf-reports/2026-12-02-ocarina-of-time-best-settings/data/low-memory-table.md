Low-memory Mac checks of 2026-12-02: the output of `analyse.py`. Median of the runs listed (`lt0` to `lt2` two runs, `lt3` and `lt5` one run). Power and GPU utilization are `-` for `lt3` because its sampler file has no usable samples. `lt6` (the 8 GB memory cap) is not in the table: the game was stopped at frame 300 of 4,550. At 30 fps the GPU time includes the time command buffers wait, so it does not compare with 60 fps.

| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| lt0_potato_default | RENDER_SCALE=0.6666667 | plain-run | 2 | 12.53 | 13.59 | 17.06 | 19.16 | 5 | 13012 | 80 | 418 | 22 | 2 | 893 | 25.5 | 0 | 58.1 | AC power |
| lt0_potato_default | RENDER_SCALE=0.6666667 | gate-camera | 2 | 8.62 | 12.23 | 17.58 | 19.03 | 0 | 12792 | 60 | 302 | 22 | 2 | -130 | 28.4 | 0 | 56.8 | AC power |
| lt0_potato_default | RENDER_SCALE=0.6666667 | village-camera | 2 | 10.97 | 13.86 | 17.45 | 19.91 | 2 | 13194 | 63 | 869 | 20 | 2 | 564 | 27.5 | 0 | 56.9 | AC power |
| lt1_ultra | RENDER_SCALE=0.2777778 | plain-run | 2 | 14.93 | 16.18 | 17.26 | 22.41 | 8 | 13241 | 91 | 332 | 22 | 2 | -454 | 28.9 | 2 | 56.9 | AC power |
| lt1_ultra | RENDER_SCALE=0.2777778 | gate-camera | 2 | 11.02 | 14.83 | 17.30 | 18.66 | 0 | 12874 | 75 | 294 | 22 | 2 | -120 | 35.5 | 2 | 57.8 | AC power |
| lt1_ultra | RENDER_SCALE=0.2777778 | village-camera | 2 | 10.84 | 13.43 | 17.35 | 20.31 | 2 | 14014 | 71 | 880 | 18 | 2 | 936 | 31.3 | 2 | 57.3 | AC power |
| lt2_ultra_tex | RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | plain-run | 2 | 14.97 | 16.30 | 17.26 | 22.21 | 8 | 12654 | 91 | 344 | 22 | 2 | 91 | 20.3 | 6 | 57.0 | AC power |
| lt2_ultra_tex | RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | gate-camera | 2 | 10.94 | 14.77 | 17.27 | 19.13 | 0 | 12596 | 75 | 265 | 23 | 2 | -496 | 31.2 | 2 | 57.8 | AC power |
| lt2_ultra_tex | RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | village-camera | 2 | 10.82 | 13.45 | 17.34 | 21.07 | 4 | 13574 | 68 | 1510 | 20 | 2 | 711 | 12.6 | 2 | 57.3 | AC power |
| lt3_ultra_tex_30 | FPS_TARGET=30 RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | plain-run | 1 | 23.25 | 34.54 | 34.28 | 41.60 | 1200 | 12738 | - | 328 | 24 | 2 | -12 | - | 1 | 28.6 | AC power |
| lt3_ultra_tex_30 | FPS_TARGET=30 RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | gate-camera | 1 | 12.38 | 33.02 | 34.30 | 36.80 | 800 | 12632 | - | 321 | 24 | 2 | -72 | - | 1 | 29.1 | AC power |
| lt3_ultra_tex_30 | FPS_TARGET=30 RENDER_SCALE=0.2777778 NVN_TEX_MIP_SKIP=512 | village-camera | 1 | 10.97 | 13.40 | 34.57 | 36.13 | 800 | 13352 | - | 1450 | 20 | 2 | 785 | - | 1 | 28.8 | AC power |
| lt5_potato_tex_30 | FPS_TARGET=30 RENDER_SCALE=0.6666667 NVN_TEX_MIP_SKIP=512 | plain-run | 1 | 31.33 | 36.51 | 34.00 | 49.73 | 1200 | 12862 | 94 | 470 | 22 | 2 | 370 | 24.5 | 0 | 28.8 | AC power |
