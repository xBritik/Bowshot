| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | plain-run | 3 | 13.77 | 14.90 | 16.90 | 21.07 | 7 | 13336 | 90 | 369 | 23 | 2 | 79 | 27.1 | 2 | 58.4 | AC power |
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | gate-camera | 3 | 9.87 | 13.70 | 17.05 | 18.22 | 1 | 12765 | 74 | 235 | 22 | 2 | 472 | 31.5 | 0 | 58.5 | AC power |
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | village-camera | 3 | 9.66 | 12.15 | 17.38 | 18.77 | 1 | 13665 | 69 | 1143 | 20 | 2 | 490 | 32.1 | 0 | 57.4 | AC power |
| c2_s100_an16_pu | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 | plain-run | 3 | 14.90 | 15.82 | 17.48 | 22.59 | 7 | 13187 | 93 | 326 | 22 | 2 | 81 | 33.1 | 0 | 56.5 | AC power |
| c2_s100_an16_pu | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 | gate-camera | 3 | 10.85 | 14.62 | 17.30 | 18.85 | 1 | 13072 | 78 | 311 | 23 | 2 | -16 | 30.1 | 0 | 57.8 | AC power |
| c2_s100_an16_pu | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 | village-camera | 3 | 10.66 | 13.22 | 17.30 | 19.53 | 1 | 14158 | 75 | 1706 | 19 | 2 | 668 | 33.7 | 0 | 57.7 | AC power |
| c3_an16 | NVN_ANISO=16 | plain-run | 3 | 13.91 | 14.99 | 16.89 | 21.00 | 6 | 13379 | 88 | 364 | 22 | 2 | -64 | 32.0 | 3 | 58.5 | AC power |
| c3_an16 | NVN_ANISO=16 | gate-camera | 3 | 9.82 | 13.63 | 17.37 | 18.75 | 0 | 12983 | 68 | 322 | 23 | 2 | -32 | 30.7 | 0 | 57.5 | AC power |
| c3_an16 | NVN_ANISO=16 | village-camera | 3 | 9.69 | 12.16 | 17.41 | 19.02 | 1 | 13589 | 64 | 1416 | 20 | 2 | 404 | 26.5 | 0 | 57.3 | AC power |
| c5_an16_pu_tex | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 | plain-run | 3 | 13.87 | 14.89 | 16.91 | 20.06 | 6 | 12922 | 91 | 421 | 25 | 2 | -56 | 32.2 | 0 | 58.4 | AC power |
| c5_an16_pu_tex | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 | gate-camera | 3 | 9.82 | 13.61 | 17.33 | 18.63 | 0 | 12613 | 72 | 245 | 27 | 2 | 0 | 32.4 | 0 | 57.7 | AC power |
| c5_an16_pu_tex | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 | village-camera | 3 | 9.67 | 12.13 | 17.42 | 18.80 | 0 | 13287 | 69 | 1268 | 21 | 2 | 191 | 31.7 | 0 | 57.4 | AC power |
| c0_base | base | plain-run | 3 | 13.88 | 15.00 | 16.89 | 21.16 | 7 | 13408 | 87 | 424 | 22 | 2 | 70 | 33.1 | 2 | 58.5 | AC power |
| c0_base | base | gate-camera | 3 | 9.78 | 13.49 | 17.37 | 18.66 | 1 | 12696 | 68 | 21 | 23 | 2 | 110 | 32.4 | 0 | 57.5 | AC power |
| c0_base | base | village-camera | 3 | 9.66 | 12.15 | 17.40 | 18.88 | 1 | 13584 | 64 | 1357 | 20 | 2 | 427 | 31.7 | 0 | 57.4 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | plain-run | 1 | 15.09 | 16.43 | 17.32 | 23.28 | 8 | 13360 | - | 410 | - | - | - | - | 0 | 56.8 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | gate-camera | 1 | 11.12 | 15.12 | 17.32 | 19.11 | 0 | 12958 | - | 316 | - | - | - | - | 0 | 57.7 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | village-camera | 1 | 10.92 | 13.55 | 17.29 | 21.22 | 1 | 14004 | - | 1677 | - | - | - | - | 0 | 57.6 | AC power |

| config | differs from base | SSIM vs ref_s100_an16 | detail vs ref_s100_an16 |
|---|---|---|---|
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | 0.683 | 1.822 |
| c2_s100_an16_pu | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 | 0.673 | 1.972 |
| c3_an16 | NVN_ANISO=16 | 0.816 | 0.949 |
| c5_an16_pu_tex | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 | 0.664 | 1.606 |
| c0_base | base | 0.739 | 0.803 |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | - | - |
