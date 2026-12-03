| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| B0a | base | plain-run | 1 | 13.94 | 15.14 | 16.92 | 22.14 | 7 | 13054 | 87 | 341 | 21 | 2 | 771 | 30.9 | 1 | 58.2 | AC power |
| B0a | base | gate-camera | 1 | 9.95 | 13.52 | 17.40 | 18.72 | 0 | 12929 | 68 | 261 | 22 | 2 | 139 | 31.4 | 0 | 57.4 | AC power |
| B0a | base | village-camera | 1 | 9.76 | 12.43 | 17.45 | 18.96 | 1 | 13532 | 64 | 1333 | 20 | 2 | 581 | 32.1 | 0 | 57.3 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | plain-run | 1 | 15.09 | 16.43 | 17.32 | 23.28 | 8 | 13360 | 91 | 410 | 21 | 2 | 55 | 31.3 | 0 | 56.8 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | gate-camera | 1 | 11.12 | 15.12 | 17.32 | 19.11 | 0 | 12958 | 77 | 316 | 25 | 2 | -104 | 29.6 | 0 | 57.7 | AC power |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | village-camera | 1 | 10.92 | 13.55 | 17.29 | 21.22 | 1 | 14004 | 72 | 1677 | 19 | 2 | 801 | 32.5 | 0 | 57.6 | AC power |
| s050 | RENDER_SCALE=0.5 | plain-run | 1 | 11.70 | 12.76 | 17.17 | 19.61 | 6 | 12886 | 76 | 446 | 22 | 2 | -1479 | 32.3 | 0 | 57.8 | AC power |
| s050 | RENDER_SCALE=0.5 | gate-camera | 1 | 7.77 | 11.25 | 17.60 | 19.20 | 0 | 12751 | 55 | 260 | 22 | 2 | -4 | 26.3 | 0 | 56.8 | AC power |
| s050 | RENDER_SCALE=0.5 | village-camera | 1 | 12.98 | 16.88 | 17.38 | 20.27 | 3 | 13060 | 71 | 742 | 21 | 2 | 353 | 29.2 | 0 | 57.1 | AC power |
| s0667 | RENDER_SCALE=0.6666667 | plain-run | 1 | 12.58 | 13.68 | 17.05 | 22.85 | 8 | 12960 | 81 | 324 | 22 | 2 | -177 | 31.6 | 0 | 58.0 | AC power |
| s0667 | RENDER_SCALE=0.6666667 | gate-camera | 1 | 8.59 | 12.28 | 17.61 | 19.04 | 0 | 12808 | 59 | 237 | 22 | 2 | 103 | 23.0 | 0 | 56.8 | AC power |
| s0667 | RENDER_SCALE=0.6666667 | village-camera | 1 | 8.45 | 11.16 | 17.54 | 19.09 | 1 | 13159 | 56 | 367 | 20 | 2 | 402 | 25.5 | 0 | 56.9 | AC power |
| s0778 | RENDER_SCALE=0.7777778 | plain-run | 1 | 13.13 | 14.24 | 16.98 | 20.00 | 8 | 12977 | 84 | 374 | 21 | 2 | 200 | 30.1 | 0 | 58.2 | AC power |
| s0778 | RENDER_SCALE=0.7777778 | gate-camera | 1 | 9.14 | 12.78 | 17.48 | 19.05 | 1 | 12906 | 64 | 221 | 22 | 2 | -17 | 29.0 | 0 | 57.1 | AC power |
| s0778 | RENDER_SCALE=0.7777778 | village-camera | 1 | 14.22 | 16.90 | 17.29 | 20.79 | 3 | 13379 | 78 | 461 | 20 | 2 | 308 | 30.0 | 0 | 57.3 | AC power |
| s100 | RENDER_SCALE=1.0 | plain-run | 1 | 15.05 | 16.26 | 17.34 | 21.73 | 5 | 13370 | 91 | 432 | 21 | 2 | 13 | 28.1 | 2 | 57.0 | AC power |
| s100 | RENDER_SCALE=1.0 | gate-camera | 1 | 10.96 | 14.59 | 17.27 | 18.70 | 0 | 13018 | 76 | 119 | 23 | 2 | -144 | 24.3 | 0 | 57.8 | AC power |
| s100 | RENDER_SCALE=1.0 | village-camera | 1 | 10.82 | 13.39 | 17.33 | 19.39 | 1 | 13986 | 72 | 1824 | 18 | 2 | 731 | 27.5 | 0 | 57.6 | AC power |
| up_game | UPSCALER=game | plain-run | 1 | 14.64 | 15.71 | 17.02 | 24.87 | 10 | 12976 | 90 | 411 | 21 | 2 | 490 | 31.5 | 0 | 57.5 | AC power |
| up_game | UPSCALER=game | gate-camera | 1 | 10.57 | 14.30 | 17.38 | 18.69 | 0 | 12541 | 72 | 277 | 22 | 2 | 120 | 29.3 | 0 | 57.6 | AC power |
| up_game | UPSCALER=game | village-camera | 1 | 10.44 | 13.05 | 17.39 | 19.04 | 2 | 13523 | 69 | 972 | 20 | 2 | 630 | 27.8 | 0 | 57.3 | AC power |
| pu_metalfx | PRESENT_UPSCALE=metalfx | plain-run | 1 | 14.05 | 15.27 | 16.93 | 21.25 | 7 | 13379 | 92 | 413 | 22 | 2 | -25 | 29.8 | 0 | 58.3 | AC power |
| pu_metalfx | PRESENT_UPSCALE=metalfx | gate-camera | 1 | 9.95 | 13.84 | 17.41 | 18.64 | 0 | 12928 | 73 | 279 | 24 | 2 | -144 | 24.3 | 0 | 57.5 | AC power |
| pu_metalfx | PRESENT_UPSCALE=metalfx | village-camera | 1 | 9.83 | 12.39 | 17.47 | 19.35 | 2 | 13608 | 69 | 583 | 19 | 2 | 391 | 31.2 | 0 | 57.0 | AC power |
| an04 | NVN_ANISO=4 | plain-run | 1 | 13.73 | 14.82 | 16.88 | 20.90 | 7 | 13311 | 86 | 316 | 23 | 2 | -215 | 28.7 | 0 | 58.5 | AC power |
| an04 | NVN_ANISO=4 | gate-camera | 1 | 9.71 | 13.41 | 17.40 | 18.65 | 0 | 12933 | 67 | 315 | 30 | 2 | -1284 | 26.5 | 0 | 57.4 | AC power |
| an04 | NVN_ANISO=4 | village-camera | 1 | 9.58 | 12.09 | 17.49 | 18.89 | 1 | 13879 | 63 | 1495 | 21 | 2 | 190 | 25.0 | 0 | 57.1 | AC power |
| an16 | NVN_ANISO=16 | plain-run | 1 | 13.79 | 15.03 | 16.88 | 20.17 | 7 | 13334 | 86 | 443 | 25 | 2 | -96 | 23.6 | 0 | 58.5 | AC power |
| an16 | NVN_ANISO=16 | gate-camera | 1 | 10.10 | 13.75 | 17.45 | 18.73 | 1 | 12931 | 69 | 265 | 22 | 2 | 25 | 19.2 | 0 | 57.4 | AC power |
| an16 | NVN_ANISO=16 | village-camera | 1 | 9.87 | 12.48 | 17.47 | 18.98 | 1 | 13471 | 65 | 1331 | 20 | 2 | 487 | 29.3 | 0 | 57.2 | AC power |
| hdr1 | HDR=1 | plain-run | 1 | 14.05 | 15.26 | 16.93 | 21.74 | 7 | 13280 | 88 | 423 | 21 | 2 | -13 | 30.0 | 0 | 58.2 | AC power |
| hdr1 | HDR=1 | gate-camera | 1 | 9.96 | 13.67 | 17.47 | 18.67 | 0 | 12943 | 70 | 261 | 25 | 2 | -64 | 29.6 | 0 | 57.4 | AC power |
| hdr1 | HDR=1 | village-camera | 1 | 9.80 | 12.36 | 17.43 | 18.94 | 1 | 13830 | 65 | 843 | 20 | 2 | 512 | 28.8 | 0 | 57.2 | AC power |
| mtl4_off | PSO_MTL4=0 | plain-run | 1 | 13.85 | 15.12 | 16.95 | 25.96 | 13 | 13230 | 86 | 357 | 22 | 2 | 1069 | 45.5 | 0 | 56.9 | AC power |
| snap_on | PRESENT_SNAP=1 | plain-run | 1 | 14.29 | 15.91 | 17.23 | 25.23 | 13 | 13091 | 88 | 448 | 21 | 2 | 741 | 37.0 | 1 | 56.2 | AC power |
| snap_on | PRESENT_SNAP=1 | gate-camera | 1 | 10.00 | 13.74 | 17.33 | 18.63 | 0 | 12957 | 71 | 353 | 22 | 2 | -152 | 31.7 | 0 | 57.6 | AC power |
| snap_on | PRESENT_SNAP=1 | village-camera | 1 | 14.07 | 16.32 | 17.20 | 20.23 | 2 | 13654 | 79 | 1459 | 20 | 2 | 797 | 29.2 | 0 | 57.5 | AC power |
| enc_on | NVN_ENC_THREAD=1 | plain-run | 1 | 14.22 | 15.53 | 17.11 | 22.77 | 7 | 13387 | 88 | 373 | 21 | 2 | 69 | 29.2 | 0 | 57.5 | AC power |
| enc_on | NVN_ENC_THREAD=1 | gate-camera | 1 | 10.33 | 13.70 | 17.37 | 18.77 | 1 | 13144 | 71 | 358 | 23 | 2 | -200 | 31.1 | 0 | 57.4 | AC power |
| enc_on | NVN_ENC_THREAD=1 | village-camera | 1 | 10.01 | 12.70 | 17.47 | 18.86 | 1 | 14072 | 66 | 1599 | 19 | 2 | 646 | 28.2 | 0 | 57.2 | AC power |
| asp_16_10 | SCREEN_ASPECT=1.6 | plain-run | 1 | 12.48 | 13.72 | 17.01 | 19.21 | 7 | 13299 | 80 | 430 | 22 | 2 | -69 | 29.1 | 0 | 58.2 | AC power |
| asp_16_10 | SCREEN_ASPECT=1.6 | gate-camera | 1 | 8.82 | 12.13 | 17.55 | 18.96 | 2 | 12832 | 61 | 287 | 25 | 2 | -56 | 28.9 | 0 | 56.9 | AC power |
| asp_16_10 | SCREEN_ASPECT=1.6 | village-camera | 1 | 8.65 | 11.08 | 17.56 | 19.09 | 0 | 13519 | 57 | 1294 | 20 | 2 | 477 | 32.2 | 0 | 56.9 | AC power |
| full | FULLSCREEN=1 | plain-run | 1 | 14.11 | 15.21 | 16.94 | 26.53 | 12 | 13148 | 88 | 331 | 22 | 2 | -21 | 33.1 | 0 | 57.9 | AC power |
| full | FULLSCREEN=1 | gate-camera | 1 | 9.95 | 13.76 | 17.34 | 18.99 | 1 | 12927 | 69 | 243 | 22 | 2 | -490 | 8.4 | 0 | 57.4 | AC power |
| full | FULLSCREEN=1 | village-camera | 1 | 9.85 | 12.25 | 17.45 | 19.09 | 0 | 13565 | 65 | 1213 | 20 | 2 | 711 | 28.4 | 0 | 57.2 | AC power |
| fps30 | FPS_TARGET=30 | plain-run | 1 | 31.41 | 36.69 | 33.98 | 47.98 | 1200 | 13394 | 94 | 400 | 21 | 2 | 316 | 14.7 | 0 | 28.8 | AC power |
| fps30 | FPS_TARGET=30 | gate-camera | 1 | 31.00 | 37.20 | 34.17 | 43.14 | 800 | 12982 | 94 | 424 | 22 | 2 | 100 | 18.9 | 0 | 28.7 | AC power |
| fps30 | FPS_TARGET=30 | village-camera | 1 | 30.81 | 36.38 | 34.06 | 41.21 | 800 | 13534 | 94 | 844 | 20 | 2 | 301 | 18.1 | 0 | 28.9 | AC power |
| fps30_fg | FPS_TARGET=30 FRAMEGEN=1 | plain-run | 1 | 26.18 | 29.97 | 34.11 | 39.35 | 1200 | 13386 | 94 | 455 | 21 | 2 | 237 | 20.1 | 0 | 29.1 | AC power |
| fps30_fg | FPS_TARGET=30 FRAMEGEN=1 | gate-camera | 1 | 24.84 | 29.71 | 34.23 | 36.10 | 800 | 13082 | 94 | 181 | 22 | 2 | 33 | 21.0 | 0 | 29.2 | AC power |
| fps30_fg | FPS_TARGET=30 FRAMEGEN=1 | village-camera | 1 | 24.64 | 28.77 | 34.17 | 35.77 | 800 | 13453 | 94 | 882 | 20 | 2 | 290 | 17.2 | 0 | 29.2 | AC power |
| B0b | base | plain-run | 1 | 14.05 | 15.23 | 16.91 | 23.13 | 8 | 13314 | 88 | 314 | 22 | 2 | -0 | 30.9 | 0 | 58.3 | AC power |
| B0b | base | gate-camera | 1 | 9.94 | 13.70 | 17.43 | 18.81 | 0 | 12955 | 68 | 228 | 25 | 2 | -24 | 29.9 | 0 | 57.4 | AC power |
| B0b | base | village-camera | 1 | 9.55 | 12.01 | 17.49 | 18.89 | 0 | 13835 | 62 | 1489 | 21 | 2 | 124 | 21.3 | 0 | 57.2 | AC power |

