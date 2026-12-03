"""The Mac app's performance test (dm/mac/PerfTest.swift): a game's perf.tsv read into routes and segments, the plan of frames and inputs it gives the host, and the numbers it reads
from the host's tables. The Swift file is plain Foundation: this test compiles it with a small main and checks what it prints."""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / 'dm/mac/PerfTest.swift'

MAIN = r'''
import Foundation
func p(_ k: String, _ v: Any) { print("\(k)=\(v)") }

let text = try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
let parsed = PerfRoutes.parse(text)
p("error", parsed.error ?? "none")
p("routes", parsed.routes.map(\.name).joined(separator: ","))
let r = parsed.routes[0], plan = PerfRoutes.plan(r)
p("keys", plan.keys)
p("windows", plan.windows.map { "\($0.name):\($0.start)-\($0.end):\($0.warmup)" }.joined(separator: ","))
p("shots", plan.shots.map(String.init).joined(separator: ","))
p("end", plan.endFrame)
p("fingerprint_stable", PerfRoutes.fingerprint(r) == PerfRoutes.fingerprint(parsed.routes[0]))
p("fingerprint_differs", PerfRoutes.fingerprint(parsed.routes[0]) != PerfRoutes.fingerprint(parsed.routes[1]))

for bad in ["segment\ta\t10\t\tx", "route\tr\ts\t\nprelude\tA\t100", "route\tr\ts\t\nprelude\tf1:A\t100\nsegment\ta\t10\tf10:A\tx", "route\tr\ts\t\nprelude\tf1:A\t100\nbogus\t1", "route\tr\ts\t\nprelude\tf1:A\t100"] {
    p("bad", PerfRoutes.parse(bad).error ?? "accepted")
}

// frames: 100 frames of 16.7 ms with one slow frame and one never shown; gpu 8 ms
var tsv = "# header\nframe\tname\tvalue\n"
for f in 1000..<1100 {
    tsv += "\(f)\t@t_s\t\(Double(f - 1000) * 0.0167)\n\(f)\t@frame_ms\t\(f == 1050 ? 40.0 : 16.7)\n\(f)\t@gpu_ms\t8.0\n\(f)\t@presented_ms\t\(f == 1060 ? -1.0 : 16.7)\n"
}
let rows = PerfStats.parseFrames(tsv)
p("frames_parsed", rows.count)
let mem = PerfStats.parseMemory("# unit MiB\nseconds\tphys_footprint\tavailable\n0\t1000\t1\n1\t1200\t1\n2\t1100\t1\n")
let seg = PerfStats.segment(PerfRoutes.Window(name: "run", start: 1000, end: 1100, warmup: false), frames: rows, memory: mem)
p("seg_frames", seg.frames); p("seg_fps", seg.fps ?? -1); p("seg_frame_p50", seg.frameP50 ?? -1); p("seg_frame_max", seg.frameMax ?? -1)
p("seg_gpu_p50", seg.gpuP50 ?? -1); p("seg_over", seg.overBudget)
p("seg_mem", "\(seg.memStartMiB ?? -1)/\(seg.memMedianMiB ?? -1)/\(seg.memPeakMiB ?? -1)")
let none = PerfStats.segment(PerfRoutes.Window(name: "x", start: 5000, end: 5100, warmup: true), frames: rows, memory: mem)
p("empty_frames", none.frames); p("empty_fps", none.fps == nil)
p("pct", PerfStats.percentile([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 50) ?? -1)

let dir = URL(fileURLWithPath: CommandLine.arguments[2])
try! tsv.write(to: dir.appendingPathComponent("frames.tsv"), atomically: true, encoding: .utf8)
p("last_frame", PerfRun.lastFrame(dir.appendingPathComponent("frames.tsv")))

let a = PerfReport(date: "2026-01-01_000000", app: "G", version: "1", bowshot: "0.1.4", machine: ["power": "battery", "thermalState": "fair"],
                   settings: [PerfSettingRow(label: "Render scale", value: "94 %", isDefault: false)], settingsFingerprint: "abc",
                   routes: [PerfRouteReport(name: "plain-run", fingerprint: "ff", save: "s", about: "a<b", status: "incomplete", notes: ["ended early"], redLines: 2, segments: [seg])])
p("warnings", PerfReports.warnings(a).count)
let html = PerfReports.html(a)
p("html_escapes", html.contains("a&lt;b") && !html.contains("a<b"))
p("html_bowshot", html.contains("built with Bowshot 0.1.4"))
p("html_has_segment", html.contains("<td>run<td>100<td>"))
// history.jsonl: one compact line a test, appended in perf/ of the support folder (beside reports/), local only
let sup = dir.appendingPathComponent("support")
let run = PerfRun(setup: PerfSetup(support: sup, resources: dir, id: "T", appName: "G", version: "1"), routes: [])
run.results = a.routes
_ = run.write(open: false); _ = run.write(open: false)
let hist = (try? String(contentsOf: sup.appendingPathComponent("perf/history.jsonl"), encoding: .utf8)) ?? ""
let histLines = hist.split(separator: "\n")
p("history_lines", histLines.count)
p("history_json", histLines.allSatisfy { (try? JSONSerialization.jsonObject(with: Data($0.utf8))) != nil })
p("settings_fp_changes", PerfReports.settingsFingerprint(a.settings) != PerfReports.settingsFingerprint([PerfSettingRow(label: "Render scale", value: "100 %", isDefault: true)]))
'''


