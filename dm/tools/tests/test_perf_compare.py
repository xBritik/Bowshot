"""dm/tools/perf/perf_compare.py: the reports of several builds side by side, with the median of each build's runs, the settings that differ, and a route that did not end well left out."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TOOL = ROOT / 'dm/tools/perf/perf_compare.py'


def report(gpu, mem, settings=None, status='ok', route='r'):
    seg = {'name': 's', 'warmup': False, 'frames': 100, 'gpuP50': gpu, 'gpuP95': gpu + 1, 'frameP50': 16.7, 'frameP99': 20.0, 'memPeakMiB': mem, 'overBudget': 0}
    return {'schema': 1, 'date': 'd', 'app': 'G', 'version': '1', 'bowshot': '0.1.4', 'machine': {'cpu': 'M3', 'memoryGB': '18', 'macOS': '26', 'power': 'AC power'},
            'settings': settings or [{'label': 'Frame rate', 'value': '60 fps', 'isDefault': True}], 'settingsFingerprint': 'x',
            'routes': [{'name': route, 'fingerprint': 'f', 'save': 's', 'about': '', 'status': status, 'notes': [], 'redLines': 0, 'segments': [seg]}]}


class PerfCompare(unittest.TestCase):
    def run_tool(self, *groups):
        with tempfile.TemporaryDirectory() as t:
            args = []
            for label, reports in groups:
                paths = []
                for i, r in enumerate(reports):
                    d = Path(t) / f'{label}{i}'; d.mkdir(); (d / 'report.json').write_text(json.dumps(r))
                    paths.append(str(d if i % 2 else d / 'report.json'))   # a folder or the file itself
                args.append(f"{label}={','.join(paths)}")
            r = subprocess.run([sys.executable, str(TOOL), *args], capture_output=True, text=True)
            return r

    def test_median_and_range_per_build(self):
        r = self.run_tool(('a', [report(12.0, 1000), report(12.4, 1100), report(12.2, 1050)]), ('b', [report(14.0, 900)]))
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn('| s | GPU p50 (ms) | 12.2 (12.0 to 12.4) | 14.0 (14.0 to 14.0) |', r.stdout)
        self.assertIn('| s | Memory peak (MiB) | 1050.0 (1000.0 to 1100.0) | 900.0 (900.0 to 900.0) |', r.stdout)
        self.assertIn('Every setting the builds list is the same.', r.stdout)

    def test_settings_that_differ_are_listed(self):
        other = [{'label': 'Frame rate', 'value': '60 fps', 'isDefault': True}, {'label': 'HDR', 'value': 'Off', 'isDefault': True}]
        r = self.run_tool(('a', [report(12.0, 1000)]), ('b', [report(12.0, 1000, settings=other)]))
        self.assertIn('- HDR: a = not offered, b = Off', r.stdout)
        self.assertNotIn('Frame rate: a', r.stdout)

    def test_a_route_that_did_not_end_is_left_out(self):
        r = self.run_tool(('a', [report(12.0, 1000), report(99.0, 1, status='incomplete')]))
        self.assertIn('12.0 (12.0 to 12.0)', r.stdout)
        self.assertNotIn('99.0', r.stdout)

    def test_a_route_one_build_lacks_reads_n_a(self):
        r = self.run_tool(('a', [report(12.0, 1000, route='x')]), ('b', [report(13.0, 1000, route='y')]))
        self.assertIn('| s | GPU p50 (ms) | 12.0 (12.0 to 12.0) | n/a |', r.stdout)
        self.assertIn('| s | GPU p50 (ms) | n/a | 13.0 (13.0 to 13.0) |', r.stdout)

    def test_bad_arguments_stop_with_a_message(self):
        r = subprocess.run([sys.executable, str(TOOL), 'nolabel'], capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0); self.assertIn('LABEL=PATH', r.stderr)
        r = subprocess.run([sys.executable, str(TOOL), 'a=/nonexistent/report.json'], capture_output=True, text=True)
        self.assertNotEqual(r.returncode, 0); self.assertIn('cannot read', r.stderr)


if __name__ == '__main__':
    unittest.main()
