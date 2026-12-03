#!/usr/bin/env python3
"""Run the engine's tests (dm/tools/tests) with what Bowshot does not ship reported as skips.

The tests come from nxnative, which carries a profile for every game it runs and the iPhone's packer. Bowshot ships one game on macOS only, so a test that needs another game's profile
(dm/games/<id>), or dm/ios, or scripts/push_romfs.sh stops on that missing file. This runner turns exactly that failure into a skip with its reason, and leaves every other failure as it is,
so a green run means the tests of what Bowshot ships pass. It changes no test file: an engine update from nxnative brings the tests as they are, without a conflict.

Use the builder's Python, which has the modules the tests import (requirements-builder.txt):
  "$HOME/Library/Application Support/Bowshot/venv/bin/python3" tools/run_tests.py [unittest options] [test ids]
"""
import re
import sys
import traceback
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHIPPED = '0400486024DEC000'   # the one game's profile, the title ID of Ocarina of Time (dm/games)
OTHER_GAME = rf'dm/games/(?!{SHIPPED})[0-9A-Fa-f]{{16}}'
MISSING = (   # (what the error text says, the skip's reason): a file or profile Bowshot does not ship
    (re.compile(rf'no game profile \S*{OTHER_GAME}'), "another game's profile is not in this tree"),
    (re.compile(rf'No such file or directory[^\n]*{OTHER_GAME}'), "another game's profile is not in this tree"),
    (re.compile(r'No such file or directory[^\n]*dm/ios/'), 'the iPhone packer (dm/ios) is not in this tree'),
    (re.compile(r'(Command|bash:)[^\n]*dm/ios/'), 'the iPhone packer (dm/ios) is not in this tree'),
    (re.compile(r'bash: \S*scripts/push_romfs\.sh: No such file or directory'), 'the iPhone transfer script is not in this tree'),
    (re.compile(r'No such file or directory[^\n]*\.github/workflows/'), "the nxnative project's CI workflows are not in this tree"),
    (re.compile(r'No such file or directory[^\n]*scripts/regress\.py'), "the nxnative project's regression runner (scripts/regress.py) is not in this tree"),
)


def reason(err):
    """Why a failure is only a file Bowshot does not ship, or '' when it is a real failure"""
    text = ''.join(traceback.format_exception(*err)) if isinstance(err, tuple) else str(err)
    return next((why for pat, why in MISSING if pat.search(text)), '')


class Result(unittest.TextTestResult):
    skipped_subtests = {}   # test id -> reason, for a test whose subtest already stopped on a missing file: what the test body then raises (its variable was never set) is the same absence

    def addError(self, test, err):
        why = reason(err) or (self.skipped_subtests.get(test.id(), '') if err[0] is UnboundLocalError else '')
        self.addSkip(test, why) if why else super().addError(test, err)

    def addFailure(self, test, err):
        why = reason(err)
        self.addSkip(test, why) if why else super().addFailure(test, err)

    def addSubTest(self, test, subtest, err):
        why = reason(err) if err is not None else ''
        if why: self.skipped_subtests[test.id()] = why; self.addSkip(subtest, why)
        else: super().addSubTest(test, subtest, err)


def main(argv):
    args = [a for a in argv if a.startswith('-')]
    names = [a for a in argv if not a.startswith('-')]
    verbosity = 2 if '-v' in args else 1
    sys.path.insert(0, str(ROOT / 'dm/tools/tests'))
    loader = unittest.TestLoader()
    suite = loader.loadTestsFromNames(names) if names else loader.discover(str(ROOT / 'dm/tools/tests'), pattern='test_*.py')
    run = unittest.TextTestRunner(verbosity=verbosity, resultclass=Result).run(suite)
    return 0 if run.wasSuccessful() else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
