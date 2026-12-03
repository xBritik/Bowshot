// Performance test of the Mac app: a fixed route played from a reference save with the settings the player chose, then a report of frame time, GPU time and memory per segment.
// The route is a game's perf.tsv (dm/games/<id>/perf.tsv, Resources/dm/perf.tsv in the app): routes of segments whose inputs are written in frames, so that the same inputs reach the
// game in the same frames on every run (DM_DETCLOCK: the guest clock follows the presents). The host is not changed: launcher.c starts it with the route's environment, this file reads
// its DM_NVN_TSV (frame times) and DM_MEMSTAT (memory) tables afterwards and writes report.json and report.html. Everything here is plain Foundation so that
// dm/tools/tests/test_perf_test.py can compile it on its own.
import CryptoKit
import Foundation

// MARK: - Route

enum PerfRoutes {
    struct Segment: Equatable {
        let name: String
        let frames: Int
        let keys: [String]     // DM_KEYS steps, "f<frame from the segment's start>:<buttons>[~f<hold>]"
        let about: String
        let warmup: Bool       // reported, but left out of the verdict: caches are still cold
    }
    struct Route: Equatable {
        let name: String
        let save: String       // the reference save's folder name (perf/saves/<save>)
        let about: String
        var prelude: [String] = []   // DM_KEYS steps in absolute frames: the menus up to the loaded scene
        var start = 0                // the frame of the first segment
        var settle = 60              // frames of no input between two segments, so each starts from a quiet game
        var segments: [Segment] = []
    }

    /// perf.tsv: `route<TAB>name<TAB>save<TAB>about`, then for that route `prelude<TAB>steps<TAB>start frame`, `settle<TAB>frames` (optional) and
    /// `segment<TAB>name<TAB>frames<TAB>steps<TAB>about[<TAB>warmup]`. Returns the routes, or the first error as a line.
    static func parse(_ text: String) -> (routes: [Route], error: String?) {
        var routes: [Route] = []
        for (n, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = String(raw)
            if line.trimmingCharacters(in: .whitespaces).isEmpty || line.hasPrefix("#") { continue }
            let c = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            func bad(_ why: String) -> (routes: [Route], error: String?) { (routes, "perf.tsv line \(n + 1): \(why)") }
            switch c[0] {
            case "route":
                guard c.count >= 3, !c[1].isEmpty, !c[2].isEmpty else { return bad("route needs a name and a save") }
                routes.append(Route(name: c[1], save: c[2], about: c.count > 3 ? c[3] : ""))
            case "prelude":
                guard !routes.isEmpty, c.count >= 3, let start = Int(c[2]), start > 0 else { return bad("prelude needs steps and a start frame, after a route") }
                guard let steps = steps(c[1]) else { return bad("the prelude's steps are not f<frame>:<buttons> lists") }
                routes[routes.count - 1].prelude = steps; routes[routes.count - 1].start = start
            case "settle":
                guard !routes.isEmpty, c.count >= 2, let f = Int(c[1]), f >= 0 else { return bad("settle needs a number of frames, after a route") }
                routes[routes.count - 1].settle = f
            case "segment":
                guard !routes.isEmpty, c.count >= 4, !c[1].isEmpty, let frames = Int(c[2]), frames > 0 else { return bad("segment needs a name, a length in frames and steps, after a route") }
                guard let keys = steps(c[3]) else { return bad("the segment's steps are not f<frame>:<buttons> lists") }
                for k in keys { if let f = frame(of: k), f >= frames { return bad("step \(k) starts after the segment's \(frames) frames") } }
                let warm = c.count > 5 && c[5] == "warmup"
                routes[routes.count - 1].segments.append(Segment(name: c[1], frames: frames, keys: keys, about: c.count > 4 ? c[4] : "", warmup: warm))
            default: return bad("unknown record \(c[0])")
            }
        }
        for r in routes where r.segments.isEmpty || r.start == 0 { return (routes, "route \(r.name) needs a prelude and at least one segment") }
        return (routes, nil)
    }

