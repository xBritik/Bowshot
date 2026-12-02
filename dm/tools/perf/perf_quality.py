#!/usr/bin/env python3
"""Compares the pictures two performance-test reports took at the same frames (report folder/<route>/shot_<frame>.png): how close each picture is to a reference one.

Usage: perf_quality.py REFERENCE_REPORT_FOLDER REPORT_FOLDER [REPORT_FOLDER ...]
The replay is deterministic (DM_DETCLOCK), so frame N shows nearly the same scene in every report of one route: a difference between two pictures of one frame is mostly the
settings' (render scale, upscaler, texture filtering, HDR). The measure is the structural similarity (SSIM, 1.0 = identical) of the luminance, in 7x7 windows over the
whole picture, the PSNR in dB of the three channels, and the picture's fine detail (the mean step between neighbouring pixels) as a fraction of the reference's; averaged over the
pictures the reports share. The scene is not byte-identical from one run to the next (the time of day drifts a little: two runs of the same settings score an SSIM of about 0.85), so
that run-to-run floor is what a difference must clear; the detail fraction is less sensitive to it. A frame whose picture is a different size is skipped.
It judges how far a picture is from the reference, not how good it is: a sharper or brighter picture than the reference scores lower; pick a reference that is the best picture
the settings can make. HDR changes the picture's brightness on purpose and does not compare."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def luma(a):
    return 0.299 * a[..., 0] + 0.587 * a[..., 1] + 0.114 * a[..., 2]


def box(a, k):
    """mean over k x k windows (valid positions), by cumulative sums"""
    c = np.cumsum(np.cumsum(np.pad(a, ((1, 0), (1, 0))), axis=0), axis=1)
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)


def ssim(x, y, k=7):
    c1, c2 = (0.01 * 255) ** 2, (0.03 * 255) ** 2
    mx, my = box(x, k), box(y, k)
    sxx, syy, sxy = box(x * x, k) - mx * mx, box(y * y, k) - my * my, box(x * y, k) - mx * my
    s = ((2 * mx * my + c1) * (2 * sxy + c2)) / ((mx * mx + my * my + c1) * (sxx + syy + c2))
    return float(s.mean())


def detail(y):
    """the picture's fine detail: the mean size of the step from one pixel to the next, across and down"""
    return float(np.abs(np.diff(y, axis=1)).mean() + np.abs(np.diff(y, axis=0)).mean())


def psnr(a, b):
    mse = float(((a - b) ** 2).mean())
    return 99.0 if mse == 0 else 10 * np.log10(255.0 ** 2 / mse)


def load(p):
    return np.asarray(Image.open(p).convert('RGB'), dtype=np.float64)


def shots(folder):
    out = {}
    for route in sorted(p for p in Path(folder).iterdir() if p.is_dir()):
        for f in route.glob('shot_*.png'): out[(route.name, f.stem)] = f
    return out


def compare(ref_folder, folder):
    ref, mine = shots(ref_folder), shots(folder)
    s, p, d, n = [], [], [], 0
    for k, f in sorted(mine.items()):
        if k not in ref: continue
        a, b = load(ref[k]), load(f)
        if a.shape != b.shape: continue
        s.append(ssim(luma(a), luma(b))); p.append(psnr(a, b)); d.append(detail(luma(b)) / detail(luma(a))); n += 1
    return (float(np.mean(s)), float(np.mean(p)), float(np.mean(d)), n) if n else None


def main(argv=None):
    a = sys.argv[1:] if argv is None else argv
    if len(a) < 2: sys.exit(__doc__)
    for f in a[1:]:
        r = compare(a[0], f)
        print(f'{f}: ' + (f'SSIM {r[0]:.4f}, PSNR {r[1]:.2f} dB, detail {r[2]:.3f} of the reference, over {r[3]} pictures' if r else 'no picture in common'))


if __name__ == '__main__':
    main()