| config | differs from base | SSIM vs ref_s100_an16 | detail vs ref_s100_an16 |
|---|---|---|---|
| B0a | base | 0.771 | 0.818 |
| ref_s100_an16 | RENDER_SCALE=1.0 NVN_ANISO=16 | - | - |
| s050 | RENDER_SCALE=0.5 | 0.746 | 0.602 |
| s0667 | RENDER_SCALE=0.6666667 | 0.750 | 0.676 |
| s0778 | RENDER_SCALE=0.7777778 | 0.740 | 0.752 |
| s100 | RENDER_SCALE=1.0 | 0.771 | 0.863 |
| up_game | UPSCALER=game | 0.783 | 0.758 |
| pu_metalfx | PRESENT_UPSCALE=metalfx | 0.672 | 1.468 |
| an04 | NVN_ANISO=4 | 0.741 | 0.954 |
| an16 | NVN_ANISO=16 | 0.741 | 0.951 |
| hdr1 | HDR=1 | 0.763 | 0.808 |
| mtl4_off | PSO_MTL4=0 | 0.734 | 0.882 |
| snap_on | PRESENT_SNAP=1 | 0.773 | 0.807 |
| enc_on | NVN_ENC_THREAD=1 | 0.782 | 0.816 |
| asp_16_10 | SCREEN_ASPECT=1.6 | - | - |
| full | FULLSCREEN=1 | 0.774 | 0.803 |
| fps30 | FPS_TARGET=30 | 0.710 | 0.752 |
| fps30_fg | FPS_TARGET=30 FRAMEGEN=1 | - | - |
| B0b | base | 0.743 | 0.807 |
