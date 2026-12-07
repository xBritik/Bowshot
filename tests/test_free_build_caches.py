"""scripts/free_build_caches.py: the caches a finished build frees, on a fake build folder (no game data, nothing outside the temporary folder is touched)."""
import importlib.util
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/free_build_caches.py'
spec = importlib.util.spec_from_file_location('free_build_caches', SCRIPT)
fbc = importlib.util.module_from_spec(spec); spec.loader.exec_module(fbc)


class FreeBuildCaches(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.work = Path(self.tmp.name) / 'build'
        for rel in (*fbc.CACHES, 'extract/v1', 'shader/pkg', 'pso/mac', 'pso/mac-prewarm', 'logs'):
            (self.work / rel).mkdir(parents=True); (self.work / rel / 'f.bin').write_bytes(b'x' * 8192)

    def tearDown(self):
        self.tmp.cleanup()

    def test_only_the_caches_go(self):
        names, size = fbc.free(self.work)
        self.assertEqual(names, list(fbc.CACHES)); self.assertGreater(size, 0)
        for rel in fbc.CACHES: self.assertFalse((self.work / rel).exists(), rel)
        for rel in ('extract/v1', 'shader/pkg', 'pso/mac', 'pso/mac-prewarm', 'logs'): self.assertTrue((self.work / rel / 'f.bin').is_file(), rel)

    def test_a_dry_run_removes_nothing(self):
        names, size = fbc.free(self.work, dry_run=True)
        self.assertEqual(names, list(fbc.CACHES)); self.assertGreater(size, 0)
        for rel in fbc.CACHES: self.assertTrue((self.work / rel / 'f.bin').is_file(), rel)

    def test_a_link_is_not_followed(self):
        outside = Path(self.tmp.name) / 'outside'; outside.mkdir(); (outside / 'keep.bin').write_bytes(b'y')
        (self.work / 'run/pso_archive/f.bin').unlink(); (self.work / 'run/pso_archive').rmdir()
        (self.work / 'run/pso_archive').symlink_to(outside)
        names, _ = fbc.free(self.work)
        self.assertNotIn('run/pso_archive', names); self.assertTrue((outside / 'keep.bin').is_file())

    def test_a_missing_cache_is_fine_and_a_second_run_frees_nothing(self):
        fbc.free(self.work); self.assertEqual(fbc.free(self.work), ([], 0))

    def test_a_file_linked_from_outside_is_not_counted(self):
        before = fbc.disk_bytes(self.work / 'pso/mac-work')
        big = self.work / 'pso/mac/g.bin'; big.write_bytes(b'x' * 65536); os.link(big, self.work / 'pso/mac-work/g.bin')
        self.assertEqual(fbc.disk_bytes(self.work / 'pso/mac-work'), before)   # the link stays: removing the folder frees none of its blocks
        big.unlink(); self.assertGreater(fbc.disk_bytes(self.work / 'pso/mac-work'), before)   # the last link: its blocks are freed

    def test_command_line(self):
        r = subprocess.run([sys.executable, str(SCRIPT), str(self.work)], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr); self.assertRegex(r.stdout, r'^freed \d+ shader/cache,pso/mac-work,run/pso_archive\n$')

    def test_a_folder_that_is_not_a_build_folder_is_left_alone(self):
        other = Path(self.tmp.name) / 'other'; (other / 'shader/cache').mkdir(parents=True); (other / 'shader/cache/f').write_bytes(b'z')
        r = subprocess.run([sys.executable, str(SCRIPT), str(other)], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0); self.assertTrue((other / 'shader/cache/f').is_file()); self.assertTrue(r.stdout.startswith('freed 0'))


if __name__ == '__main__':
    unittest.main()
