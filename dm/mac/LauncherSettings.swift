// Launcher settings, validation and persistence. Shared by the iOS UI, the Mac app's settings window (dm/mac/Launcher.swift) and the native storage regression test.
import Foundation
import Combine

struct Setting: Decodable, Identifiable {
    let env, kind, label, note, def: String
    let section: String?   // heading on the settings screen; absent in older bundles
    let needs: String?     // "<VAR>=<value>": a sub-setting, drawn only while that setting has that value
    let enabled: String?   // "<VAR>=<value>": drawn always, greyed out until that setting has that value (its label says why)
    let group: String?     // "quality": a row the game's Quality slider sets (Bowshot); the Mac window draws these together on its Quality details page
    let level: String?     // "basic": shown first (on its section's page of the Mac window, above the section's other rows; a section with none is a page under the Advanced heading). The iPhone keeps one list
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
    enum CodingKeys: String, CodingKey { case env, kind, label, note, def = "default", section, needs, enabled, group, level, base, options, min, max, step, marks, on, off }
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
    let fixed: Set<String>      // set by an env file or by the launch environment: shown, not changed
    let fromFile: Set<String>   // of those, the ones an env file set (Bowshot: bowshot_build.sh's runtime.env); the Mac window does not draw them
    let fromLaunch: Set<String>   // of those, the ones the launch environment set (a front end's launch overrides, Xcode; DM_ENV_LAUNCH_KEYS from launcher.c or main.m)
    let ignoreSaved: Bool   // DM_SAVED_CHOICES=0: start from the defaults, and leave the saved choices as they are
    @Published var values: [String: String] = [:] { didSet { if let i = presetIndex { anchor = i } } }
    /// Bowshot: the last Quality stop the settings were exactly on. A row a stop sets is "changed" against it, so a row moved off a stop stays marked (the nearest stop would swap with it on a tie)
    private(set) var anchor: Int?

    private let defaults: UserDefaults

    init(_ settings: [Setting], presets: [Preset] = [], memoryGB: Double = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.presets = presets
        self.memoryGB = memoryGB
        let env = ProcessInfo.processInfo.environment
        fromLaunch = Set((env["DM_ENV_LAUNCH_KEYS"] ?? "").split(separator: " ").map(String.init))
        fromFile = Set((env["DM_ENV_FILE_KEYS"] ?? "").split(separator: " ").map(String.init))
        fixed = fromLaunch.union(fromFile)
        self.settings = settings
        ignoreSaved = env["DM_SAVED_CHOICES"] == "0"
        if ignoreSaved { fputs("launcher: saved choices ignored (DM_SAVED_CHOICES=0)\n", stderr) }
        if !ignoreSaved { Self.applyOneTimeResets(settings, defaults) }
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
        // Bowshot: a Mac that has never played with these settings starts on the stop its memory suits (8 GB: Low Memory), not on the game's default stop
        // A Mac whose player has saved any choice before the slider existed (a build without it) keeps those choices: only a first start of all picks the stop
        let savedBefore = settings.contains { defaults.object(forKey: "launcher." + $0.env) != nil }
        if !ignoreSaved, !presets.isEmpty, defaults.object(forKey: Self.chosenKey) == nil, !savedBefore, let i = recommendedPreset {
            choosePreset(i)
            fputs("launcher: quality stop \(presets[i].name) for a Mac with \(Int(memoryGB.rounded())) GB\n", stderr)
        }
        anchor = presetIndex ?? recommendedPreset
    }

