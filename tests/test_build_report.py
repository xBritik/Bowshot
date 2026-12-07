import hashlib, os, shutil, subprocess, sys, tempfile, time, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import bowshot_report as report

LINES = """Engine revision: bowshot-0.1.2-nxnative-0293739d
[18:30:50] [1/4] unpack v131072 ...
[18:31:04] ✓ [1/4] unpack v131072 (0:14): 24.4 GB, reused (image checked)
[18:32:18] ✓ [2/5] rewrite (0:55): main, subsdk0, sdk
[18:32:57] ✓ [3/5] shader split (1:39): 42,847 shaders
[20:10:00] ✓ [4/5] Mac shaders (1:17:03): 42,847 Mac libraries
[20:10:05] [1/3] Mac app ...
[20:12:05] ✗ [1/3] Mac app (2:00): boom
[20:12:06] [RED] something
"""


class Report(unittest.TestCase):
    def log(self, text):
        d = tempfile.mkdtemp(); self.addCleanup(lambda: __import__('shutil').rmtree(d, ignore_errors=True))
        p = Path(d) / 'build.log'; p.write_text(text, encoding='utf-8'); return p

    def test_steps_states_parts_and_times(self):
        r = report.parse(self.log(LINES))
        self.assertEqual([(s['part'], s['step'], s['state'], s['seconds']) for s in r['steps']],
                         [(1, 'unpack v131072', 'reused', 14), (1, 'rewrite', 'made', 55), (1, 'shader split', 'made', 99), (1, 'Mac shaders', 'made', 4623), (2, 'Mac app', 'failed', 120)])
        self.assertEqual(r['revision'], 'bowshot-0.1.2-nxnative-0293739d')
        self.assertEqual(r['warnings'], 1)
        self.assertEqual(r['wall_s'], 20 * 3600 + 12 * 60 + 6 - (18 * 3600 + 30 * 60 + 50))

    def test_past_midnight(self):
        r = report.parse(self.log('[23:59:00] ✓ [1/2] a (0:30)\n[00:01:00] ✓ [2/2] b (0:30)\n'))
        self.assertEqual(r['wall_s'], 120)

    def test_json_events_from_the_builder_window(self):
        r = report.parse(self.log('{"ev":"stage_end","name":"rewrite","ok":true,"summary":"kept","elapsed":12.4,"t":10}\n{"ev":"bowshot_part","name":"Game app"}\n'
                                  '{"ev":"stage_end","name":"Mac app","ok":true,"summary":"","elapsed":3,"t":40}\n'))
        self.assertEqual([(s['part'], s['state']) for s in r['steps']], [(1, 'reused'), (2, 'made')])
        self.assertEqual(r['wall_s'], 30)

    def test_record_and_compare(self):
        a, b = self.log(LINES.replace('(0:55)', '(0:55)')), self.log(LINES.replace('✓ [1/4] unpack v131072 (0:14): 24.4 GB, reused (image checked)', '✓ [1/4] unpack v131072 (9:14): 24.4 GB').replace('(1:39)', '(0:20)'))
        out = Path(tempfile.mkdtemp()); self.addCleanup(lambda: __import__('shutil').rmtree(out, ignore_errors=True))
        for name, p in (('A', a), ('B', b)):
            sys.argv = ['x', 'record', str(p), '--id', name, '--dir', str(out)]; self.assertEqual(report.main(), 0)
        sys.argv = ['x', 'record', str(a), '--id', 'A', '--dir', str(out)]
        with self.assertRaises(SystemExit): report.main()   # an id is used once
        text = report.compare('', '', out)
        self.assertIn('reused → made', text); self.assertIn('Reused before, made now: unpack v131072', text); self.assertIn('shader split', text)
        self.assertTrue((out / 'reports' / 'A.md').is_file())


    def test_the_versions_come_from_the_tree_the_build_was_made_from(self):
        d = Path(tempfile.mkdtemp()); self.addCleanup(lambda: __import__('shutil').rmtree(d, ignore_errors=True))
        (d / 'dm/gfx/nvn').mkdir(parents=True); (d / 'VERSION').write_text('0.1.1\n'); (d / 'UPSTREAM-REVISION').write_text('bowshot-0.1.0-nxnative-8c94bd1e\n')
        (d / 'dm/gfx/nvn/dmsh_chain.h').write_text('#define DMSH_CHAIN "e52917b72fcf"\n')
        self.assertEqual(report.versions(d), {'version': '0.1.1', 'revision': 'bowshot-0.1.0-nxnative-8c94bd1e', 'chain': 'e52917b72fcf'})
        self.assertNotEqual(report.versions(d), report.versions())

    def test_archive_keeps_every_build_and_compare_skips_the_stopped_ones(self):
        out = Path(tempfile.mkdtemp()); self.addCleanup(lambda: __import__('shutil').rmtree(out, ignore_errors=True))
        report.archive(self.log(LINES), out, 'A', 0, ROOT)
        report.archive(self.log('ERROR: no game files\n'), out, 'B', 2, ROOT)   # stopped before any step
        report.archive(self.log(LINES), out, 'C', 0, ROOT)
        for name in 'ABC':
            self.assertTrue((out / 'logs' / f'{name}.log').is_file()); self.assertTrue((out / 'reports' / f'{name}.md').is_file())
        rows = report.read_tsv(out / 'builds.tsv', report.BUILDS)
        self.assertEqual([r['id'] for r in rows], ['A', 'B', 'C'])
        self.assertEqual(rows[1]['note'], 'stopped (exit 2): ERROR: no game files')
        self.assertTrue(report.compare('', '', out).startswith('# A  →  C'))
        self.assertEqual(report.reason(self.log('[RED] early\n[10:00:00] [RED] no space\ndone\n')), '[RED] no space')
        self.assertEqual(report.reason(self.log('{"ev":"say","msg":"[RED] interrupted"}\n')), '[RED] interrupted')


