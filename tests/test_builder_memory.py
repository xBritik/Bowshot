"""The memory the builder asks of a Mac: 8 GB to build the game, with fewer shader workers below 16 GB (scripts/bowshot_build.sh, scripts/bowshot_setup.sh). A fake sysctl in the
builder's own tools folder (the scripts put it first on PATH) stands for each Mac, so the tests need no particular machine."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD, SETUP = ROOT / 'scripts/bowshot_build.sh', ROOT / 'scripts/bowshot_setup.sh'


class BuilderMemory(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.support = Path(self.tmp.name)
        (self.support / 'tools/bin').mkdir(parents=True)

    def tearDown(self):
        self.tmp.cleanup()

    def mac(self, gb, cores=11):
        sysctl = self.support / 'tools/bin/sysctl'
        sysctl.write_text('#!/bin/bash\nif [ "$2" = hw.memsize ]; then echo $((%d * 1073741824)); elif [ "$2" = hw.ncpu ]; then echo %d; else exec "$(command -v -p sysctl)" "$@"; fi\n' % (gb, cores))
        sysctl.chmod(0o755)

    def run_script(self, script, *args):
        return subprocess.run(['bash', str(script), *args], capture_output=True, text=True, env=dict(os.environ, BOWSHOT_SUPPORT_DIR=str(self.support)))

    def test_a_mac_below_8_gb_is_refused(self):
        self.mac(4)
        r = self.run_script(BUILD, '--memory-check')
        self.assertEqual(r.returncode, 1); self.assertIn('at least 8 GB', r.stdout)
        state = self.run_script(SETUP, '--status').stdout.splitlines()[0]
        self.assertTrue(state.startswith('memory|low|') and 'at least 8 GB' in state, state)

    def test_8_gb_and_more_may_build(self):
        for gb in (8, 12, 16, 36):
            with self.subTest(gb=gb):
                self.mac(gb)
                self.assertEqual(self.run_script(BUILD, '--memory-check').returncode, 0)
                self.assertTrue(self.run_script(SETUP, '--status').stdout.splitlines()[0].startswith(f'memory|ok|{gb} GB of memory'))

    def test_the_status_line_warns_below_16_gb_only(self):
        self.mac(8)
        warn = self.run_script(SETUP, '--status').stdout.splitlines()[0]
        self.assertIn('13 to 16 GB', warn); self.assertIn('Ultra Potato', warn)   # it builds, but the game swaps: the row says so
        self.mac(16)
        self.assertEqual(self.run_script(SETUP, '--status').stdout.splitlines()[0], 'memory|ok|16 GB of memory')

    def test_fewer_shader_workers_below_16_gb(self):
        for gb, workers in ((8, '3'), (10, '4'), (12, '5'), (15, '6')):
            with self.subTest(gb=gb):
                self.mac(gb)
                self.assertEqual(self.run_script(BUILD, '--workers').stdout.strip(), workers)
        self.mac(8, cores=2)
        self.assertEqual(self.run_script(BUILD, '--workers').stdout.strip(), '2')   # never more than the cores
        for gb in (16, 18, 64):
            self.mac(gb)
            self.assertEqual(self.run_script(BUILD, '--workers').stdout.strip(), '')   # the engine's own defaults


if __name__ == '__main__':
    unittest.main()
