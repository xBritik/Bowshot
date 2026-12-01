import os, plistlib, shutil, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/bowshot_install.sh'


def make_app(path, title='0400486024DEC000', binary=b'game'):
    (path / 'Contents/MacOS').mkdir(parents=True)
    (path / 'Contents/Info.plist').write_bytes(plistlib.dumps({'DMTitleID': title, 'CFBundleExecutable': 'game'}))
    (path / 'Contents/MacOS/game').write_bytes(binary)
    return path


@unittest.skipUnless(sys.platform == 'darwin', 'the installer and its refusals (chflags, App Management) are macOS only')
class Install(unittest.TestCase):
    def setUp(self):
        self.d = Path(tempfile.mkdtemp()); self.addCleanup(self.clean)
        self.built = make_app(self.d / 'build/Ocarina of Time.app', binary=b'new')
        self.dir = self.d / 'Applications'; self.dir.mkdir()

    def clean(self):
        subprocess.run(['chflags', '-R', 'nouchg', str(self.d)], check=False)
        shutil.rmtree(self.d, ignore_errors=True)

    def run_script(self):
        out = subprocess.run(['bash', str(SCRIPT), str(self.built), str(self.dir)], capture_output=True, text=True).stdout
        lines = out.strip().splitlines()
        return lines[-1] if lines else ''

    def installed(self, line):   # what the builder's label relies on: INSTALLED only for an app that is there and is this build's
        dest = self.dir / 'Ocarina of Time.app'
        return line == f'INSTALLED: {dest}' and (dest / 'Contents/MacOS/game').read_bytes() == b'new'

    def test_fresh_install(self):
        self.assertTrue(self.installed(self.run_script()))

    def test_replaces_an_older_build_of_the_same_title(self):
        make_app(self.dir / 'Ocarina of Time.app', binary=b'old')
        self.assertTrue(self.installed(self.run_script()))

    def test_leaves_another_app_alone(self):
        make_app(self.dir / 'Ocarina of Time.app', title='OTHER', binary=b'other')
        line = self.run_script()
        self.assertTrue(line.startswith('NOTE:'), line)
        self.assertEqual((self.dir / 'Ocarina of Time.app/Contents/MacOS/game').read_bytes(), b'other')

    def test_a_bundle_that_cannot_be_replaced_is_not_reported_as_installed_and_stays_whole(self):   # what a macOS refusal looks like: "Operation not permitted", nothing changed
        old = make_app(self.dir / 'Ocarina of Time.app', binary=b'old')
        subprocess.run(['chflags', 'uchg', str(old)], check=True)
        line = self.run_script()
        self.assertTrue(line.startswith('NOTE:') and 'App Management' in line, line)
        self.assertEqual((old / 'Contents/MacOS/game').read_bytes(), b'old')   # still a whole app of its title, so a later install can replace it
        self.assertTrue((old / 'Contents/Info.plist').is_file())

    def test_a_locked_file_inside_the_old_app_never_leaves_a_broken_app_in_applications(self):
        old = make_app(self.dir / 'Ocarina of Time.app', binary=b'old')
        subprocess.run(['chflags', 'uchg', str(old / 'Contents/MacOS/game')], check=True)
        line = self.run_script()
        dest = self.dir / 'Ocarina of Time.app'
        self.assertTrue(self.installed(line) or (dest / 'Contents/Info.plist').is_file(), line)

    def test_a_folder_that_cannot_be_written_is_not_reported_as_installed(self):
        os.chmod(self.dir, 0o555); self.addCleanup(lambda: os.chmod(self.dir, 0o755))
        self.assertTrue(self.run_script().startswith('NOTE:'))


if __name__ == '__main__':
    unittest.main()
