The 2026-12-02 checks: `c1_an16_pu` plain-run redone on the same day as the other finalists (its gate-camera and village-camera rows are the finalists' of that day), and c1 in full screen (`DM_FULLSCREEN=1`). Median of 3 runs. Output of `analyse.py` before the captures and `frames.tsv` were removed.

| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | plain-run | 3 | 13.78 | 14.76 | 16.88 | 21.25 | 7 | 13100 | 90 | 296 | 23 | 2 | 175 | 30.0 | 2 | 58.5 | AC power |
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | gate-camera | 3 | 9.87 | 13.70 | 17.05 | 18.22 | 1 | 12765 | 74 | 235 | 22 | 2 | 472 | 31.5 | 0 | 58.5 | AC power |
| c1_an16_pu | PRESENT_UPSCALE=metalfx NVN_ANISO=16 | village-camera | 3 | 9.66 | 12.15 | 17.38 | 18.77 | 1 | 13665 | 69 | 1143 | 20 | 2 | 490 | 32.1 | 0 | 57.4 | AC power |
| c6_c1_full | PRESENT_UPSCALE=metalfx NVN_ANISO=16 FULLSCREEN=1 | plain-run | 3 | 13.86 | 15.05 | 16.89 | 22.24 | 7 | 13058 | 90 | 351 | 23 | 2 | 105 | 28.7 | 1 | 58.4 | AC power |
| c6_c1_full | PRESENT_UPSCALE=metalfx NVN_ANISO=16 FULLSCREEN=1 | gate-camera | 3 | 10.14 | 13.99 | 17.38 | 19.01 | 1 | 12977 | 74 | 272 | 22 | 2 | 3 | 38.2 | 0 | 57.4 | AC power |
| c6_c1_full | PRESENT_UPSCALE=metalfx NVN_ANISO=16 FULLSCREEN=1 | village-camera | 3 | 9.97 | 12.44 | 17.44 | 19.06 | 2 | 13552 | 70 | 1130 | 20 | 2 | 484 | 35.1 | 0 | 57.2 | AC power |