@unittest.skipUnless(subprocess.run(['bash', str(ROOT / 'scripts/bowshot_build.sh'), '--doctor'], capture_output=True).returncode == 0, 'the build tools are not installed')
class BuildScriptArchives(unittest.TestCase):
    """bowshot_build.sh itself, on a stand-in engine and installer: no game, no real build, nothing outside a temporary folder."""

    def run_build(self, root, engine_exit):
        env = dict(os.environ, BOWSHOT_SUPPORT_DIR=str(root / 'support'), STUB_EXIT=str(engine_exit))
        env.pop('BOWSHOT_PROGRESS', None)
        return subprocess.run(['bash', str(root / 'src/scripts/bowshot_build.sh'), '--build', str(root / 'game')], env=env, capture_output=True, text=True)

    def test_a_finished_and_a_stopped_build_are_both_kept(self):
        root = Path(tempfile.mkdtemp()).resolve(); self.addCleanup(shutil.rmtree, root, True)
        src, support = root / 'src', root / 'support'
        for d in (src / 'scripts', src / 'tools', support / 'venv/bin', root / 'game'): d.mkdir(parents=True)
        for f in ('bowshot_build.sh', 'bowshot_report.py'): shutil.copy(ROOT / 'scripts' / f, src / 'scripts' / f)
        (src / 'scripts/build_ipa_from_nsp.py').write_text("import os, sys\nprint('[10:00:00] ✓ [1/1] step (0:01)')\nsys.exit(int(os.environ['STUB_EXIT']))\n", encoding='utf-8')
        (src / 'scripts/bowshot_install.sh').write_text('echo "NOTE: stand-in"\n')
        (src / 'tools/copy_engine.py').write_text('import shutil, sys\nshutil.copytree(sys.argv[1], sys.argv[2], dirs_exist_ok=True)\n')
        (src / 'requirements-builder.txt').write_text('')
        (src / 'VERSION').write_text('9.9.9\n'); (src / 'UPSTREAM-REVISION').write_text('test\n')
        (support / 'venv/bin/python3').symlink_to(sys.executable)
        (support / 'requirements.key').write_text(hashlib.sha256(b'').hexdigest() + '\n')
        history = root / 'game/Bowshot-build/history'
        ok = self.run_build(root, 0)
        self.assertEqual(ok.returncode, 0, ok.stdout + ok.stderr)
        time.sleep(1.1)   # the id is the time to the second
        bad = self.run_build(root, 3)
        self.assertEqual(bad.returncode, 3, bad.stdout + bad.stderr)
        rows = report.read_tsv(history / 'builds.tsv', report.BUILDS)
        self.assertEqual([r['note'] for r in rows], ['', 'stopped (exit 3)'], ok.stdout + bad.stdout)
        self.assertTrue(all(r['id'].startswith('9.9.9_') and r['version'] == '9.9.9' for r in rows))
        self.assertEqual(len(list((history / 'logs').iterdir())), 2)


if __name__ == '__main__':
    unittest.main()
