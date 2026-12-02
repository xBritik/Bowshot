// Launcher settings, validation and persistence. Shared by the iOS UI, the Mac app's settings window (dm/mac/Launcher.swift) and the native storage regression test.
import Foundation
import Combine

struct Setting: Decodable, Identifiable {
    let env, kind, label, note, def: String
    let section: String?   // heading on the settings screen; absent in older bundles
    let needs: String?     // "<VAR>=<value>": a sub-setting, drawn only while that setting has that value
    let enabled: String?   // "<VAR>=<value>": drawn always, greyed out until that setting has that value (its label says why)
    let level: String?     // "basic": shown first (the Mac window's Basic settings); any other or none: Advanced settings. The iPhone keeps one list
    let base: Base?        // render scale: the 3D views' size at 1.0, docked and handheld, for the size in pixels (the Mac window)
    struct Base: Decodable { let docked, handheld: [Int] }
    let options: [[String]]?   // choice: [value, label]
    let min, max, step: Double?   // range
    let on, off: String?   // toggle: the values the variable takes (1 / 0 when not given)
    var id: String { env }
    var sectionTitle: String { section ?? "Game" }
    var basic: Bool { level == "basic" }
    var onValue: String { on ?? "1" }
    var offValue: String { off ?? "0" }
    func isDefault(_ v: String) -> Bool {   // a range compares as numbers (a slider writes 1.00 for 1.0)
        kind == "range" ? abs((Double(v) ?? .nan) - (Double(def) ?? .nan)) < 1e-6 : v == def
    }
    var rangeSpec: (bounds: ClosedRange<Double>, step: Double)? {
        guard kind == "range",
              let lo = min, let hi = max, lo.isFinite, hi.isFinite, lo <= hi else { return nil }
        let st = step ?? 0.05
        guard st.isFinite, st > 0 else { return nil }
        return (lo...hi, st)
    }
    func validRangeValue(_ v: String) -> Double? {
        guard let spec = rangeSpec, !v.contains(where: { $0 == "x" || $0 == "X" }),
              let n = Double(v), n.isFinite, spec.bounds.contains(n) else { return nil }
        return n
    }
    func accepts(_ v: String) -> Bool {   // a saved choice the game still offers
        switch kind {
        case "choice": return options?.contains { $0[0] == v } ?? false
        case "range": return validRangeValue(v) != nil
        case "toggle": return v == onValue || v == offValue
        default: return true
        }
    }
    let marks: [[String]]?   // range: [value, label] names for values (Bowshot: Ocarina of Time's Potato, 720p and Native render scales; from kid-with-sword-remake)
    enum CodingKeys: String, CodingKey { case env, kind, label, note, def = "default", section, needs, enabled, level, base, options, min, max, step, marks, on, off }
    // Bowshot: the same row with one more stop past its top, named for the Mac window's Dynamic resolution (LauncherModel.dynamicFrom)
    func withStop(at stop: Double, named name: String) -> Setting {
        Setting(env: env, kind: kind, label: label, note: note, def: def, section: section, needs: needs, enabled: enabled, level: level, base: base, options: options,
                min: min, max: stop, step: step, on: on, off: off, marks: (marks ?? []) + [[String(format: "%.10f", stop), name]])
    }
}
// Bowshot: one stop of the Quality slider (launcher.json's "presets", from the game's presets.tsv): the value each variable takes
struct Preset: Decodable, Identifiable {
    let name, note: String
    let values: [String: String]
    let fromMemoryGB: Double?   // the least memory a Mac has for this to be the stop the window starts on
    var id: String { name }
    enum CodingKeys: String, CodingKey { case name, note, values, fromMemoryGB = "from_memory_gb" }
}
struct SettingsFile: Decodable { let settings: [Setting]; let presets: [Preset]? }

