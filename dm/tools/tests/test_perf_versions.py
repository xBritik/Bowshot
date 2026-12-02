"""dm/tools/perf/perf_versions.py: another build's app put under this checkout's launcher, and the performance test run on it with the same settings. A fake launcher stands for the real one: it
makes a report folder where the real one does and writes the environment it was given to the host log, so no game is run."""
import os
import plistlib
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TOOL = ROOT / 'dm/tools/perf/perf_versions.py'
TID = '0400486024DEC000'
FAKE = """#!/bin/bash
# the performance test's launcher, reduced to what perf_versions.py can see: arguments, environment, and a report folder
H=$HOME; ID=%s
N=$(ls "$H/Library/Application Support/nxnative/$ID/perf/reports" 2>/dev/null | wc -l | tr -d ' ')
D="$H/Library/Application Support/nxnative/$ID/perf/reports/run-$((N + 1))"; mkdir -p "$D"; echo '{}' > "$D/report.json"
mkdir -p "$H/Library/Logs/nxnative"; echo "args=$* FPS=$DM_FPS_TARGET SAVED=$DM_SAVED_CHOICES OPEN=$DM_PERF_OPEN" > "$H/Library/Logs/nxnative/$ID.log"
""" % TID


def make_app(root, name='Game.app'):
    app = Path(root) / name
    (app / 'Contents/MacOS').mkdir(parents=True); (app / 'Contents/Resources/dm').mkdir(parents=True); (app / 'Contents/PlugIns').mkdir()
    (app / 'Contents/MacOS/dmhost').write_text('host'); (app / 'Contents/Resources/dm/launcher.json').write_text('{}')
    with open(app / 'Contents/Info.plist', 'wb') as f: plistlib.dump({'DMTitleID': TID}, f)
    return app


class PerfVersions(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.t = Path(self.tmp.name)
        self.home = self.t / 'home dir'; self.home.mkdir()   # a space in the path, as in the real support folder (Application Support)

    def tearDown(self):
        self.tmp.cleanup()

    def tool(self, *args):
        return subprocess.run([sys.executable, str(TOOL), *args], capture_output=True, text=True, env=dict(os.environ, HOME=str(self.home)))

    def test_hybrid_puts_the_launcher_around_another_build(self):
        app = make_app(self.t); launcher = self.t / 'nxnative'; launcher.write_text('#!/bin/sh\n'); launcher.chmod(0o644)
        r = self.tool('hybrid', str(launcher), str(app), str(self.t / 'out'))
        self.assertEqual(r.returncode, 0, r.stderr)
        perf = self.t / 'out/Perf.app/Contents'
        self.assertEqual(Path(r.stdout.strip()), self.t / 'out/Perf.app')
        self.assertTrue(os.access(perf / 'MacOS/nxnative', os.X_OK))   # the launcher is the one given, made executable
        for name in ('MacOS/dmhost', 'Resources', 'Info.plist', 'PlugIns'): self.assertTrue((perf / name).is_symlink(), name)   # the build's own host and resources, not copies
        self.assertEqual((perf / 'Resources/dm/launcher.json').read_text(), '{}')
        self.assertTrue((app / 'Contents/MacOS/dmhost').exists())   # the build itself is untouched
        self.assertEqual(self.tool('hybrid', str(launcher), str(app), str(self.t / 'out')).returncode, 0)   # again over the same folder

    def run_fake(self, *extra, env_text=None):
        app = make_app(self.t); launcher = self.t / 'nxnative'; launcher.write_text(FAKE); launcher.chmod(0o755)
        self.tool('hybrid', str(launcher), str(app), str(self.t / 'perf'))
        if env_text is not None: (self.t / 'my.env').write_text(env_text)
        args = ['run', str(self.t / 'perf/Perf.app'), str(self.t / 'runs'), *extra] + (['--env', str(self.t / 'my.env')] if env_text is not None else [])
        return self.tool(*args)

    def test_run_makes_the_runs_and_lists_their_reports(self):
        r = self.run_fake('--runs', '2')
        self.assertEqual(r.returncode, 0, r.stderr)
        listed = (self.t / 'runs/reports.txt').read_text().splitlines()
        self.assertEqual([Path(p).name for p in listed], ['run-1', 'run-2'])   # the folders the runs made, in order
        self.assertTrue(all((Path(p) / 'report.json').is_file() for p in listed))
        self.assertTrue((self.t / 'runs/run1.log').is_file() and (self.t / 'runs/run2.out').is_file())
        paths = self.tool('paths', str(self.t / 'runs'))
        self.assertEqual(paths.stdout.strip(), ','.join(listed))   # one line, for perf_compare.py

    def test_run_gives_the_launcher_the_common_settings_and_the_route(self):
        r = self.run_fake('--runs', '1', '--route', 'plain-run', env_text='# a comment\n\nDM_FPS_TARGET=30\n')
        self.assertEqual(r.returncode, 0, r.stderr)
        log = (self.t / 'runs/run1.log').read_text()
        self.assertIn('--perf-test --perf-route plain-run', log)
        self.assertIn('FPS=30', log)   # the env file's value
        self.assertIn('SAVED=0 OPEN=0', log)   # saved choices ignored, the report not opened

    def test_default_settings_file_is_valid(self):
        r = self.run_fake('--runs', '1')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('FPS=60', (self.t / 'runs/run1.log').read_text())   # dm/tools/perf/perf_common.env

    def test_a_bad_settings_line_stops_the_run(self):
        r = self.run_fake('--runs', '1', env_text='DM_FPS_TARGET 30\n')
        self.assertNotEqual(r.returncode, 0); self.assertIn('is not KEY=VALUE', r.stderr)

    def test_paths_without_a_run_says_so(self):
        r = self.tool('paths', str(self.t / 'nothing'))
        self.assertNotEqual(r.returncode, 0); self.assertIn('no run was made here', r.stderr)

    def test_a_run_that_makes_no_report_stops_with_its_output(self):
        app = make_app(self.t); launcher = self.t / 'nxnative'; launcher.write_text('#!/bin/sh\necho nothing\n'); launcher.chmod(0o755)
        self.tool('hybrid', str(launcher), str(app), str(self.t / 'perf'))
        r = self.tool('run', str(self.t / 'perf/Perf.app'), str(self.t / 'runs'), '--runs', '1')
        self.assertNotEqual(r.returncode, 0); self.assertIn('made no report', r.stderr)


if __name__ == '__main__':
    unittest.main()
