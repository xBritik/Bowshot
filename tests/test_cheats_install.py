# SPDX-License-Identifier: MIT
"""The cheats that ship with the profile reach the player's folder, and never replace a file of the player's."""
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TITLE, NAME = '0400486024DEC000', 'E0F3CCFAF50065AE.txt'


class CheatsInstall(unittest.TestCase):
    def install(self, folder):
        subprocess.run(['/bin/bash', str(ROOT / 'scripts/bowshot_cheats.sh'), TITLE, str(folder)], check=True, capture_output=True)

    def test_list_is_added_and_nothing_is_switched_on(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp, 'a folder', 'cheats')
            self.install(folder)
            self.assertEqual([p.name for p in folder.iterdir()], [NAME])
            self.assertIn('[Infinite Rupees]', (folder / NAME).read_text())

    def test_a_players_file_is_kept(self):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, NAME).write_text('mine\n')
            self.install(tmp)
            self.assertEqual(Path(tmp, NAME).read_text(), 'mine\n')


if __name__ == '__main__':
    unittest.main()
