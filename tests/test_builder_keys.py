# SPDX-License-Identifier: MIT
"""bowshot_build.sh asks for prod.keys only for encrypted packages, and stops before the long work when there is none."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/bowshot_build.sh'


class BuilderKeys(unittest.TestCase):
    def block(self, files, keys_env=None, home_files=()):
        """Runs the script's keys block alone on a made-up game folder: (exit status, output)."""
        text = SCRIPT.read_text()
        body = text[text.index('KEY_ARGS=()'):text.index('\ndoctor\nWORKERS=')]
        with tempfile.TemporaryDirectory() as tmp:
            game, home = Path(tmp, 'game dir'), Path(tmp, 'home')
            for root, names in ((game, files), (home, home_files)):
                root.mkdir()
                for name in names:
                    (root / name).parent.mkdir(parents=True, exist_ok=True)
                    (root / name).write_text('')
            env = {'PATH': os.environ['PATH'], 'HOME': str(home), 'GAME_DIR': str(game)}
            if keys_env: env['BOWSHOT_KEYS'] = str(game / keys_env)
            code = f'set -euo pipefail\n{body}\nprintf "%s\\n" ${{KEY_ARGS[@]+"${{KEY_ARGS[@]}}"}}'
            run = subprocess.run(['/bin/bash', '-c', code], env=env, capture_output=True, text=True)
            return run.returncode, run.stdout.replace(tmp, '')

    def test_nup_needs_no_keys(self):
        self.assertEqual(self.block(['game.nup']), (0, '\n'))

    def test_package_without_keys_stops(self):
        for name in ('game.nsp', 'game.NSZ', 'game.xci', 'game.xcz'):
            code, out = self.block([name])
            self.assertEqual(code, 2, name)
            self.assertIn('prod.keys', out)

    def test_apple_double_file_is_not_a_package(self):
        self.assertEqual(self.block(['game.nup', '._game.nsp'])[0], 0)

    def test_keys_are_found(self):
        self.assertEqual(self.block(['game.nsp', 'prod.keys']), (0, '-k\n/game dir/prod.keys\n'))
        self.assertEqual(self.block(['game.nsp'], home_files=['.switch/prod.keys']), (0, '-k\n/home/.switch/prod.keys\n'))
        self.assertEqual(self.block(['game.nsp', 'prod.keys', 'mine.keys'], keys_env='mine.keys'), (0, '-k\n/game dir/mine.keys\n'))


if __name__ == '__main__':
    unittest.main()