// The Frame rate row offers 40 and 120 only where the screen shows 120 Hz: on an iPhone or iPad the host's reading of the game's screen (front_ios.m front_screen_max_fps:
// 60 on a screen below 120 Hz and in Low Power Mode, where the host holds 30 or 60 anyway, hle_nvn.c fps40_refused / high_cap_tick). The value in use stays listed, so a
// choice made on another screen is not dropped. The Mac app's window keeps every option: its display can change under the window
func offeredOptions(_ s: Setting, current: String?) -> [[String]] {
    let options = s.options ?? []
    #if canImport(UIKit)
    guard s.env == "DM_FPS_TARGET", front_screen_max_fps() < 120 else { return options }
    return options.filter { ($0[0] != "120" && $0[0] != "40") || $0[0] == current }
    #else
    return options
    #endif
}

final class LauncherModel: ObservableObject {
    let settings: [Setting]
    let memoryGB: Double        // this Mac's memory, which picks the stop a first start begins on
    let presets: [Preset]       // Bowshot: the Quality slider's stops, lightest first; empty for a game without them (no slider)
    // Bowshot (Mac window): Dynamic resolution works only from the game's own size, so it is the Render scale slider's last stop, not a row of its own. dynamicFrom is that size (1.0):
    // above it the slider means "Dynamic", and Play sends DM_RENDER_SCALE=1.0 with DM_DYNAMIC_RESOLUTION=1. Nil when the game has no such pair or a launch override fixes one of the two
    let dynamicFrom: Double?
    static let scaleEnv = "DM_RENDER_SCALE", dynamicEnv = "DM_DYNAMIC_RESOLUTION"
    let fixed: Set<String>      // set by an env file or by the launch environment: shown, not changed
    let fromFile: Set<String>   // of those, the ones an env file set (Bowshot: bowshot_build.sh's runtime.env); the Mac window does not draw them
    let fromLaunch: Set<String>   // of those, the ones the launch environment set (a front end's launch overrides, Xcode; DM_ENV_LAUNCH_KEYS from launcher.c or main.m)
    let ignoreSaved: Bool   // DM_SAVED_CHOICES=0: start from the defaults, and leave the saved choices as they are
    @Published var values: [String: String] = [:]

    private let defaults: UserDefaults