    /// "f10:A~f12,f40:LUp~f300" as steps; nil when one is not in frames. An empty text is no step.
    static func steps(_ text: String) -> [String]? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return [] }
        let parts = t.split(separator: ",").map(String.init)
        for p in parts where frame(of: p) == nil { return nil }
        return parts
    }
    static func frame(of step: String) -> Int? {
        guard step.hasPrefix("f"), let colon = step.firstIndex(of: ":") else { return nil }
        return Int(step[step.index(after: step.startIndex)..<colon])
    }
    static func shifted(_ step: String, by frames: Int) -> String {
        let colon = step.firstIndex(of: ":")!
        return "f\(frame(of: step)! + frames)" + step[colon...]
    }

    /// A short identity of what the route plays, so two reports are compared only when they ran the same route.
    static func fingerprint(_ r: Route) -> String {
        var s = "\(r.name)|\(r.save)|\(r.start)|\(r.settle)|\(r.prelude.joined(separator: ","))"
        for g in r.segments { s += "|\(g.name):\(g.frames):\(g.keys.joined(separator: ",")):\(g.warmup)" }
        return SHA256.hash(data: Data(s.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    struct Window: Equatable { let name: String; let start: Int; let end: Int; let warmup: Bool }   // [start, end) in frames
    struct Plan: Equatable {
        let keys: String          // DM_KEYS for the whole route
        let windows: [Window]
        let shots: [Int]          // one capture in each settle, and one after the last segment: never inside a measured window
        let endFrame: Int         // the host is stopped once this frame is presented
    }

    static func plan(_ r: Route) -> Plan {
        var keys = r.prelude, windows: [Window] = [], shots: [Int] = []
        var at = r.start
        for (i, g) in r.segments.enumerated() {
            if i > 0 { shots.append(at - max(r.settle / 2, 1)) } else { shots.append(at - 5) }
            windows.append(Window(name: g.name, start: at, end: at + g.frames, warmup: g.warmup))
            keys += g.keys.map { shifted($0, by: at) }
            at += g.frames + r.settle
        }
        let last = windows.last!.end
        shots.append(last + 5)
        return Plan(keys: keys.joined(separator: ","), windows: windows, shots: shots, endFrame: last + 30)
    }
}

// MARK: - Measures

enum PerfStats {
    /// nearest-rank percentile, as scripts/bench.py
    static func percentile(_ xs: [Double], _ p: Double) -> Double? {
        if xs.isEmpty { return nil }
        let s = xs.sorted()
        return s[min(s.count - 1, max(0, Int((p / 100 * Double(s.count)).rounded(.up)) - 1))]
    }
    static func round(_ x: Double?, _ digits: Int = 2) -> Double? {
        guard let x = x else { return nil }
        let k = pow(10.0, Double(digits)); return (x * k).rounded() / k
    }

    /// DM_NVN_TSV (frame, @metric, value): the per-frame timing rows, by frame
    static func parseFrames(_ text: String) -> [Int: [String: Double]] {
        var rows: [Int: [String: Double]] = [:]
        for ln in text.split(separator: "\n") {
            let c = ln.split(separator: "\t")
            guard c.count == 3, c[1].hasPrefix("@"), let f = Int(c[0]), let v = Double(c[2]) else { continue }
            rows[f, default: [:]][String(c[1])] = v
        }
        return rows
    }
    /// DM_MEMSTAT: one line a second, the column "phys_footprint" in MiB; (seconds, MiB)
    static func parseMemory(_ text: String) -> [(t: Double, mib: Double)] {
        var col: Int?, out: [(Double, Double)] = []
        for ln in text.split(separator: "\n") {
            if ln.hasPrefix("#") { continue }
            let c = ln.split(separator: "\t", omittingEmptySubsequences: false)
            if col == nil { col = c.firstIndex(of: "phys_footprint"); continue }
            guard let k = col, c.count > k, let t = Double(c[0]), let m = Double(c[k]) else { continue }
            out.append((t, m))
        }
        return out.map { (t: $0.0, mib: $0.1) }
    }

    struct Segment: Codable, Equatable {
        var name: String
        var warmup: Bool
        var frames: Int            // frames presented in the window
        var fps: Double?
        var frameP50: Double?, frameP95: Double?, frameP99: Double?, frameMax: Double?   // ms from one frame's start to the next
        var gpuP50: Double?, gpuP95: Double?, gpuMax: Double?
        var overBudget: Int        // frames over 1.5 times 1/60 s: the spikes (a frame shown for longer than one refresh)
        var memStartMiB: Double?, memMedianMiB: Double?, memPeakMiB: Double?
    }

    static func segment(_ w: PerfRoutes.Window, frames rows: [Int: [String: Double]], memory: [(t: Double, mib: Double)]) -> Segment {
        let sel = rows.filter { $0.key >= w.start && $0.key < w.end }.sorted { $0.key < $1.key }.map { $0.value }
        let ft = sel.compactMap { $0["@frame_ms"] }.filter { $0 > 0 }
        let gpu = sel.compactMap { $0["@gpu_ms"] }.filter { $0 >= 0 }
        let times = sel.compactMap { $0["@t_s"] }
        var fps: Double?
        if times.count > 1, let a = times.first, let b = times.last, b > a { fps = Double(times.count - 1) / (b - a) }
        var s = Segment(name: w.name, warmup: w.warmup, frames: sel.count, fps: round(fps, 1),
                        frameP50: round(percentile(ft, 50)), frameP95: round(percentile(ft, 95)), frameP99: round(percentile(ft, 99)), frameMax: round(ft.max()),
                        gpuP50: round(percentile(gpu, 50)), gpuP95: round(percentile(gpu, 95)), gpuMax: round(gpu.max()),
                        overBudget: ft.filter { $0 > 1000.0 / 60 * 1.5 }.count)
        if let t0 = times.first, let t1 = times.last {
            let mem = memory.filter { $0.t >= t0 - 0.5 && $0.t <= t1 + 0.5 }.map { $0.mib }
            s.memStartMiB = round(mem.first, 0); s.memMedianMiB = round(percentile(mem, 50), 0); s.memPeakMiB = round(mem.max(), 0)
        }
        return s
    }
}

// MARK: - Report

struct PerfSettingRow: Codable, Equatable { var label: String; var value: String; var isDefault: Bool }

struct PerfRouteReport: Codable {
    var name: String
    var fingerprint: String
    var save: String
    var about: String
    var status: String          // "ok", "incomplete" (the host ended before the last frame) or "failed" (no frame at all)
    var notes: [String]
    var redLines: Int
    var segments: [PerfStats.Segment]
}

struct PerfReport: Codable {
    var schema = 1
    var date: String
    var app: String
    var version: String
    var bowshot: String?        // the Bowshot version that built the app (Info.plist BowshotVersion), when it says
    var machine: [String: String]
    var settings: [PerfSettingRow]
    var settingsFingerprint: String
    var routes: [PerfRouteReport]
}

enum PerfReports {
    static func settingsFingerprint(_ rows: [PerfSettingRow]) -> String {
        let s = rows.map { "\($0.label)=\($0.value)" }.joined(separator: "|")
        return SHA256.hash(data: Data(s.utf8)).prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    static func machine() -> [String: String] {
        func sysctl(_ name: String) -> String? {
            var n = 0; guard sysctlbyname(name, nil, &n, nil, 0) == 0, n > 0 else { return nil }
            var b = [CChar](repeating: 0, count: n); guard sysctlbyname(name, &b, &n, nil, 0) == 0 else { return nil }
            return String(cString: b)
        }
        var m: [String: String] = [:]
        m["model"] = sysctl("hw.model"); m["cpu"] = sysctl("machdep.cpu.brand_string")
        m["memoryGB"] = String(ProcessInfo.processInfo.physicalMemory >> 30)
        m["macOS"] = ProcessInfo.processInfo.operatingSystemVersionString
        m["cores"] = String(ProcessInfo.processInfo.activeProcessorCount)
        m["lowPowerMode"] = ProcessInfo.processInfo.isLowPowerModeEnabled ? "on" : "off"
        m["thermalState"] = ["nominal", "fair", "serious", "critical"][min(ProcessInfo.processInfo.thermalState.rawValue, 3)]
        m["power"] = powerSource()
        return m.compactMapValues { $0 }
    }
    /// "battery" or "AC power" from pmset; "unknown" when it cannot be read
    static func powerSource() -> String {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset"); p.arguments = ["-g", "batt"]; p.standardOutput = pipe; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return "unknown" }
        let text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        if text.contains("Battery Power") { return "battery" }
        return text.contains("AC Power") ? "AC power" : "unknown"
    }

    /// What decides whether a report is a fair comparison: warnings shown on top of it
    static func warnings(_ r: PerfReport) -> [String] {
        var w: [String] = []
        if r.machine["power"] == "battery" { w.append("Ran on battery: the GPU and CPU clocks may be lower than on AC power.") }
        if r.machine["lowPowerMode"] == "on" { w.append("Low Power Mode was on.") }
        if let t = r.machine["thermalState"], t != "nominal" { w.append("The Mac was already warm (thermal state \(t)) when the test started.") }
        for x in r.routes where x.status != "ok" { w.append("Route \(x.name): \(x.status). \(x.notes.joined(separator: " "))") }
        for x in r.routes where x.redLines > 0 { w.append("Route \(x.name): \(x.redLines) warning line(s) from the host in the game log ([RED]: a slow step, or something not implemented yet). They do not stop the test; read them in ~/Library/Logs/nxnative.") }
        return w
    }

    static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    static func f(_ x: Double?, _ unit: String = "") -> String { x.map { String(format: "%g", $0) + unit } ?? "n/a" }

    /// The same route and settings, an earlier report: the change in each segment's medians
    static func previous(in dir: URL, route: PerfRouteReport, settings: String, before date: String) -> (date: String, report: PerfRouteReport)? {
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted(by: >)
        for n in names where n < date {
            guard let data = try? Data(contentsOf: dir.appendingPathComponent(n).appendingPathComponent("report.json")),
                  let old = try? JSONDecoder().decode(PerfReport.self, from: data), old.settingsFingerprint == settings,
                  let r = old.routes.first(where: { $0.fingerprint == route.fingerprint && $0.status == "ok" }) else { continue }
            return (old.date, r)
        }
        return nil
    }

    static func html(_ r: PerfReport, previous: [String: (date: String, report: PerfRouteReport)] = [:]) -> String {
        var h = "<!doctype html><meta charset=utf-8><title>Performance test</title><style>body{font:14px -apple-system,sans-serif;max-width:960px;margin:24px auto;padding:0 16px;color:#1d1d1f}"
        h += "table{border-collapse:collapse;width:100%;margin:8px 0 20px}th,td{padding:5px 8px;border-bottom:1px solid #ddd;text-align:right}th:first-child,td:first-child{text-align:left}"
        h += ".warn{background:#fff4d6;border-left:4px solid #e0a800;padding:8px 12px;margin:6px 0}.dim{color:#6e6e73}.warm td{color:#6e6e73}h2{margin-top:28px}.chg{color:#6e6e73;font-size:12px}</style>"
        h += "<h1>Performance test</h1><p class=dim>\(esc(r.app)) \(esc(r.version))\(r.bowshot.map { " &middot; built with Bowshot " + esc($0) } ?? "") &middot; \(esc(r.date))</p>"
        for w in warnings(r) { h += "<div class=warn>\(esc(w))</div>" }
        h += "<h2>Machine</h2><p>" + r.machine.sorted { $0.key < $1.key }.map { "\(esc($0.key)): <b>\(esc($0.value))</b>" }.joined(separator: " &middot; ") + "</p>"
        h += "<h2>Settings</h2><table><tr><th>Setting<th>Value<th></tr>"
        for s in r.settings { h += "<tr><td>\(esc(s.label))<td>\(esc(s.value))<td class=dim>\(s.isDefault ? "default" : "changed")</tr>" }
        h += "</table>"
        for route in r.routes {
            h += "<h2>\(esc(route.name))</h2><p class=dim>\(esc(route.about)) &middot; save \(esc(route.save)) &middot; route \(route.fingerprint)</p>"
            h += "<table><tr><th>Segment<th>Frames<th>fps<th>Frame p50<th>p95<th>p99<th>GPU p50<th>p95<th>Memory peak<th>Slow frames</tr>"
            let old = previous[route.name]
            for s in route.segments {
                var delta = ""
                if let o = old?.report.segments.first(where: { $0.name == s.name }), let a = s.gpuP50, let b = o.gpuP50 { delta = String(format: " <span class=chg>(%+.2f)</span>", a - b) }
                h += "<tr\(s.warmup ? " class=warm" : "")><td>\(esc(s.name))\(s.warmup ? " (warm-up)" : "")<td>\(s.frames)<td>\(f(s.fps))<td>\(f(s.frameP50, " ms"))<td>\(f(s.frameP95))<td>\(f(s.frameP99))"
                h += "<td>\(f(s.gpuP50, " ms"))\(delta)<td>\(f(s.gpuP95))<td>\(f(s.memPeakMiB, " MiB"))<td>\(s.overBudget)</tr>"
            }
            h += "</table>"
            if let o = old { h += "<p class=dim>Change in brackets: GPU p50 against the test of \(esc(o.date)), same route and settings.</p>" }
        }
        return h
    }
}

// MARK: - A run

struct PerfSetup {
    let support: URL      // the app's Application Support folder for this game
    let resources: URL    // Contents/Resources
    let id: String
    let appName: String
    let version: String
    var bowshot: String? = nil
}

/// Where the route and its reference saves are: the bundle's Resources/dm/perf*, then the player's folder (perf/ in the app's support folder, which also takes a perf.tsv of its own)
enum PerfFiles {
    static func routeFile(_ s: PerfSetup) -> URL? {
        for u in [s.support.appendingPathComponent("perf/perf.tsv"), s.resources.appendingPathComponent("dm/perf.tsv")] where FileManager.default.fileExists(atPath: u.path) { return u }
        return nil
    }
    static func saveFolder(_ s: PerfSetup, _ name: String) -> URL? {
        for u in [s.resources.appendingPathComponent("dm/perf/saves/\(name)"), s.support.appendingPathComponent("perf/saves/\(name)")] {
            var dir: ObjCBool = false
            if FileManager.default.fileExists(atPath: u.path, isDirectory: &dir), dir.boolValue { return u }
        }
        return nil
    }
    /// The routes whose reference save is present; the first problem otherwise
    static func available(_ s: PerfSetup) -> (routes: [PerfRoutes.Route], problem: String?) {
        guard let f = routeFile(s), let text = try? String(contentsOf: f, encoding: .utf8) else { return ([], nil) }
        let parsed = PerfRoutes.parse(text)
        if let e = parsed.error { return ([], e) }
        let ok = parsed.routes.filter { saveFolder(s, $0.save) != nil }
        return (ok, ok.isEmpty ? "the reference saves are missing (perf/saves/<name> in the app's bundle or support folder)" : nil)
    }
}

final class PerfRun {
    static var shared: PerfRun?
    static var settingsRows: () -> [PerfSettingRow] = { [] }   // set by Launcher.swift: the settings as the test applies them

    let setup: PerfSetup
    let routes: [PerfRoutes.Route]
    let outDir: URL
    let date: String
    var results: [PerfRouteReport] = []
    var current: (route: PerfRoutes.Route, plan: PerfRoutes.Plan, dir: URL)?
    var logStart: UInt64 = 0   // where this route's lines begin in the launch's log, which every route and the launcher write to
    var logURL: URL { URL(fileURLWithPath: NSHomeDirectory() + "/Library/Logs/nxnative/\(setup.id).log") }

    init(setup: PerfSetup, routes: [PerfRoutes.Route]) {
        self.setup = setup; self.routes = routes
        let df = DateFormatter(); df.locale = Locale(identifier: "en_US_POSIX"); df.dateFormat = "yyyy-MM-dd_HHmmss"
        date = df.string(from: Date())
        outDir = setup.support.appendingPathComponent("perf/reports/\(date)")
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    /// The environment of one route's host: the reference save copied, the clock deterministic, the tables written. What the player set in the window stays.
    func prepare(_ i: Int) -> Bool {
        let r = routes[i], plan = PerfRoutes.plan(r)
        let dir = outDir.appendingPathComponent(r.name)
        let fm = FileManager.default
        guard let src = PerfFiles.saveFolder(setup, r.save) else { return false }
        try? fm.removeItem(at: dir)
        do {
            try fm.createDirectory(at: dir.appendingPathComponent("temp"), withIntermediateDirectories: true)
            try fm.copyItem(at: src, to: dir.appendingPathComponent("save"))   // a copy: the player's own save is not touched, and the route starts from the same files every time
        } catch { fputs("[RED] perf: cannot prepare \(dir.path): \(error)\n", stderr); return false }
        let env: [String: String] = [
            "DM_SAVE": dir.appendingPathComponent("save").path, "DM_TEMP": dir.appendingPathComponent("temp").path,
            "DM_SAVE_SYNC": "0", "DM_MIC": "0", "DM_AUDIO": "0",
            "DM_DETCLOCK": "16666667", "DM_DETCLOCK_PACE": "1", "DM_WINDOW_TOP": "1",
            "DM_KEYS": plan.keys,
            "DM_NVN_TSV": dir.appendingPathComponent("frames.tsv").path, "DM_NVN_TSV_CALLS": "0",
            "DM_MEMSTAT": dir.appendingPathComponent("mem.tsv").path,
            "DM_NVN_SHOT": plan.shots.map(String.init).joined(separator: ",") + ":" + dir.appendingPathComponent("shot_%d.png").path,
        ]
        for (k, v) in env { setenv(k, v, 1) }
        unsetenv("DM_SAVE_SYNC_CHOICE"); unsetenv("DM_CTL"); unsetenv("DM_REC")
        current = (r, plan, dir)
        logStart = ((try? FileManager.default.attributesOfItem(atPath: logURL.path)[.size]) as? NSNumber)?.uint64Value ?? 0
        return true
    }

    /// The last frame DM_NVN_TSV has reached, read from its tail
    static func lastFrame(_ file: URL) -> Int {
        guard let h = try? FileHandle(forReadingFrom: file) else { return 0 }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: size > 8192 ? size - 8192 : 0)
        let text = String(data: (try? h.readToEnd()) ?? Data(), encoding: .utf8) ?? ""
        var last = 0
        for ln in text.split(separator: "\n").suffix(40) { if let f = Int(ln.split(separator: "\t").first ?? "") { last = max(last, f) } }
        return last
    }
    func reachedEnd() -> Bool {
        guard let c = current else { return true }
        return PerfRun.lastFrame(c.dir.appendingPathComponent("frames.tsv")) >= c.plan.endFrame
    }

    /// After the host stopped: the route's numbers
    func finish(hostStatus: Int32) {
        guard let c = current else { return }
        let tsv = c.dir.appendingPathComponent("frames.tsv")
        let frames = PerfStats.parseFrames((try? String(contentsOf: tsv, encoding: .utf8)) ?? "")
        let memory = PerfStats.parseMemory((try? String(contentsOf: c.dir.appendingPathComponent("mem.tsv"), encoding: .utf8)) ?? "")
        var notes: [String] = []
        let last = frames.keys.max() ?? 0
        var status = "ok"
        if last == 0 { status = "failed"; notes.append("The game drew no frame.") }
        else if last < c.plan.endFrame { status = "incomplete"; notes.append("The game ended at frame \(last) of \(c.plan.endFrame) (exit status \(hostStatus)).") }
        var log = ""   // this route's part of the log: from where it began
        if let h = try? FileHandle(forReadingFrom: logURL) { try? h.seek(toOffset: logStart); log = String(data: (try? h.readToEnd()) ?? Data(), encoding: .utf8) ?? ""; try? h.close() }
        let red = log.split(separator: "\n").filter { $0.contains("[RED]") }.count
        try? log.write(to: c.dir.appendingPathComponent("host.log"), atomically: true, encoding: .utf8)   // kept beside the route's tables: the host's lines for this route only
        let segs = c.plan.windows.map { PerfStats.segment($0, frames: frames, memory: memory) }
        for s in segs where s.frames < (c.plan.windows.first { $0.name == s.name }.map { $0.end - $0.start } ?? 0) * 9 / 10 && status == "ok" {
            status = "incomplete"; notes.append("Segment \(s.name) presented only \(s.frames) frames.")
        }
        results.append(PerfRouteReport(name: c.route.name, fingerprint: PerfRoutes.fingerprint(c.route), save: c.route.save, about: c.route.about,
                                       status: status, notes: notes, redLines: red, segments: segs))
        current = nil
    }

    /// report.json and report.html, then the page opened
    func write(open: Bool) -> URL {
        let rows = PerfRun.settingsRows()
        let fp = PerfReports.settingsFingerprint(rows)
        let report = PerfReport(date: date, app: setup.appName, version: setup.version, bowshot: setup.bowshot, machine: PerfReports.machine(), settings: rows, settingsFingerprint: fp, routes: results)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? enc.encode(report).write(to: outDir.appendingPathComponent("report.json"))
        // perf/history.jsonl: one compact line a test, appended and never rewritten, so a run stays on record after its folder is deleted. Local only: nothing is sent anywhere.
        let one = JSONEncoder(); one.outputFormatting = [.sortedKeys]
        if var line = try? one.encode(report) {
            line.append(0x0A)
            let hist = outDir.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("history.jsonl")
            if let h = try? FileHandle(forWritingTo: hist) { defer { try? h.close() }; _ = try? h.seekToEnd(); try? h.write(contentsOf: line) }
            else { try? line.write(to: hist) }
        }
        var prev: [String: (date: String, report: PerfRouteReport)] = [:]
        let reports = outDir.deletingLastPathComponent()
        for r in results { if let p = PerfReports.previous(in: reports, route: r, settings: fp, before: date) { prev[r.name] = p } }
        let page = outDir.appendingPathComponent("report.html")
        try? PerfReports.html(report, previous: prev).write(to: page, atomically: true, encoding: .utf8)
        if open {
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = [page.path]
            try? p.run()
        }
        return page
    }
}

// MARK: - launcher.c

private func perfSetup(_ support: UnsafePointer<CChar>, _ resources: UnsafePointer<CChar>, _ id: UnsafePointer<CChar>) -> PerfSetup {
    let info = Bundle.main.infoDictionary ?? [:]
    return PerfSetup(support: URL(fileURLWithPath: String(cString: support)), resources: URL(fileURLWithPath: String(cString: resources)), id: String(cString: id),
                     appName: info["CFBundleName"] as? String ?? "Game", version: info["CFBundleShortVersionString"] as? String ?? "",
                     bowshot: (info["BowshotVersion"] as? String).flatMap { $0.isEmpty ? nil : $0 })
}

/// 1 when the app has a performance test (a route and its reference save), else 0. The window's button asks before it is shown.
@_cdecl("dm_mac_perf_available")
public func dmMacPerfAvailable(_ support: UnsafePointer<CChar>, _ resources: UnsafePointer<CChar>, _ id: UnsafePointer<CChar>) -> Int32 {
    PerfFiles.available(perfSetup(support, resources, id)).routes.isEmpty ? 0 : 1
}

/// Starts a test: the number of routes it will play (only the one named, when route is not NULL), 0 when there is none (the reason is on stderr)
@_cdecl("dm_mac_perf_begin")
public func dmMacPerfBegin(_ support: UnsafePointer<CChar>, _ resources: UnsafePointer<CChar>, _ id: UnsafePointer<CChar>, _ route: UnsafePointer<CChar>?) -> Int32 {
    let s = perfSetup(support, resources, id), a = PerfFiles.available(s)
    guard !a.routes.isEmpty else { fputs("[RED] perf: \(a.problem ?? "this game has no performance test")\n", stderr); return 0 }
    var routes = a.routes
    if let r = route.map({ String(cString: $0) }) {
        routes = routes.filter { $0.name == r }
        guard !routes.isEmpty else { fputs("[RED] perf: no route named \(r) (the routes: \(a.routes.map(\.name).joined(separator: ", ")))\n", stderr); return 0 }
    }
    PerfRun.shared = PerfRun(setup: s, routes: routes)
    fputs("perf: \(routes.count) route(s), report in \(PerfRun.shared!.outDir.path)\n", stderr)
    return Int32(routes.count)
}
/// The environment of route i; 1 when the host can start
@_cdecl("dm_mac_perf_prepare")
public func dmMacPerfPrepare(_ i: Int32) -> Int32 { PerfRun.shared?.prepare(Int(i)) == true ? 1 : 0 }
/// 1 once the route's last frame was presented: launcher.c then stops the host
@_cdecl("dm_mac_perf_reached_end")
public func dmMacPerfReachedEnd() -> Int32 { PerfRun.shared?.reachedEnd() == true ? 1 : 0 }
/// The host has stopped (its status): the route's numbers are read
@_cdecl("dm_mac_perf_route_done")
public func dmMacPerfRouteDone(_ status: Int32) { PerfRun.shared?.finish(hostStatus: status) }
/// The report is written, and shown unless DM_PERF_OPEN=0
@_cdecl("dm_mac_perf_finish")
public func dmMacPerfFinish() {
    guard let run = PerfRun.shared else { return }
    let page = run.write(open: getenv("DM_PERF_OPEN").map { String(cString: $0) != "0" } ?? true)
    fputs("perf: report \(page.path)\n", stderr)
}
