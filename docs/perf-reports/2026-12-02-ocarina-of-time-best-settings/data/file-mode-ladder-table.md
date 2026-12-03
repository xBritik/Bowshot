The ladder of 2026-12-02 in file mode (`DM_GUEST_FILE=1`, memory cap 16 GB, so that nothing was cut): `analyse.py` output, median of 2 runs, picture quality against `g0_ref_native_16x` (Native, 16x, no final-image upscaling). Every run ended well. `village-camera` GPU time is bimodal (about 8.5 or 10.6 ms) in single runs, not tied to a setting.

| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| g0_ref_native_16x | RENDER_SCALE=1.0 NVN_ANISO=16 GUEST_FILE=1 | plain-run | 2 | 15.12 | 16.38 | 17.54 | 27.08 | 14 | 7207 | 91 | 278 | 36 | 1 | 47 | 27.1 | 0 | 55.9 | AC power |
| g0_ref_native_16x | RENDER_SCALE=1.0 NVN_ANISO=16 GUEST_FILE=1 | gate-camera | 2 | 10.83 | 14.56 | 17.03 | 18.73 | 0 | 7206 | 75 | 258 | 36 | 1 | 1 | 33.6 | 0 | 58.5 | AC power |
| g0_ref_native_16x | RENDER_SCALE=1.0 NVN_ANISO=16 GUEST_FILE=1 | village-camera | 2 | 11.21 | 13.88 | 17.02 | 21.04 | 1 | 8829 | 77 | 1719 | 30 | 1 | 89 | 36.8 | 0 | 58.5 | AC power |
| g1_gf_potato | RENDER_SCALE=0.6666667 GUEST_FILE=1 | plain-run | 2 | 12.57 | 13.56 | 16.85 | 28.32 | 14 | 7066 | 81 | 228 | 38 | 1 | 97 | 24.9 | 0 | 58.4 | AC power |
| g1_gf_potato | RENDER_SCALE=0.6666667 GUEST_FILE=1 | gate-camera | 2 | 8.46 | 12.10 | 17.16 | 18.32 | 0 | 6988 | 61 | 241 | 40 | 1 | -1 | 25.4 | 0 | 58.2 | AC power |
| g1_gf_potato | RENDER_SCALE=0.6666667 GUEST_FILE=1 | village-camera | 2 | 8.27 | 10.56 | 17.44 | 19.14 | 0 | 8269 | 56 | 1071 | 36 | 1 | -535 | 26.4 | 0 | 57.2 | AC power |
| g2_gf_potato_tms | RENDER_SCALE=0.6666667 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 12.51 | 13.50 | 17.01 | 25.37 | 10 | 6620 | 80 | 182 | 42 | 1 | 40 | 30.2 | 0 | 58.0 | AC power |
| g2_gf_potato_tms | RENDER_SCALE=0.6666667 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 8.48 | 12.02 | 17.45 | 20.64 | 4 | 6606 | 60 | 122 | 42 | 1 | -21 | 32.2 | 0 | 56.6 | AC power |
| g2_gf_potato_tms | RENDER_SCALE=0.6666667 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 8.27 | 10.59 | 17.53 | 19.18 | 0 | 7923 | 55 | 1151 | 38 | 1 | 0 | 25.1 | 0 | 57.0 | AC power |
| g3_gf_720_tms | NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 13.94 | 15.14 | 16.92 | 25.77 | 10 | 6715 | 87 | 253 | 42 | 1 | -0 | 32.8 | 0 | 58.3 | AC power |
| g3_gf_720_tms | NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 9.79 | 13.51 | 17.35 | 18.80 | 1 | 6714 | 69 | 234 | 42 | 1 | -2 | 23.1 | 0 | 57.5 | AC power |
| g3_gf_720_tms | NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 9.64 | 12.03 | 17.47 | 19.08 | 0 | 8233 | 64 | 1533 | 36 | 1 | 11 | 25.2 | 0 | 57.2 | AC power |
| g4_gf_720_16x_tms | NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 13.98 | 15.12 | 16.90 | 24.74 | 8 | 6572 | 88 | 231 | 42 | 1 | 52 | 32.2 | 2 | 58.4 | AC power |
| g4_gf_720_16x_tms | NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 9.81 | 13.66 | 17.35 | 18.72 | 0 | 6734 | 68 | 330 | 42 | 1 | 3 | 33.0 | 0 | 57.5 | AC power |
| g4_gf_720_16x_tms | NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 9.68 | 12.12 | 17.41 | 18.99 | 1 | 8348 | 65 | 1706 | 36 | 1 | -9 | 30.5 | 0 | 57.2 | AC power |
| g5_gf_720_16x_mfx_tms | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 13.92 | 14.91 | 16.97 | 25.18 | 9 | 6734 | 90 | 245 | 42 | 1 | 34 | 36.7 | 0 | 58.0 | AC power |
| g5_gf_720_16x_mfx_tms | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 9.75 | 13.59 | 17.34 | 18.69 | 1 | 6726 | 72 | 246 | 42 | 1 | -22 | 33.2 | 0 | 57.5 | AC power |
| g5_gf_720_16x_mfx_tms | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 9.64 | 12.05 | 17.42 | 18.93 | 0 | 8346 | 68 | 1411 | 36 | 1 | -2 | 29.1 | 0 | 57.3 | AC power |
| g6_gf_native_16x_mfx_tms | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 14.92 | 15.78 | 17.54 | 28.21 | 12 | 6757 | 93 | 166 | 42 | 1 | 11 | 25.0 | 0 | 56.2 | AC power |
| g6_gf_native_16x_mfx_tms | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 10.80 | 14.62 | 17.23 | 18.78 | 0 | 6848 | 78 | 214 | 42 | 1 | 0 | 30.9 | 0 | 58.0 | AC power |
| g6_gf_native_16x_mfx_tms | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 10.66 | 13.09 | 17.29 | 18.86 | 0 | 8590 | 75 | 1774 | 34 | 1 | -6 | 28.9 | 0 | 57.8 | AC power |
| g2a_gf_potato_16x_tms | RENDER_SCALE=0.6666667 NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 12.62 | 13.77 | 17.05 | 24.27 | 8 | 6596 | 81 | 214 | 43 | 1 | -155 | 27.8 | 2 | 58.0 | AC power |
| g2a_gf_potato_16x_tms | RENDER_SCALE=0.6666667 NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 8.66 | 12.29 | 17.52 | 19.01 | 0 | 6542 | 61 | 188 | 43 | 1 | -15 | 30.4 | 0 | 57.0 | AC power |
| g2a_gf_potato_16x_tms | RENDER_SCALE=0.6666667 NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 8.48 | 10.82 | 17.59 | 19.09 | 0 | 7756 | 56 | 1119 | 38 | 1 | -39 | 27.6 | 0 | 56.8 | AC power |
| g2b_gf_potato_16x_mfx_tms | RENDER_SCALE=0.6666667 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | plain-run | 2 | 12.64 | 13.80 | 17.03 | 24.73 | 10 | 6610 | 84 | 178 | 42 | 1 | -9 | 19.5 | 0 | 57.9 | AC power |
| g2b_gf_potato_16x_mfx_tms | RENDER_SCALE=0.6666667 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | gate-camera | 2 | 8.68 | 12.27 | 17.50 | 18.93 | 0 | 6578 | 65 | 223 | 42 | 1 | -7 | 30.0 | 0 | 57.1 | AC power |
| g2b_gf_potato_16x_mfx_tms | RENDER_SCALE=0.6666667 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | village-camera | 2 | 10.59 | 12.87 | 17.38 | 19.45 | 0 | 7872 | 67 | 1132 | 38 | 1 | -15 | 29.0 | 0 | 57.3 | AC power |

| config | differs from base | SSIM vs g0_ref_native_16x | detail vs g0_ref_native_16x |
|---|---|---|---|
| g0_ref_native_16x | RENDER_SCALE=1.0 NVN_ANISO=16 GUEST_FILE=1 | - | - |
| g1_gf_potato | RENDER_SCALE=0.6666667 GUEST_FILE=1 | 0.744 | 0.674 |
| g2_gf_potato_tms | RENDER_SCALE=0.6666667 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.739 | 0.668 |
| g3_gf_720_tms | NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.736 | 0.790 |
| g4_gf_720_16x_tms | NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.731 | 0.910 |
| g5_gf_720_16x_mfx_tms | PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.682 | 1.578 |
| g6_gf_native_16x_mfx_tms | RENDER_SCALE=1.0 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.672 | 1.827 |
| g2a_gf_potato_16x_tms | RENDER_SCALE=0.6666667 NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.752 | 0.739 |
| g2b_gf_potato_16x_mfx_tms | RENDER_SCALE=0.6666667 PRESENT_UPSCALE=metalfx NVN_ANISO=16 NVN_TEX_MIP_SKIP=512 GUEST_FILE=1 | 0.689 | 1.373 |