    init(_ settings: [Setting], presets: [Preset] = [], memoryGB: Double = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.presets = presets
        self.memoryGB = memoryGB
        let env = ProcessInfo.processInfo.environment
        fromLaunch = Set((env["DM_ENV_LAUNCH_KEYS"] ?? "").split(separator: " ").map(String.init))
        fromFile = Set((env["DM_ENV_FILE_KEYS"] ?? "").split(separator: " ").map(String.init))
        fixed = fromLaunch.union(fromFile)
        var settings = settings
        var from: Double? = nil
        #if !canImport(UIKit)
        if let i = settings.firstIndex(where: { $0.env == Self.scaleEnv && $0.kind == "range" }), let top = settings[i].max, let step = settings[i].step, abs(top - 1.0) < 1e-6, step > 0,
           settings.contains(where: { $0.env == Self.dynamicEnv }), fixed.isDisjoint(with: [Self.scaleEnv, Self.dynamicEnv]) {
            // the slider writes 4 decimals ("%.4f"), so the stop is rounded up to them: 1.0556, not 1.0555555556, which its own written value would exceed
            settings[i] = settings[i].withStop(at: ((top + step) * 10_000).rounded(.up) / 10_000, named: "Dynamic")
            from = top
        }
        #endif
        dynamicFrom = from
        self.settings = settings
        ignoreSaved = env["DM_SAVED_CHOICES"] == "0"
        if ignoreSaved { fputs("launcher: saved choices ignored (DM_SAVED_CHOICES=0)\n", stderr) }
        for s in settings {
            if fixed.contains(s.env), let v = env[s.env] {
                values[s.env] = v
                if !ignoreSaved, let saved = defaults.object(forKey: "launcher." + s.env) as? String {
                    fputs("launcher: saved choice \(s.env)=\(saved) not used: \(s.env)=\(v) is set (\(fromLaunch.contains(s.env) ? "launch environment" : "env file"))\n", stderr)
                }
                continue
            }
            if !ignoreSaved, let raw = defaults.object(forKey: "launcher." + s.env) {
                if let saved = raw as? String {   // a string: not string(forKey:), which turns a number into one
                    if s.accepts(saved) {
                        values[s.env] = saved
                    } else {
                        fputs("launcher: saved choice \(s.env)=\(saved) ignored: this build does not offer it\n", stderr)
                        values[s.env] = s.def
                    }
                } else {
                    fputs("launcher: saved choice for \(s.env) ignored: not a string\n", stderr)
                    values[s.env] = s.def
                }
            } else {
                values[s.env] = s.def
            }
        }
        // A choice saved by the earlier window, Dynamic resolution on at the game's own size, is the slider's last stop now. The toggle's value follows the slider from here on
        if let from = dynamicFrom, let scale = Double(values[Self.scaleEnv] ?? ""), let top = self.settings.first(where: { $0.env == Self.scaleEnv })?.max {
            if values[Self.dynamicEnv] == "1", abs(scale - from) < 0.0005 { values[Self.scaleEnv] = String(format: "%.4f", top) }
            values[Self.dynamicEnv] = (Double(values[Self.scaleEnv] ?? "") ?? 0) > from + 0.0005 ? "1" : "0"
        }
        // Bowshot: a Mac that has never played with these settings starts on the stop its memory suits (8 GB: Low Memory), not on the game's default stop
        if !ignoreSaved, !presets.isEmpty, defaults.object(forKey: Self.chosenKey) == nil, let i = recommendedPreset {
            choosePreset(i)
            fputs("launcher: quality stop \(presets[i].name) for a Mac with \(Int(memoryGB.rounded())) GB\n", stderr)
        }
    }

    static let chosenKey = "quality.chosen"   // set when Play keeps the settings: from then on the slider's stop is the player's, not the Mac's memory's
    /// Bowshot: the stop a Mac of this memory starts on (the highest `from_memory_gb` it reaches), nil when the game's stops name none
    var recommendedPreset: Int? {
        presets.indices.filter { presets[$0].fromMemoryGB.map { $0 <= memoryGB + 0.5 } ?? false }.max { presets[$0].fromMemoryGB! < presets[$1].fromMemoryGB! }
    }

    var sections: [String] {
        settings.reduce(into: []) { if !$0.contains($1.sectionTitle) { $0.append($1.sectionTitle) } }
    }
    // A row with "needs" is a sub-setting of the row it names: drawn only while that setting has that value, so a
    // setting that cannot do anything is not offered (an upscaler's detail with the upscaler off, rumble strength
    // with rumble off). A row naming a setting this game does not have stays drawn, as it has nothing to hide behind
    func visible(_ s: Setting) -> Bool { holds(s.needs) }
    // Whether a "<VAR>=<value>" condition holds now (true without one, or when it names a setting this game does not have)
    func holds(_ condition: String?) -> Bool {
        guard let n = condition, let eq = n.firstIndex(of: "=") else { return true }
        let key = String(n[n.startIndex..<eq]), want = String(n[n.index(after: eq)...])
        guard let v = values[key] else { return true }
        if let a = Double(v), let b = Double(want) { return abs(a - b) < 0.0005 }   // a range keeps four decimals ("1.0000"): compared as numbers
        return v == want
    }
    func isEnabled(_ s: Setting) -> Bool { holds(s.enabled) }
    func rows(in section: String) -> [Setting] { settings.filter { $0.sectionTitle == section && visible($0) } }
    // The Mac window: Basic settings first, then Advanced settings, each in the list's sections and order
    func sections(basic: Bool) -> [String] {
        settings.filter { $0.basic == basic }.reduce(into: []) { if !$0.contains($1.sectionTitle) { $0.append($1.sectionTitle) } }
    }
    // Bowshot: the Mac window leaves out a row the build fixed in its env file (it cannot be changed, so it only showed a greyed value) and the rows of no use here (Ocarina of Time has
    // one player: no pad to join). Their values still apply
    private static let hiddenOnMac: Set<String> = ["DM_PAD_PRESS_TO_JOIN"]
    func rows(in section: String, basic: Bool) -> [Setting] {
        rows(in: section).filter { $0.basic == basic && !fromFile.contains($0.env) && !Self.hiddenOnMac.contains($0.env) && !($0.env == Self.dynamicEnv && dynamicFrom != nil) }
    }
    enum RangeDisplay: Equatable {
        case slider(value: Double, bounds: ClosedRange<Double>, step: Double, label: String)
        case raw(String)
    }