    /// Bowshot: a setting whose saved choice is dropped once, when a player first starts a build that carries this reset generation: the next build's default takes over for everyone, and a
    /// choice made afterwards is saved as usual and kept by every later build. The generation is stored per setting (`reset.<env>`); raise it to reset the setting again.
    /// DM_PRESENT_UPSCALE (the final image's MetalFX, Upscaling): 1 = Off for everyone at the first start of 0.2.1 (it was on for players who had turned it on, and the picture got grain on hair)
    static let oneTimeResets: [String: Int] = ["DM_PRESENT_UPSCALE": 1]
    static func applyOneTimeResets(_ settings: [Setting], _ defaults: UserDefaults) {
        for (env, generation) in oneTimeResets.sorted(by: { $0.key < $1.key }) where settings.contains(where: { $0.env == env }) {
            let marker = "reset." + env
            guard ((defaults.object(forKey: marker) as? Int) ?? 0) < generation else { continue }
            if defaults.object(forKey: "launcher." + env) != nil {
                defaults.removeObject(forKey: "launcher." + env)
                fputs("launcher: saved choice \(env) dropped once (reset \(generation)): the default applies\n", stderr)
            }
            defaults.set(generation, forKey: marker)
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
    // Through the whole chain: a sub-setting of a hidden row is hidden too (Rumble strength, under Game rumble, with keyboard and mouse)
    func visible(_ s: Setting) -> Bool {
        guard holds(s.needs) else { return false }
        guard let n = s.needs, let eq = n.firstIndex(of: "="), let parent = settings.first(where: { $0.env == n[..<eq] }) else { return true }
        return visible(parent)
    }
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
    // The Mac window: a section's basic rows, then its others, in the list's order
    func sections(basic: Bool) -> [String] {
        settings.filter { $0.basic == basic }.reduce(into: []) { if !$0.contains($1.sectionTitle) { $0.append($1.sectionTitle) } }
    }
    // Bowshot: the Mac window leaves out a row the build fixed in its env file (it cannot be changed, so it only showed a greyed value) and the rows of no use here (Ocarina of Time has
    // one player: no pad to join). Their values still apply
    private static let hiddenOnMac: Set<String> = ["DM_PAD_PRESS_TO_JOIN"]
    func rows(in section: String, basic: Bool) -> [Setting] {
        rows(in: section).filter { $0.basic == basic && shownOnMac($0) && $0.group == nil && !(basic && presetKeys.contains($0.env)) }
    }
    private func shownOnMac(_ s: Setting) -> Bool { !fromFile.contains(s.env) && !Self.hiddenOnMac.contains(s.env) }
    /// Bowshot: the search field. The rows the Mac window shows (Basic and Advanced, the Quality ones too) whose label, note, section or options hold every word of the query
    func searchRows(_ query: String) -> [Setting] {
        settings.filter { s in
            visible(s) && shownOnMac(s) && SearchMatch.matches(query, in: [s.label, s.note, s.sectionTitle] + (s.options ?? []).compactMap { $0.count > 1 ? $0[1] : nil })
        }
    }
    // Bowshot: the settings the stops set. The basic ones (Frame rate) are drawn under the slider; the others, in list order, are its "Quality details" page
    var presetKeys: Set<String> { Set(presets.flatMap { $0.values.keys }) }
    var qualityBasicRows: [Setting] { settings.filter { $0.basic && presetKeys.contains($0.env) && visible($0) && shownOnMac($0) } }
    var qualityDetailRows: [Setting] { settings.filter { $0.group == "quality" && visible($0) && shownOnMac($0) } }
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
    /// The stop the settings are on, nil when they are on none (a custom mix, set on the Quality details page)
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
    /// Bowshot: the Quality slider sits on another stop than the tested one (this Mac's, else the one the game's defaults make), a stop the player chose: one change, whatever number of rows the stop sets.
    /// A Custom mix counts by its rows, which the rows' arrows show against the stop it rests on
    var qualityMoved: Bool {
        guard let a = anchor, presets.indices.contains(a) else { return false }
        return settings.contains { s in !fixed.contains(s.env) && (presets[a].values[s.env].map { !matches($0, tested(s)) } ?? false) }
    }
    var testedPresetName: String? {
        if let r = recommendedPreset { return presets[r].name }
        return presets.first { p in settings.allSatisfy { s in p.values[s.env].map { matches($0, s.def) } ?? true } }?.name
    }
    /// The slider back to the tested stop: every row a stop sets gets its tested value
    func resetQuality() {
        for s in settings where presetKeys.contains(s.env) && !fixed.contains(s.env) { values[s.env] = tested(s) }
    }
    // The tested default of a row on this Mac: the game's, or the value of the stop this Mac's memory starts on
    private func tested(_ s: Setting) -> String { recommendedPreset.flatMap { presets[$0].values[s.env] } ?? s.def }
    private func isTested(_ s: Setting) -> Bool { matches(values[s.env] ?? s.def, tested(s)) }
    var changed: Bool { settings.contains { !fixed.contains($0.env) && !isTested($0) } }

    // Bowshot: one row against what it should be. A row a Quality stop sets is compared with the stop the slider shows (a change from it is what makes the slider say Custom);
    // any other row, with the tested default of this Mac
    func baseline(_ s: Setting) -> String {
        if let a = anchor, presets.indices.contains(a), presetKeys.contains(s.env), let v = presets[a].values[s.env] { return v }
        return tested(s)
    }
    func isChanged(_ s: Setting) -> Bool { !fixed.contains(s.env) && !matches(values[s.env] ?? s.def, baseline(s)) }
    func resetRow(_ s: Setting) { guard !fixed.contains(s.env) else { return }; values[s.env] = baseline(s) }
    /// A value in the words of the window: a choice's label, On or Off, a range as its row shows it
    func valueText(_ s: Setting, _ v: String) -> String {
        switch s.kind {
        case "choice": return s.options?.first { $0[0] == v }?[1] ?? v
        case "range": return Double(v).map { rangeLabel(s, $0) } ?? v
        default: return v == s.onValue ? "On" : "Off"
        }
    }
    var changedCount: Int { settings.filter { !fixed.contains($0.env) && !isTested($0) && visible($0) }.count }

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
            if s.kind == "toggle", !holds(s.enabled) { v = s.offValue }   // greyed out, so it does nothing: Dynamic resolution below the game's own size is off
            if fixed.contains(s.env) { fputs("launcher: \(s.env) kept at \(v) (\(fromLaunch.contains(s.env) ? "launch environment" : "env file"))\n", stderr); continue }
            if persist { store(s, v) }
            setenv(s.env, v, 1)
            let tag = s.isDefault(v) ? "" : (persist ? " (changed)" : " (saved choice)")
            fputs("launcher: \(s.env)=\(v)\(tag)\n", stderr)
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