@unittest.skipUnless(sys.platform == 'darwin' and shutil.which('swiftc'), 'needs swiftc on macOS')
class PerfTestSwift(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        t = Path(cls.tmp.name)
        routes = t / 'perf.tsv'
        routes.write_text('\n'.join([
            '# a comment', 'route\tplain-run\tfield-plain\tabout', 'prelude\tf2000:A~f12,f2300:A~f12\t3400', 'settle\t60',
            'segment\tstand\t300\t\twarming\twarmup', 'segment\trun\t700\tf0:LUp~f700\trunning',
            'segment\tcamera\t500\tf0:RRight~f120,f200:RLeft~f240\tturning',
            'route\tother\tfield-gate\tabout', 'prelude\tf2000:A~f12\t3000', 'segment\tonly\t100\t\tx', '']))
        (t / 'main.swift').write_text(MAIN)
        exe = t / 'perftest'
        r = subprocess.run(['swiftc', '-O', '-o', str(exe), str(SOURCE), str(t / 'main.swift')], capture_output=True, text=True)
        if r.returncode: raise RuntimeError(r.stderr)
        out = subprocess.run([str(exe), str(routes), str(t)], capture_output=True, text=True, check=True).stdout
        cls.out = {}
        cls.bad = []
        for line in out.splitlines():
            k, _, v = line.partition('=')
            if k == 'bad': cls.bad.append(v)
            else: cls.out[k] = v

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_history_is_appended_locally(self):
        self.assertEqual(self.out['history_lines'], '2')   # two tests, two lines, never rewritten
        self.assertEqual(self.out['history_json'], 'true')

    def test_routes_and_plan(self):
        o = self.out
        self.assertEqual((o['error'], o['routes']), ('none', 'plain-run,other'))
        # segments follow each other with the settle between them; each segment's steps are shifted to its start
        self.assertEqual(o['windows'], 'stand:3400-3700:true,run:3760-4460:false,camera:4520-5020:false')
        self.assertEqual(o['keys'], 'f2000:A~f12,f2300:A~f12,f3760:LUp~f700,f4520:RRight~f120,f4720:RLeft~f240')
        # one capture before the first segment and in each settle, one after the last: never inside a measured window
        self.assertEqual(o['shots'], '3395,3730,4490,5025')
        self.assertEqual(o['end'], '5050')
        self.assertEqual((o['fingerprint_stable'], o['fingerprint_differs']), ('true', 'true'))

    def test_bad_routes_are_named(self):
        self.assertEqual(len(self.bad), 5)
        self.assertIn('line 1', self.bad[0]); self.assertIn('after a route', self.bad[0])
        self.assertIn('not f<frame>', self.bad[1])
        self.assertIn('starts after', self.bad[2])
        self.assertIn('unknown record bogus', self.bad[3])
        self.assertIn('needs a prelude and at least one segment', self.bad[4])

    def test_segment_numbers(self):
        o = self.out
        self.assertEqual((o['frames_parsed'], o['seg_frames']), ('100', '100'))
        self.assertEqual((o['seg_frame_p50'], o['seg_frame_max'], o['seg_gpu_p50']), ('16.7', '40.0', '8.0'))
        self.assertEqual(o['seg_over'], '1')   # one frame over 1.5 vsyncs
        self.assertAlmostEqual(float(o['seg_fps']), 59.9, delta=0.2)
        self.assertEqual(o['seg_mem'], '1000.0/1100.0/1200.0')   # the footprint rows inside the segment's seconds: first, median, peak
        self.assertEqual(o['pct'], '5.0')
        self.assertEqual((o['empty_frames'], o['empty_fps']), ('0', 'true'))   # a segment the host never reached: no numbers, not a crash
        self.assertEqual(o['last_frame'], '1099')

    def test_report(self):
        o = self.out
        self.assertEqual(o['warnings'], '4')   # battery, a warm Mac, the incomplete route and its red lines
        self.assertEqual((o['html_escapes'], o['html_has_segment'], o['settings_fp_changes'], o['html_bowshot']), ('true', 'true', 'true', 'true'))

    def test_oot_routes_are_valid(self):
        """The game's own perf.tsv parses and every segment's steps lie inside it"""
        t = Path(self.tmp.name)
        (t / 'oot').mkdir(exist_ok=True)
        (t / 'oot/main.swift').write_text('import Foundation\nlet p = PerfRoutes.parse(try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8))\n'
                                        'print(p.error ?? "none"); for r in p.routes { let pl = PerfRoutes.plan(r); print(r.name, r.save, pl.windows.count, pl.endFrame) }\n')
        exe = t / 'oot/run'
        r = subprocess.run(['swiftc', '-o', str(exe), str(SOURCE), str(t / 'oot/main.swift')], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        out = subprocess.run([str(exe), str(ROOT / 'dm/games/0400486024DEC000/perf.tsv')], capture_output=True, text=True, check=True).stdout.splitlines()
        self.assertEqual(out[0], 'none')
        self.assertEqual([l.split()[0] for l in out[1:]], ['plain-run', 'gate-camera', 'village-camera'])


if __name__ == '__main__':
    unittest.main()
