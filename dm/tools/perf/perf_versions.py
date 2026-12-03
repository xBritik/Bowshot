#!/usr/bin/env python3
"""Runs the Mac app's performance test (dm/mac/PerfTest.swift) on other builds of a game, with the same settings, to compare Bowshot versions or settings with dm/tools/perf/perf_compare.py.

An older build has no performance test of its own. `hybrid` puts this checkout's launcher (the one with the test) around that build's host and resources, so the route, the reference
saves, the report and the settings are the same for every build; the host, the shader libraries and the game files are the build's own.

  perf_versions.py launcher OUT --host DMHOST        build this checkout's launcher (for the same minimum macOS as DMHOST) into OUT
  perf_versions.py hybrid LAUNCHER APP OUT_DIR       OUT_DIR/Perf.app: LAUNCHER around the host, resources and Info.plist of APP (an app of any build; APP is not changed)
  perf_versions.py run PERF_APP OUT_DIR [--runs N]   N tests (every route, or --route NAME) with the settings of --env (default dm/tools/perf/perf_common.env); OUT_DIR gets each run's
                                                     output and host log, and reports.txt, the report folders the runs made (they stay in the app's support folder)
  perf_versions.py paths OUT_DIR                     those folders on one line, for `perf_compare.py "<label>=$(perf_versions.py paths OUT_DIR)"`

The settings are put in the launch environment, which wins over a build's own defaults and saved choices (DM_SAVED_CHOICES=0 as well), so each run says in the host log which values it kept
(`launcher: DM_RENDER_SCALE kept at ... (launch environment)`). A setting a build does not offer is still set, and the build's host reads it if it knows it. Look at the settings table
that perf_compare.py prints: it lists every setting the builds do not share. The reference saves are the player's own: `perf/saves/<name>` in the app's support folder."""
import argparse
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
DEFAULT_ENV = HERE / 'perf_common.env'


def read_env(path):
    """KEY=VALUE lines of an environment file, in order; comments and blank lines are skipped, anything else is an error"""
    out = {}
    for n, line in enumerate(Path(path).read_text().splitlines(), 1):
        line = line.strip()
        if not line or line.startswith('#'): continue
        k, eq, v = line.partition('=')
        if not eq or not k.isidentifier(): sys.exit(f'perf_versions: {path} line {n}: {line!r} is not KEY=VALUE')
        out[k] = v
    return out


def app_title_id(app):
    with open(Path(app) / 'Contents/Info.plist', 'rb') as f:
        tid = plistlib.load(f).get('DMTitleID')
    if not tid: sys.exit(f'perf_versions: {app} has no DMTitleID in its Info.plist (it is not a game app)')
    return tid


def build_launcher(out, host):
    sys.path.insert(0, str(ROOT / 'dm/mac')); sys.path.insert(0, str(ROOT / 'dm/tools'))
    import pack_app
    def tool(*cmd): return subprocess.check_output(['xcrun', *cmd], text=True).strip()
    with tempfile.TemporaryDirectory() as t:
        deep = Path(t) / 'a/b/c/nxnative'; deep.parent.mkdir(parents=True)   # build_launcher works in a folder three levels above its output
        pack_app.build_launcher(deep, pack_app.min_os(str(host)), tool('--find', 'clang'), tool('--find', 'swiftc'), tool('--show-sdk-path'))
        Path(out).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(deep, out); os.chmod(out, 0o755)


def make_hybrid(launcher, app, out_dir):
    app, out_dir = Path(app).resolve(), Path(out_dir)
    contents = out_dir / 'Perf.app/Contents'
    shutil.rmtree(out_dir / 'Perf.app', ignore_errors=True)
    (contents / 'MacOS').mkdir(parents=True)
    shutil.copyfile(launcher, contents / 'MacOS/nxnative'); os.chmod(contents / 'MacOS/nxnative', 0o755)
    os.symlink(app / 'Contents/MacOS/dmhost', contents / 'MacOS/dmhost')
    for name in ('Resources', 'Info.plist', 'PlugIns'):   # PlugIns holds the data bundles that Resources' links point into
        if (app / 'Contents' / name).exists(): os.symlink(app / 'Contents' / name, contents / name)
    return out_dir / 'Perf.app'


def run_tests(perf_app, out_dir, runs, route, env_file):
    if subprocess.run(['pgrep', '-x', 'dmhost'], capture_output=True).returncode == 0:
        sys.exit('perf_versions: a game is running; it would change the numbers. Quit it first.')
    tid = app_title_id(perf_app)
    reports = Path.home() / 'Library/Application Support/nxnative' / tid / 'perf/reports'
    log = Path.home() / 'Library/Logs/nxnative' / f'{tid}.log'
    out_dir = Path(out_dir); out_dir.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, **read_env(env_file), DM_SAVED_CHOICES='0', DM_PERF_OPEN='0')
    cmd = [str(Path(perf_app) / 'Contents/MacOS/nxnative'), '--perf-test'] + (['--perf-route', route] if route else [])
    for i in range(1, runs + 1):
        before = set(os.listdir(reports)) if reports.is_dir() else set()
        with open(out_dir / f'run{i}.out', 'w') as f: status = subprocess.run(cmd, env=env, stdout=f, stderr=subprocess.STDOUT).returncode
        if log.is_file(): shutil.copyfile(log, out_dir / f'run{i}.log')
        new = sorted(set(os.listdir(reports)) - before) if reports.is_dir() else []
        with open(out_dir / 'reports.txt', 'a') as f: f.writelines(f'{reports / d}\n' for d in new)
        print(f'run {i}: exit {status}, reports: {" ".join(new) or "none"}', flush=True)
        if not new: sys.exit(f'perf_versions: run {i} made no report; see {out_dir}/run{i}.out')


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0]); sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('launcher'); p.add_argument('out'); p.add_argument('--host', required=True)
    p = sub.add_parser('hybrid'); p.add_argument('launcher'); p.add_argument('app'); p.add_argument('out_dir')
    p = sub.add_parser('run'); p.add_argument('perf_app'); p.add_argument('out_dir'); p.add_argument('--runs', type=int, default=3)
    p.add_argument('--route'); p.add_argument('--env', default=str(DEFAULT_ENV))
    p = sub.add_parser('paths'); p.add_argument('out_dir')
    a = ap.parse_args(argv)
    if a.cmd == 'launcher': build_launcher(a.out, a.host); print(a.out)
    elif a.cmd == 'hybrid': print(make_hybrid(a.launcher, a.app, a.out_dir))
    elif a.cmd == 'run': run_tests(a.perf_app, a.out_dir, a.runs, a.route, a.env)
    elif a.cmd == 'paths':
        f = Path(a.out_dir) / 'reports.txt'
        if not f.is_file(): sys.exit(f'perf_versions: {f} does not exist: no run was made here')
        print(','.join(f.read_text().splitlines()))   # one path a line: the support folder's name has a space


if __name__ == '__main__':
    main()