    private func formattedRangeLabel(_ s: Setting, _ v: Double) -> String? {
        guard v.isFinite, let pct = Int(exactly: (v * 100).rounded()) else { return nil }
        let p = "\(pct) %"
        guard let b = s.base else { return p }
        let size = (values["DM_OPMODE"] ?? "1") == "0" ? b.handheld : b.docked
        guard size.count == 2 else { return p }
        if s.env == Self.scaleEnv, let from = dynamicFrom, v > from + 0.0005 {   // Bowshot: the last stop is the game's own size, lowered by the game under load
            guard let w = Int(exactly: (Double(size[0]) * from).rounded()), let h = Int(exactly: (Double(size[1]) * from).rounded()) else { return nil }
            return "up to \(w) × \(h) · Dynamic"
        }
        guard let w = Int(exactly: (Double(size[0]) * v).rounded()),
              let h = Int(exactly: (Double(size[1]) * v).rounded()) else { return nil }
        let px = "\(w) × \(h) (\(p))"
        // Bowshot: the name of the step the value sits on (Ocarina of Time's Potato, 720p), after the size
        if let name = s.marks?.first(where: { $0.count == 2 && abs((Double($0[0]) ?? -1) - v) < 0.001 })?[1] { return px + " · \(name)" }
        return px
    }

    // A range's label: its percentage, with the size in pixels for the chosen console mode when the list has the base size (the render scale)
    func rangeLabel(_ s: Setting, _ v: Double) -> String {
        formattedRangeLabel(s, v) ?? String(v)
    }

    // Safe display state for a range row: only finite in-range values with valid bounds construct a Slider and formatted label;
    // out-of-range, nonfinite or unparseable locked overrides render verbatim without a Slider.
    func rangeDisplay(_ s: Setting) -> RangeDisplay {
        let raw = values[s.env] ?? s.def
        guard let spec = s.rangeSpec,
              let n = s.validRangeValue(raw),
              let label = formattedRangeLabel(s, n) else { return .raw(raw) }
        return .slider(value: n, bounds: spec.bounds, step: spec.step, label: label)
    }
    // Bowshot: the Quality slider. A value matches when it is the stop's (a range compared as numbers: the slider writes four decimals)
    private func matches(_ v: String?, _ want: String) -> Bool {
        guard let v else { return false }
        if let a = Double(v), let b = Double(want) { return abs(a - b) < 0.0005 }
        return v == want
    }
    /// The stop the settings are on, nil when they are on none (a custom mix, set under Advanced settings)
    var presetIndex: Int? { presets.firstIndex { p in p.values.allSatisfy { matches(values[$0.key], $0.value) } } }
    /// The stop the slider shows: the one the settings are on, else the one most of its values match (the mix is then Custom)
    var nearestPreset: Int {
        presetIndex ?? presets.indices.max { a, b in score(presets[a]) < score(presets[b]) } ?? 0
    }
    private func score(_ p: Preset) -> Int { p.values.filter { matches(values[$0.key], $0.value) }.count }
    /// A stop sets its variables, except one an env file or the launch fixed (shown, not changed)
    func choosePreset(_ i: Int) {
        guard presets.indices.contains(i) else { return }
        for (env, v) in presets[i].values where !fixed.contains(env) { values[env] = v }
    }
    // The tested default of a row on this Mac: the game's, or the value of the stop this Mac's memory starts on
    private func tested(_ s: Setting) -> String { recommendedPreset.flatMap { presets[$0].values[s.env] } ?? s.def }
    private func isTested(_ s: Setting) -> Bool { matches(values[s.env] ?? s.def, tested(s)) }
    var changed: Bool { settings.contains { !fixed.contains($0.env) && !($0.env == Self.dynamicEnv && dynamicFrom != nil) && !isTested($0) } }

