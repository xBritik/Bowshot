#!/usr/bin/env python3
"""Compares the reports of the Mac app's performance test (report.json, written by dm/mac/PerfTest.swift): several builds of a game, or several settings, side by side.

Usage: perf_compare.py [--out report.md] LABEL=PATH[,PATH...] [LABEL=PATH...]
  PATH is a report.json or the report folder holding it (perf/reports/<date> in the app's support folder). Each LABEL is one build or one set of settings and may name several
  reports: its numbers are the median of its runs, with the lowest and highest in brackets. A segment is compared only across the reports whose route ran to its end (status ok).
  The first label is the reference of the table's order; nothing is judged here: a column says what was measured.
Prints the table as Markdown (to --out too). A setting that is not the same in every label is listed, because the numbers are comparable only up to that difference."""
import argparse
import json
import statistics
import sys
from pathlib import Path

METRICS = (('gpuP50', 'GPU p50 (ms)'), ('gpuP95', 'GPU p95 (ms)'), ('frameP50', 'Frame p50 (ms)'), ('frameP99', 'Frame p99 (ms)'), ('memPeakMiB', 'Memory peak (MiB)'))


def load(path):
    p = Path(path)
    if p.is_dir(): p = p / 'report.json'
    return json.loads(p.read_text())


def spread(values):
    values = [float(v) for v in values if v is not None]
    return (round(statistics.median(values), 2), round(min(values), 2), round(max(values), 2)) if values else None


def collect(reports):
    """{(route, segment): {metric key: [values over the runs]}} from the reports whose route ended well"""
    out, order = {}, []
    for rep in reports:
        for route in rep['routes']:
            if route['status'] != 'ok': continue
            for seg in route['segments']:
                k = (route['name'], seg['name'])
                if k not in out: out[k] = {key: [] for key, _ in METRICS}; order.append(k)
                for key, _ in METRICS: out[k][key].append(seg.get(key))
    return out, order


def settings_of(reports):
    return {s['label']: s['value'] for s in reports[0]['settings']} if reports else {}


def compare(groups):
    """groups: [(label, [report, ...])] -> the Markdown report"""
    data = {label: collect(reps)[0] for label, reps in groups}
    order = []
    for label, reps in groups:
        for k in collect(reps)[1]:
            if k not in order: order.append(k)
    lines = ['| Build | Runs | Mac | Bowshot in the report |', '|---|---|---|---|']
    for label, reps in groups:
        m = reps[0]['machine']
        lines.append(f"| {label} | {len(reps)} | {m.get('cpu', '?')}, {m.get('memoryGB', '?')} GB, {m.get('macOS', '?')}, {m.get('power', '?')} | {reps[0].get('bowshot') or 'n/a'} |")
    sets = {label: settings_of(reps) for label, reps in groups}
    names = sorted({k for s in sets.values() for k in s})
    differ = [k for k in names if len({s.get(k, '-') for s in sets.values()}) > 1]
    lines += ['', 'Settings that differ between the builds (every other setting is the same):' if differ else 'Every setting the builds list is the same.', '']
    lines += [f"- {k}: " + ', '.join(f"{label} = {sets[label].get(k, 'not offered')}" for label, _ in groups) for k in differ]
    cur = None
    for route, seg in order:
        if route != cur:
            lines += ['', f'## {route}', '', '| Segment | Measure | ' + ' | '.join(l for l, _ in groups) + ' |', '|---|---|' + '---|' * len(groups)]
            cur = route
        for key, label in METRICS:
            cells = []
            for g, _ in groups:
                s = spread(data[g].get((route, seg), {}).get(key, []))
                cells.append(f'{s[0]} ({s[1]} to {s[2]})' if s else 'n/a')
            lines.append(f'| {seg} | {label} | ' + ' | '.join(cells) + ' |')
    return '\n'.join(lines) + '\n'


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--out', help='also write the Markdown to this file')
    ap.add_argument('groups', nargs='+', help='LABEL=PATH[,PATH...]')
    a = ap.parse_args(argv)
    groups = []
    for g in a.groups:
        label, eq, paths = g.partition('=')
        if not eq or not paths: sys.exit(f'perf_compare: {g!r} is not LABEL=PATH[,PATH...]')
        try: groups.append((label, [load(p) for p in paths.split(',')]))
        except (OSError, ValueError, KeyError) as e: sys.exit(f'perf_compare: cannot read {paths}: {e}')
    text = compare(groups)
    if a.out: Path(a.out).write_text(text)
    sys.stdout.write(text)


if __name__ == '__main__':
    main()
