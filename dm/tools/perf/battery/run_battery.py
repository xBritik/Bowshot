#!/usr/bin/env python3
"""Runs the performance test for each configuration of a table: configs.tsv lines `name<TAB>KEY=VAL KEY=VAL ...` (on top of base.env). One run of each route in ROUTES per configuration.
Writes OUT/<name>/<route>/ (perf_versions output) and OUT/index.tsv: name, route, report folder. A name already in index.tsv is skipped (a stopped battery resumes)."""
import os
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]   # the repository
APP = os.environ.get('BATTERY_APP', '/Applications/Ocarina of Time.app')   # the installed app under test
here = Path(__file__).resolve().parent


def etime_s(t):
    """ps's etime ([[dd-]hh:]mm:ss) in seconds"""
    try:
        d, _, r = t.rpartition('-'); parts = [int(x) for x in r.split(':')]
        s = 0
        for x in parts: s = s * 60 + x
        return str(s + (int(d) * 86400 if d else 0))
    except ValueError:
        return ''


def sampler(path, stop):
    """once a second: epoch, the GPU's Device Utilization %, dmhost's pid and age in seconds (the host's start, so a sample maps to the run's @t_s), then the system's free-memory %,
    memory-pressure level (1 normal, 2 warning, 4 critical), swap used in MB and the whole Mac's power draw in mW (AppleSmartBattery SystemLoad)"""
    with open(path, 'w') as f:
        while not stop.is_set():
            t = time.time()
            u = subprocess.run('ioreg -r -d 1 -c AGXAccelerator | grep -o "Device Utilization %\\"=[0-9]*" | grep -o "[0-9]*$"', shell=True, capture_output=True, text=True).stdout.strip()
            pid = subprocess.run(['pgrep', '-x', 'dmhost'], capture_output=True, text=True).stdout.split()
            et = etime_s(subprocess.run(['ps', '-o', 'etime=', '-p', pid[0]], capture_output=True, text=True).stdout.strip()) if pid else ''
            ms = subprocess.run('sysctl -n kern.memorystatus_level kern.memorystatus_vm_pressure_level vm.swapusage', shell=True, capture_output=True, text=True).stdout.split('\n')
            try: free, press, swap = ms[0].strip(), ms[1].strip(), ms[2].split('used =')[1].split('M')[0].strip()
            except (IndexError, ValueError): free = press = swap = ''
            pw = subprocess.run('ioreg -r -n AppleSmartBattery | grep -o "\\"SystemLoad\\"=[0-9]*" | head -1 | grep -o "[0-9]*$"', shell=True, capture_output=True, text=True).stdout.strip()
            f.write(f"{t:.1f}\t{u}\t{pid[0] if pid else ''}\t{et}\t{free}\t{press}\t{swap}\t{pw}\n"); f.flush()
            stop.wait(max(0.0, 1.0 - (time.time() - t)))

out = Path(sys.argv[1]); cfgs = Path(sys.argv[2]); routes = sys.argv[3].split(',')
runs = int(sys.argv[4]) if len(sys.argv) > 4 else 1
out.mkdir(parents=True, exist_ok=True)
index = out / 'index.tsv'
done = {l.split('\t')[0] for l in index.read_text().splitlines()} if index.exists() else set()
base = [l for l in (here / 'base.env').read_text().splitlines() if l.strip() and not l.startswith('#')]
for line in cfgs.read_text().splitlines():
    if not line.strip() or line.startswith('#'): continue
    name, _, over = line.partition('\t')
    if name in done: continue
    kv = dict(l.split('=', 1) for l in base); kv.update(dict(x.split('=', 1) for x in over.split()))
    env = out / f'{name}.env'; env.write_text(''.join(f'{k}={v}\n' for k, v in kv.items()))
    t0 = time.time(); got = []
    for r in routes:
        d = out / name / r; d.mkdir(parents=True, exist_ok=True)
        have = (d / 'reports.txt').read_text().splitlines() if (d / 'reports.txt').exists() else []
        if len(have) >= runs and all('"power" : "AC power"' in (Path(x) / 'report.json').read_text() for x in have):   # a stopped battery keeps the routes it finished on AC power
            got += [(r, x) for x in have]; print(f'{name} {r}: kept ({len(have)} runs on AC power)', flush=True); continue
        stop = threading.Event(); th = threading.Thread(target=sampler, args=(d / 'util.tsv', stop), daemon=True); th.start()
        p = subprocess.run([sys.executable, str(ROOT / 'dm/tools/perf/perf_versions.py'), 'run', APP, str(d), '--runs', str(runs), '--route', r, '--env', str(env)], capture_output=True, text=True)
        stop.set(); th.join()
        rep = (d / 'reports.txt').read_text().splitlines() if (d / 'reports.txt').exists() else []
        if p.returncode or not rep: print(f'{name} {r}: FAILED {p.stderr[-200:]} {p.stdout[-200:]}', flush=True); continue
        got += [(r, x) for x in rep]
    with open(index, 'a') as f:
        for r, x in got: f.write(f'{name}\t{r}\t{x}\n')
    print(f'{name}: {len(got)} reports in {time.time() - t0:.0f} s', flush=True)
