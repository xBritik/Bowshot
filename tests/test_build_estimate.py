import contextlib, io, shutil, subprocess, sys, tempfile, unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import bowshot_forecast as forecast
import bowshot_report as report

CHIP = 'Test chip'


def temp(case):
    d = Path(tempfile.mkdtemp()); case.addCleanup(shutil.rmtree, d, True); return d


def build(private, name, shaders, wall, note='', chip=CHIP):
    folder = private / 'history'
    report.append_tsv(folder / 'builds.tsv', report.BUILDS, [{'id': name, 'chip': chip, 'wall_s': wall, 'failed': 0, 'note': note}])
    state, summary = shaders
    report.append_tsv(folder / 'steps.tsv', report.STEPS, [{'id': name, 'part': 1, 'step': 'Mac shaders', 'state': state, 'seconds': 100, 'summary': summary},
                                                            {'id': name, 'part': 2, 'step': 'Mac app', 'state': 'made', 'seconds': 50, 'summary': ''}])


COLD = ('made', '42,847 of 42,847 shaders ready (0 from the cache)')
RESTORED = ('made', '42,847 of 42,847 shaders ready (42,847 from the cache)')
KEPT = ('reused', '42,847 of 42,847 shaders ready, reused (inputs unchanged)')
TYPICAL_COLD = sum(s for _, _, s in forecast.TYPICAL['cold'])


class Forecast(unittest.TestCase):
    def test_typical_totals_are_what_the_readme_says(self):
        self.assertEqual(forecast.about(forecast.estimate('cold', [])[0]), 'about 90 minutes')
        self.assertEqual(forecast.about(forecast.estimate('warm', [])[0]), 'about 20 minutes')

    def test_the_last_build_of_the_same_kind_on_this_mac(self):
        private = temp(self)
        build(private, 'a', COLD, 7000); build(private, 'b', KEPT, 600); build(private, 'c', RESTORED, 900)
        build(private, 'stopped', COLD, 10, note='stopped (exit 1)'); build(private, 'elsewhere', COLD, 99, chip='Other')
        past = forecast.history(private, CHIP)
        self.assertEqual([h[0] for h in past], ['cold', 'warm', 'warm'])
        self.assertEqual(forecast.estimate('cold', past)[0::2], (7000, 'same'))
        self.assertEqual(forecast.estimate('warm', past)[0::2], (900, 'same'))

    def test_a_first_warm_build_is_scaled_by_this_macs_cold_one(self):
        total, plan, source = forecast.estimate('warm', [('cold', 2 * TYPICAL_COLD, [])])
        self.assertEqual(source, 'scaled')
        self.assertAlmostEqual(total, 2 * sum(s for _, _, s in forecast.TYPICAL['warm']))

    def test_the_game_screen_gets_a_total_and_a_plan(self):
        game = temp(self); out = io.StringIO()
        with contextlib.redirect_stdout(out): self.assertEqual(forecast.main(['x', str(game)]), 0)
        rows = [l.split('|') for l in out.getvalue().splitlines()]
        self.assertTrue(all(len(r) == 4 for r in rows))
        self.assertEqual([r[0] for r in rows[:2]], ['first', 'total'])
        self.assertEqual(sum(r[0] == 'plan' for r in rows), len(forecast.TYPICAL['cold']))

    def test_the_two_parts_of_a_build_window_log(self):   # its bowshot_part line is not in build.log
        log = temp(self) / 'build.log'
        log.write_text(''.join(f'{{"ev":"stage_end","k":{k},"name":"{n}","ok":true,"summary":"","elapsed":1,"t":{k}}}\n' for k, n in ((1, 'a'), (2, 'b'), (1, 'a'))), encoding='utf-8')
        self.assertEqual([s['part'] for s in report.parse(log)['steps']], [1, 1, 2])


SWIFT = """
var e = BuildEstimate(forecast: "total|time|Time|x\\nplan|1|shaders|1000\\nplan|1|host|20\\nplan|2|archive|600\\n")
func p(_ v: Double?) { print(v.map { String(Int($0.rounded())) } ?? "nil") }
p(BuildEstimate().remaining(stepElapsed: 0, eta: nil))
p(e.remaining(stepElapsed: 0, eta: nil))
e.start(part: 1, name: "shaders")
p(e.remaining(stepElapsed: 100, eta: nil))
p(e.remaining(stepElapsed: 500, eta: 1500))
e.finish(seconds: 2000)
p(e.remaining(stepElapsed: 0, eta: nil))
e.start(part: 1, name: "a step the plan does not have")
p(e.remaining(stepElapsed: 5, eta: nil))
e.finish(seconds: 5)
e.start(part: 2, name: "archive")
p(e.remaining(stepElapsed: 1500, eta: nil))
"""


@unittest.skipUnless(shutil.which('xcrun'), 'no Swift compiler')
class TimeLeft(unittest.TestCase):
    def test_remaining(self):
        d = temp(self); (d / 'main.swift').write_text(SWIFT)
        subprocess.run(['xcrun', 'swiftc', '-swift-version', '5', str(ROOT / 'launcher/mac/BuildEstimate.swift'), str(d / 'main.swift'), '-o', str(d / 't')], check=True)
        out = subprocess.run([str(d / 't')], capture_output=True, text=True, check=True).stdout.split()
        # no plan; the whole plan; 900 left of the step and 620 after; twice as slow: 1500 + 2 x 620; the same after it ended; an unplanned step adds nothing; over time: only 0 left
        self.assertEqual(out, ['nil', '1620', '1520', '2740', '1240', '1240', '0'])


if __name__ == '__main__':
    unittest.main()
