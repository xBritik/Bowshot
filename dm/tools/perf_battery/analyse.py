#!/usr/bin/env python3
"""analyse.py OUT [REF_NAME]: a table from OUT/index.tsv, one row per configuration and route: the median over its runs of GPU p50/p95, frame p50/p99, memory peak, over-budget frames,
the GPU's Device Utilization % during the measured segments (util.tsv, sampled once a second, mapped to the run's @t_s), and the picture's quality against the reference configuration
REF_NAME (perf_quality.py: SSIM, fine detail). GPU p50/p95 are the host's per-frame GPU span: at 30 fps it includes the time command buffers wait, so compare 30 and 60 fps by utilization."""
import csv
import json
import statistics as st
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, '/Users/leo/Desktop/dev/Bowshot/dm/tools')
import perf_quality as q

out = Path(sys.argv[1]); ref = sys.argv[2] if len(sys.argv) > 2 else None
base = dict(l.split('=', 1) for l in (Path(__file__).parent / 'base.env').read_text().splitlines() if l.strip() and not l.startswith('#'))
rows = defaultdict(lambda: defaultdict(list))   # name -> route -> [report folders in run order]
order = []
for l in (out / 'index.tsv').read_text().splitlines():
    n, r, p = l.split('\t'); rows[n][r].append(p)
    if n not in order: order.append(n)


def windows(folder, route, d):
    """[(t0, t1)] seconds of the measured (not warm-up) segments, from the frames' @t_s"""
    shots = sorted(int(f.stem.split('_')[1]) for f in (Path(folder) / route).glob('shot_*.png'))
    t = {}
    for l in open(Path(folder) / route / 'frames.tsv'):
        c = l.rstrip('\n').split('\t')
        if len(c) == 3 and c[1] == '@t_s': t[int(c[0])] = float(c[2])
    if not shots or not t: return []
    f = shots[0] + 5; w = []
    for s in next(x for x in d['routes'] if x['name'] == route)['segments']:
        if not s['warmup']: w.append((t.get(f), t.get(min(f + s['frames'], max(t)))))
        f += s['frames']
    return [x for x in w if x[0] and x[1]]


def util_of(run_dir, k, folder, route, d):
    """(mean Device Utilization % over the k-th host process's samples inside the measured windows, (lowest free-memory %, highest pressure level, swap growth in MB over its run))"""
    f = Path(run_dir) / 'util.tsv'
    if not f.exists(): return None, (None, None, None, None)
    by = defaultdict(list)
    for l in f.read_text().splitlines():
        c = l.split('\t')
        if len(c) >= 4 and c[1].isdigit() and c[2] and c[3].isdigit(): by[c[2]].append((float(c[0]), int(c[1]), int(c[3]), c[4:8] if len(c) >= 7 else []))
    pids = sorted(by, key=lambda p: by[p][0][0])
    if k >= len(pids): return None, (None, None, None, None)
    s = by[pids[k]]; start = st.median(e - a for e, _, a, _m in s)
    win = windows(folder, route, d)
    vals = [u for e, u, _, _m in s for t0, t1 in win if t0 <= e - start <= t1]
    mem = [m for _, _, _, m in s if len(m) >= 3 and all(x.replace('.', '').isdigit() for x in m[:3])]
    pw = [int(m[3]) / 1000 for e, _, _, m in s for t0, t1 in win if len(m) >= 4 and m[3].isdigit() and t0 <= e - start <= t1]
    sysmem = (min(int(m[0]) for m in mem), max(int(m[1]) for m in mem), float(mem[-1][2]) - float(mem[0][2]), st.mean(pw) if pw else None) if mem else (None, None, None, None)
    return (st.mean(vals) if vals else None), sysmem


def one(folder, route, run_dir, k):
    d = json.load(open(Path(folder) / 'report.json'))
    r = next(x for x in d['routes'] if x['name'] == route)
    segs = [s for s in r['segments'] if not s['warmup']]
    u, sm = util_of(run_dir, k, folder, route, d)
    return {'status': r['status'], 'red': r['redLines'], 'gpu50': st.mean(s['gpuP50'] for s in segs), 'gpu95': max(s['gpuP95'] for s in segs),
            'f50': st.mean(s['frameP50'] for s in segs), 'f99': max(s['frameP99'] for s in segs), 'mem': max(s['memPeakMiB'] for s in segs), 'over': sum(s['overBudget'] for s in segs),
            'fps': st.mean(s['fps'] for s in segs), 'util': u, 'free': sm[0], 'press': sm[1], 'swap': sm[2], 'watts': sm[3], 'grow': max(s['memPeakMiB'] - s['memStartMiB'] for s in segs), 'power': d['machine'].get('power')}


def med(xs):
    xs = [x for x in xs if x is not None]
    return st.median(xs) if xs else None


def f(x, p=2):
    return '-' if x is None else f'{x:.{p}f}'


lines = ['| config | differs from base | route | runs | GPU p50 | GPU p95 | frame p50 | frame p99 | over | mem MiB | GPU util % | mem growth MiB | min free mem % | max pressure | swap +MB | Mac power W | red | fps | power |', '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|']
qual = []
for n in order:
    ov = {}
    envf = out / f'{n}.env'
    if envf.exists():
        kv = dict(l.split('=', 1) for l in envf.read_text().splitlines() if l.strip())
        ov = {k: v for k, v in kv.items() if base.get(k) != v}
    desc = ' '.join(f'{k[3:] if k.startswith("DM_") else k}={v}' for k, v in ov.items()) or 'base'
    ssims, dets = [], []
    for route, folders in rows[n].items():
        rs = [one(p, route, out / n / route, k) for k, p in enumerate(folders)]
        m = {key: med([x[key] for x in rs]) for key in ('gpu50', 'gpu95', 'f50', 'f99', 'mem', 'over', 'util', 'fps', 'free', 'press', 'swap', 'grow', 'watts')}
        bad = sum(x['status'] != 'ok' for x in rs)
        lines.append(f"| {n} | {desc} | {route} | {len(rs)}{'' if not bad else f' ({bad} not ok)'} | {f(m['gpu50'])} | {f(m['gpu95'])} | {f(m['f50'])} | {f(m['f99'])} | {f(m['over'], 0)} | {f(m['mem'], 0)} | "
                     f"{f(m['util'], 0)} | {f(m['grow'], 0)} | {f(m['free'], 0)} | {f(m['press'], 0)} | {f(m['swap'], 0)} | {f(m['watts'], 1)} | {sum(x['red'] for x in rs)} | {f(m['fps'], 1)} | {','.join(sorted({x['power'] for x in rs}))} |")
        if ref and ref in rows and n != ref and route in rows[ref]:
            c = q.compare(rows[ref][route][0], folders[0])
            if c: ssims.append(c[0]); dets.append(c[2])
    qual.append((n, desc, med(ssims), med(dets)))
print('\n'.join(lines))
if ref:
    print(f'\n| config | differs from base | SSIM vs {ref} | detail vs {ref} |\n|---|---|---|---|')
    for n, desc, s, d in qual: print(f'| {n} | {desc} | {f(s, 3)} | {f(d, 3)} |')