    // Reset every launcher choice to the game's defaults on the screen; values fixed by an env file or at launch stay. The saved choices are forgotten when Play applies
    // the defaults (apply() keeps no default), so Quit after Reset keeps them, and a choice a launch override hides is kept
    func reset() {
        for s in settings where !fixed.contains(s.env) { values[s.env] = tested(s) }
        fputs("launcher: settings reset to the game's defaults\n", stderr)
    }

    // Before the game starts: every setting not fixed by the launch environment or an env file goes into the environment (DM_LANG replaces the packed language main.m set as a default).
    // With persist=true (Play), only a choice that differs from the game's default is stored so a setting the player left at its default follows a later build's tested defaults.
    // With persist=false (no window: DM_LAUNCHER=0, --no-launcher, or "Show this window at launch" off), the same resolved values (saved choices, else launcher.json defaults) go into the
    // environment without writing UserDefaults.
    func apply(persist: Bool = true) {
        if persist, !presets.isEmpty, !ignoreSaved { defaults.set(true, forKey: Self.chosenKey) }
        for s in settings {
            var v = values[s.env] ?? s.def
            if fixed.contains(s.env) { fputs("launcher: \(s.env) kept at \(v) (\(fromLaunch.contains(s.env) ? "launch environment" : "env file"))\n", stderr); continue }
            var sent = v
            if let from = dynamicFrom {   // Bowshot: the slider's last stop is the game's own size with Dynamic resolution on; the choice is kept as the slider's value, never as the toggle's
                let dynamic = (Double(values[Self.scaleEnv] ?? "") ?? 0) > from + 0.0005
                if s.env == Self.scaleEnv, dynamic { sent = String(format: "%.4f", from) }
                if s.env == Self.dynamicEnv { v = dynamic ? "1" : "0"; sent = v; if persist, !ignoreSaved { defaults.removeObject(forKey: "launcher." + s.env) } }
            }
            if persist, !(s.env == Self.dynamicEnv && dynamicFrom != nil) { store(s, v) }
            setenv(s.env, sent, 1)
            let tag = s.isDefault(v) ? "" : (persist ? " (changed)" : " (saved choice)")
            fputs("launcher: \(s.env)=\(sent)\(tag)\(sent != v ? " (slider \(v))" : "")\n", stderr)
        }
    }
    private func store(_ s: Setting, _ v: String) {
        if !ignoreSaved { if s.isDefault(v) { defaults.removeObject(forKey: "launcher." + s.env) } else { defaults.set(v, forKey: "launcher." + s.env) } }
    }

    // A choice made while the game runs (the iOS in-game menu, GameMenu.swift): saved as Play saves it, so the settings screen shows it at the next start, and put in the environment.
    // A value an env file or the launch fixed stays
    func choose(_ s: Setting, _ v: String) {
        guard !fixed.contains(s.env), s.accepts(v) else { return }
        values[s.env] = v; store(s, v); setenv(s.env, v, 1)
        fputs("launcher: \(s.env)=\(v) (in-game menu)\n", stderr)
    }
}
