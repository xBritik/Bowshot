// SPDX-License-Identifier: MIT
import AppKit
import IOKit.ps
import SwiftUI

// The four screens of the builder, in order: the tools it needs, the game folder, the build, the finished app
enum Step: Int, CaseIterable {
    case setup, game, build, done
    var title: String { ["Your Mac", "Game", "Build", "Done"][rawValue] }
}

// What the setup screen lists: Xcode, the Metal Toolchain, and the three small build tools together
enum Requirement: String, CaseIterable { case memory, xcode, metal, tools }

struct RequirementRow {
    var ok: Bool
    var title: String
    var detail: String
    var button: String?
    var enabled: Bool
}

// One line of the forecast the Game screen shows (scripts/bowshot_forecast.py): state is new, reuse, redo or check
struct ForecastRow: Identifiable {
    let id: String
    let state: String
    let title: String
    let detail: String
}

// One step of the build as the engine reports it: running, then reused (its inputs were as at the last build), rebuilt, or failed
enum StageState { case running, reused, rebuilt, failed }

struct StageRow: Identifiable {
    let id: Int
    var name: String
    var state: StageState
    var seconds = 0
    var summary = ""
}

final class BuilderModel: ObservableObject {
    // MARK: Screens
    @Published var step: Step = .setup

    // MARK: Setup (scripts/bowshot_setup.sh)
    @Published var checked = false                       // the first check of the Mac has answered
    @Published var setupStates: [String: [String]] = [:]  // id -> [state, detail]
    @Published var setupBusy: String?                    // the title of the setup step that runs, nil when none
    @Published var setupFailed: String?                  // the id of the install ("tools", "metal") that ended with an error, until the next try or until the check finds nothing missing
    var setupProcess: Process?

    // MARK: Game folder
    @Published var folder = "" { didSet { if folder != oldValue { forecast = []; forecastTime = nil; forecastText = ""; refreshForecast(); refreshDisk() } } }
    @Published var forecastTime: String?                 // "This build takes about ...", from the forecast

    // MARK: Power and disk (read from the system; none of it asks the player for a permission)
    static let neededBytes: Int64 = 60_000_000_000       // the free space a build is told to ask for, on the Game screen
    @Published var onBattery = false                     // the Mac runs on its battery: a build of hours should not
    @Published var diskFree: Int64?                      // free space on the game folder's disk, counting what macOS can free by itself
    @Published var diskName = ""
    var diskLow: Bool { diskFree.map { $0 < Self.neededBytes } ?? false }
    var diskFreeText: String { diskFree.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "" }

    static func isOnBattery() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let kind = IOPSGetProvidingPowerSourceType(info) else { return false }
        return (kind.takeUnretainedValue() as NSString).isEqual(to: kIOPSBatteryPowerValue)
    }

    func refreshPower() { let now = Self.isOnBattery(); if now != onBattery { onBattery = now } }

    func refreshDisk() {
        guard !folder.isEmpty, let v = try? URL(fileURLWithPath: folder).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeNameKey]) else { diskFree = nil; diskName = ""; return }
        let free = v.volumeAvailableCapacityForImportantUsage
        if free != diskFree { diskFree = free }
        diskName = v.volumeName ?? ""
    }
    @Published var forecast: [ForecastRow] = []          // what the next build reuses and makes again, read from the folder before it starts
    var forecastFolder = ""                              // the folder the forecast in flight was asked for

    // MARK: Updates
    @Published var update: UpdateCheck.Release?          // a Bowshot newer than this one, from the update check (the banner over the screens)

    @Published var updater: UpdaterModel?                // the update window (a sheet) while the player is updating
    /// Opens the update window for a release; only when no build runs (the new Bowshot would have to wait for it) and the release has a zip to install
    func beginUpdate(_ release: UpdateCheck.Release) { if !busy, release.zip != nil, release.sums != nil { updater = UpdaterModel(release: release) } }
    /// After the update: the sheet goes first (a terminate request is not answered while a sheet is open), then this copy quits
    func quitForUpdate() { updater = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) } }
    var canUpdate: Bool { !busy && update?.zip != nil && update?.sums != nil }

    // The automatic check, at most once a day (UpdateCheck.automaticCheck); the menu's "Check for Updates…" asks at once and answers in an alert
    func checkForUpdates() {
        UpdateCheck.automaticCheck(current: UpdateCheck.runningVersion) { [weak self] outcome in
            if case .newer(let release) = outcome { self?.update = release }
        }
    }

    // MARK: Build
    @Published var building = false
    @Published var failed = false
    @Published var failure = ""
    @Published var stageTitle = "Starting…"              // "Mac shaders"
    @Published var stageIndex = ""                       // "Step 3 of 8"
    @Published var stageDetail = ""                      // "1,203/19,592 shaders · about 11 min left"
    @Published var fraction: Double = 0                  // the whole build, 0 to 1
    @Published var elapsed: TimeInterval = 0
    @Published var finishedIn: TimeInterval = 0
    @Published var stages: [StageRow] = []               // every step the engine ran or reused, in order
    @Published var notices: [String] = []                // why a long step is made again (the engine's shaders_stale event)
    @Published var freed = ""                            // "13.7 GB of build files", from bowshot_build.sh's FREED: line, from bowshot_build.sh's FREED: line
    @Published var cacheBytes: Int64 = 0                 // what the build's caches take, for the Done screen's button (scripts/free_build_caches.py); 0: nothing to free
    @Published var cachesFreed: Int64 = 0                // what that button freed
    @Published var freeingCaches = false
    @Published var stopping = false                      // Stop Build was confirmed and the build's processes are being ended
    @Published var reportCopied = false                  // the failure report is on the clipboard (the button says so for a few seconds)
    let log = NSTextStorage()                            // shared by the log views of the setup and build screens
    var stageEta: Double?                                // the running step's own estimate, in seconds (the engine's eta)
    @Published var totalLeft = ""                        // "about 52 min left", the whole build (BuildEstimate)
    var forecastText = ""                                // the forecast as printed: its plan| lines start the estimate
    var estimate = BuildEstimate()
    var stageStart = Date()                              // the running stage's start (stepStart restarts at each of its sub-steps)
    var awake: NSObjectProtocol?                         // while a build runs, the Mac does not go to sleep on its own

    var process: Process?
    var output: URL?
    var ticker: Timer?
    var buildStart = Date()
    var stepStart = Date()
    var lastBeat = Date()
    var pending = ""                                     // the end of the output that has no newline yet
    var sawError = false
    var lastWarning: NSRange?
    var readyNext = false
    var readyPath: String?   // the app bowshot_build.sh's READY: line names: in Applications when the install worked
    var stage = (k: 0, n: 0, name: "", step: "")
    var firstStages = 0
    var appPart = false
    var inner = (k: 0, n: 0, name: "")
    var curFrac = 0.0
    var countText = ""

    init() {
        if let f = ProcessInfo.processInfo.environment["BOWSHOT_TEST_FOLDER"] { folder = f }   // interface test: a folder chosen at launch
    }

    var busy: Bool { process != nil || setupProcess != nil }

    // MARK: - Setup

    func setupScript() -> URL? {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("engine/scripts/bowshot_setup.sh"), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    func state(_ id: String) -> String { setupStates[id]?.first ?? "" }
    func detail(_ id: String) -> String { setupStates[id].flatMap { $0.count > 1 ? $0[1] : nil } ?? "" }
    var memoryOK: Bool { state("memory") != "low" }   // a status without a memory line (the test file) counts as fine
    var xcodeOK: Bool { state("xcode") == "ok" }
    var toolsMissing: [String] { ["uv", "zstd", "glslang"].filter { state($0) != "ok" } }
    var setupReady: Bool { !setupStates.isEmpty && memoryOK && xcodeOK && state("metal") == "ok" && toolsMissing.isEmpty }

    func row(_ r: Requirement) -> RequirementRow {
        switch r {
        case .memory:
            return RequirementRow(ok: memoryOK, title: "Memory", detail: memoryOK ? (detail("memory").isEmpty ? "Enough to build the game." : detail("memory")) : detail("memory"), button: nil, enabled: false)
        case .xcode:
            let s = state("xcode")
            let button = s == "manual" ? "Open App Store" : s == "select" ? "Select Xcode…" : s == "firstlaunch" ? "Open Xcode" : nil
            return RequirementRow(ok: xcodeOK, title: "Xcode", detail: xcodeOK ? detail("xcode") : detail("xcode"), button: xcodeOK ? nil : button, enabled: setupBusy == nil)
        case .metal:
            let ok = state("metal") == "ok"
            return RequirementRow(ok: ok, title: "Metal Toolchain", detail: ok ? "Installed" : "A download of a few GB.", button: ok ? nil : "Install", enabled: xcodeOK && setupBusy == nil)
        case .tools:
            let miss = toolsMissing
            let failed = setupFailed == "tools" && !miss.isEmpty ? " The last try failed: see the log." : ""
            return RequirementRow(ok: miss.isEmpty, title: "Build tools", detail: miss.isEmpty ? "Installed" : "Missing: \(miss.joined(separator: ", ")).\(failed)", button: miss.isEmpty ? nil : "Install", enabled: xcodeOK && setupBusy == nil)
        }
    }

    func refreshSetup() {
        guard setupProcess == nil, process == nil, let script = setupScript() else { return }
        DispatchQueue.global().async { [weak self] in
            let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/bash"); task.arguments = [script.path, "--status"]
            let pipe = Pipe(); task.standardOutput = pipe; task.standardError = FileHandle.nullDevice; task.standardInput = FileHandle.nullDevice
            guard (try? task.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile(); task.waitUntilExit()
            let out = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { self?.applySetup(out) }
        }
    }

    func applySetup(_ output: String) {
        var states: [String: [String]] = [:]
        for line in output.components(separatedBy: "\n") {
            let p = line.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            if p.count == 3 { states[p[0]] = [p[1], p[2]] }
        }
        setupStates = states
        let first = !checked
        checked = true
        if first && setupReady && step == .setup { step = .game }   // nothing to install: the first screen is skipped
    }

    func perform(_ r: Requirement) {
        switch r {
        case .memory: break   // nothing to do: the Mac either has the memory or cannot build the game
        case .xcode:
            switch state("xcode") {
            case "manual": if let url = URL(string: "https://apps.apple.com/app/xcode/id497799835") { NSWorkspace.shared.open(url) }
            case "firstlaunch":
                let apps = ((try? FileManager.default.contentsOfDirectory(atPath: "/Applications")) ?? []).filter { $0.hasPrefix("Xcode") && $0.hasSuffix(".app") }.sorted()
                if let app = apps.last { NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/" + app)) }
            case "select": runSetup(["--select-xcode"], title: "Selecting Xcode…")
            default: break
            }
        case .metal: runSetup(["--install", "metal"], title: "Downloading the Metal Toolchain…")
        case .tools: runSetup(["--install", "tools"], title: "Installing the build tools…")
        }
    }

    // One setup step: the script's output goes to the log, and the Mac is checked again when it ends
    func runSetup(_ args: [String], title: String) {
        guard setupProcess == nil, process == nil, let script = setupScript() else { return }
        let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/bash"); task.arguments = [script.path] + args
        let pipe = Pipe(); task.standardOutput = pipe; task.standardError = pipe; task.standardInput = FileHandle.nullDevice
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { handle.readabilityHandler = nil; return }
            let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\r", with: "\n")   // curl's progress bar redraws with \r
            DispatchQueue.main.async { self?.append(text) }
        }
        task.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setupFailed = finished.terminationStatus != 0 ? args.last : nil
                self.setupProcess = nil; self.setupBusy = nil; self.append("", flush: true)
                self.refreshSetup()
            }
        }
        appendLine("— \(title)")
        do { try task.run(); setupProcess = task; setupBusy = title }
        catch { appendLine("ERROR: Could not start the setup: \(error.localizedDescription)") }
    }

    // MARK: - Game folder

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false
        panel.canCreateDirectories = false; panel.allowsMultipleSelection = false
        panel.message = "Choose your own dump folder, outside any Git repository."
        if panel.runModal() == .OK, let url = panel.url { folder = url.path }
    }

    // A dropped folder is the game folder; a dropped file stands for the folder it is in
    func drop(_ url: URL) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return }
        folder = isDir.boolValue ? url.path : url.deletingLastPathComponent().path
    }

    // Why the chosen folder cannot be built, nil when it can: the checks bowshot_build.sh makes first (it exists, it is outside any Git repository and outside the
    // builder), and that it holds a game: a .nup, NSP / XCI files (.nsp .nsz .xci .xcz) or a dump (base/). The script still checks the game and its update itself
    var folderProblem: String? {
        let path = folder
        let fm = FileManager.default; var isDir: ObjCBool = false
        guard !path.isEmpty else { return "Choose a folder containing your own game." }
        guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return "That folder no longer exists. Choose your game folder again." }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        var dir = url
        while true {
            if fm.fileExists(atPath: dir.appendingPathComponent(".git").path) { return "Choose a game folder outside a Git repository. Private game outputs must stay separate from source." }
            let up = dir.deletingLastPathComponent(); if up.path == dir.path { break }; dir = up
        }
        if let res = Bundle.main.resourceURL?.resolvingSymlinksInPath().path, url.path == res || url.path.hasPrefix(res + "/") { return "Keep game files outside the builder." }
        let names = (try? fm.contentsOfDirectory(atPath: url.path)) ?? []
        let game = names.contains { n in
            let e = (n as NSString).pathExtension.lowercased()
            return !n.hasPrefix("._") && ["nup", "nsp", "nsz", "xci", "xcz"].contains(e)
        }
        var baseDir: ObjCBool = false
        if !game && !(fm.fileExists(atPath: url.appendingPathComponent("base").path, isDirectory: &baseDir) && baseDir.boolValue) {
            return "No game found in that folder: it needs your game's .nup file, its NSP files (base game and update v131072), or a dump folder."
        }
        return nil
    }

    var gameFiles: String {   // what the folder holds, for the game screen
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        let games = names.filter { !$0.hasPrefix("._") && ["nup", "nsp", "nsz", "xci", "xcz"].contains(($0 as NSString).pathExtension.lowercased()) }
        if games.count == 1 { return games[0] }
        if games.count > 1 { return "\(games.count) game files" }
        return "A game dump (base folder)"
    }

    // MARK: - Keys

    // NSP / XCI packages are encrypted and need the player's own prod.keys; a .nup and a dump folder do not. The file is the one chosen (remembered), else one in the
    // game folder or in ~/.switch, as bowshot_build.sh looks for it
    @Published var chosenKeys = UserDefaults.standard.string(forKey: "prodKeys") ?? "" { didSet { UserDefaults.standard.set(chosenKeys, forKey: "prodKeys") } }

    var needsKeys: Bool {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        return names.contains { !$0.hasPrefix("._") && ["nsp", "nsz", "xci", "xcz"].contains(($0 as NSString).pathExtension.lowercased()) }
    }

    var keysFile: String? {
        [chosenKeys, folder + "/prod.keys", NSHomeDirectory() + "/.switch/prod.keys"].first { !$0.isEmpty && FileManager.default.fileExists(atPath: $0) }
    }

    var keysMissing: Bool { needsKeys && keysFile == nil }

    func chooseKeys() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false; panel.canChooseFiles = true; panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true   // ~/.switch is hidden
        panel.message = "Choose your own prod.keys, dumped from your console."
        if panel.runModal() == .OK, let url = panel.url { chosenKeys = url.path }
    }

    // MARK: - Forecast

    // The forecast of the chosen folder (bowshot_build.sh --forecast: one line <id>|<state>|<title>|<text> each). It reads file names and never starts the engine,
    // so it answers at once; an answer for a folder that is no longer the chosen one is dropped
    func refreshForecast() {
        guard process == nil, folderProblem == nil, let resources = Bundle.main.resourceURL else { return }
        let script = resources.appendingPathComponent("engine/scripts/bowshot_build.sh")
        guard FileManager.default.fileExists(atPath: script.path) else { return }
        let asked = folder; forecastFolder = asked
        DispatchQueue.global().async { [weak self] in
            let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/bash"); task.arguments = [script.path, "--forecast", asked]
            let pipe = Pipe(); task.standardOutput = pipe; task.standardError = FileHandle.nullDevice; task.standardInput = FileHandle.nullDevice
            guard (try? task.run()) != nil else { return }
            let data = pipe.fileHandleForReading.readDataToEndOfFile(); task.waitUntilExit()
            let out = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { if self?.folder == asked { self?.applyForecast(out) } }
        }
    }

    func applyForecast(_ output: String) {
        let rows = output.components(separatedBy: "\n").compactMap { l -> ForecastRow? in
            let p = l.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            return p.count == 4 ? ForecastRow(id: p[0], state: p[1], title: p[2], detail: p[3]) : nil
        }
        forecastTime = rows.first { $0.id == "total" }?.detail   // the estimate of the whole build, shown beside the clock (not a row)
        forecast = rows.filter { $0.id != "total" && $0.id != "plan" }
        forecastText = output
    }

    // MARK: - Build caches

    // The caches that only make the next build faster (free_build_caches.py says which): measured when the Done screen shows, deleted only by its button
    func measureCaches() { runFreeCaches(delete: false) }
    func deleteCaches() { freeingCaches = true; runFreeCaches(delete: true) }

    private func runFreeCaches(delete: Bool) {
        guard process == nil, let build = output?.appendingPathComponent("build"), let resources = Bundle.main.resourceURL else { freeingCaches = false; return }
        let script = resources.appendingPathComponent("engine/scripts/free_build_caches.py")
        DispatchQueue.global().async { [weak self] in
            let task = Process(); task.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            task.arguments = ["-B", script.path, build.path] + (delete ? [] : ["--dry-run"])   // -B: no __pycache__ in the signed app
            let pipe = Pipe(); task.standardOutput = pipe; task.standardError = FileHandle.nullDevice; task.standardInput = FileHandle.nullDevice
            var bytes: Int64 = 0
            if (try? task.run()) != nil {
                let words = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(whereSeparator: \.isWhitespace)
                task.waitUntilExit()
                if words.count >= 2, words[0] == "freed" { bytes = Int64(words[1]) ?? 0 }
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                if delete { self.freeingCaches = false; self.cachesFreed = bytes; self.measureCaches() } else { self.cacheBytes = bytes }
            }
        }
    }

    // MARK: - Log

    // The log, line by line: bowshot_build.sh's blocking errors (ERROR: ) in red, the engine's warnings ([RED] ) in orange, the finished app (READY: and the line
    // after it) in green, everything else in the text colour
    func append(_ text: String, flush: Bool = false) {
        pending += text
        var lines = pending.components(separatedBy: "\n")
        let tail = lines.removeLast()
        for line in lines { appendLine(line) }
        if flush { if !tail.isEmpty { appendLine(tail) }; pending = "" } else { pending = tail }
    }

    func appendLine(_ line: String) {
        if line.hasPrefix("{"), let data = line.data(using: .utf8), let e = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], e["ev"] != nil { handleEvent(e); return }
        let color: NSColor
        if line.hasPrefix("ERROR: ") { color = .systemRed; sawError = true; if failure.isEmpty { failure = String(line.dropFirst(7)) } }
        else if line.hasPrefix("READY: ") || readyNext { color = .systemGreen }
        else if line.hasPrefix("[RED] ") { color = .systemOrange }
        else { color = .textColor }
        if line.hasPrefix("FREED: ") { freed = String(line.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
        readyNext = line.hasPrefix("READY: ")
        if readyNext { readyPath = String(line.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
        lastBeat = Date()
        let start = log.length
        log.append(NSAttributedString(string: line + "\n", attributes: [.foregroundColor: color, .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)]))
        if line.hasPrefix("[RED] ") { lastWarning = NSRange(location: start, length: (line as NSString).length) }
    }

    // MARK: - Progress

    func clock(_ seconds: Double) -> String {
        let t = Int(seconds), h = t / 3600, m = t % 3600 / 60, s = t % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    // About how long is left, from the engine's estimate in seconds
    func left(_ eta: Double, about: Bool = true) -> String {
        if eta < 60 { return "less than a minute left" }
        let m = Int((eta / 60).rounded())
        return (about ? "about " : "") + (m < 60 ? "\(m) min left" : "\(m / 60) h \(String(format: "%02d", m % 60)) min left")
    }

    func newStep() { stepStart = Date(); lastBeat = stepStart; curFrac = 0; countText = ""; stageEta = nil }

    // MARK: Dock: a bar on the app's icon while a build runs, and a badge and one bounce when it ends. None of it needs a permission (a notification would)
    func updateDock() {
        let tile = NSApp.dockTile
        if building {
            if !(tile.contentView is DockProgress) { tile.contentView = DockProgress(frame: NSRect(x: 0, y: 0, width: 128, height: 128)) }
            (tile.contentView as? DockProgress)?.fraction = fraction
            tile.badgeLabel = nil
        } else {
            tile.contentView = nil
        }
        tile.display()
    }

    func endDock(_ badge: String) {
        building = false; updateDock()
        NSApp.dockTile.badgeLabel = badge
        if !NSApp.isActive { NSApp.requestUserAttention(.criticalRequest) }   // the icon bounces until the player comes back
    }

    func clearDockBadge() { if !building { NSApp.dockTile.badgeLabel = nil } }

    // The whole build's progress: the stages done, plus the share of the current one (the game app is the last stage, made of the engine's own stages)
    func updateFraction() {
        guard stage.n > 0 else { fraction = 0; return }
        var sub = curFrac
        if appPart { sub = inner.n > 0 ? (Double(inner.k - 1) + curFrac) / Double(inner.n) : 0 }
        fraction = min((Double(stage.k - 1) + sub) / Double(stage.n), 0.999)
        updateDock()
    }

    func updateTotalLeft() {
        totalLeft = estimate.remaining(stepElapsed: Date().timeIntervalSince(stageStart), eta: stageEta).map { left($0) } ?? ""
    }

    func showStage() {
        updateTotalLeft()
        stageTitle = stage.name
        stageIndex = "Step \(stage.k) of \(stage.n)"
        let step = stage.step
        stageDetail = [step, countText].filter { !$0.isEmpty }.joined(separator: " · ")
        updateFraction()
    }

    // The engine's progress (build_ipa_from_nsp.py --progress json): stage, step, progress and stage_end move the bar and the step line; say is a message for the log
    func handleEvent(_ e: [String: Any]) {
        let ev = e["ev"] as? String ?? ""
        switch ev {
        case "bowshot_part":   // the second part: one step of its own, after the first part's stages
            appPart = true; newStep()
            stage = (firstStages + 1, firstStages + 1, e["name"] as? String ?? "Game app", "preparing")
            inner = (0, 0, "")
            showStage()
            appendLine("[\(stage.k)/\(stage.n)] \(stage.name) …")
        case "stage":
            let k = e["k"] as? Int ?? 0, n = e["n"] as? Int ?? 0, name = e["name"] as? String ?? "", step = e["step"] as? String ?? ""
            newStep()
            stages.append(StageRow(id: stages.count, name: name, state: .running))
            estimate.start(part: appPart ? 2 : 1, name: name); stageStart = Date()
            if appPart {
                inner = (k, n, name); stage.step = step.isEmpty ? name : "\(name) · \(step)"
                showStage()
                appendLine("[\(stage.k)/\(stage.n)] \(stage.name) · \(stage.step) …")
            } else {
                firstStages = n
                stage = (k, n + 1, name, step)   // + 1: the second part, still to come
                showStage()
                appendLine("[\(stage.k)/\(stage.n)] \(stage.name)" + (stage.step.isEmpty ? "" : " · \(stage.step)") + " …")
            }
        case "step":
            let step = e["step"] as? String ?? ""
            newStep()
            stage.step = appPart ? (step.isEmpty ? inner.name : "\(inner.name) · \(step)") : step
            showStage()
            appendLine("[\(stage.k)/\(stage.n)] \(stage.name) · \(stage.step) …")
        case "progress":
            curFrac = e["frac"] as? Double ?? curFrac
            var parts: [String] = []
            if let d = e["done"] as? Double, let t = e["total"] as? Double, t > 0, (e["unit"] as? String ?? "") != "" {   // the count: "4,887/8,345 lines"
                let nf = NumberFormatter(); nf.numberStyle = .decimal
                parts.append("\(nf.string(from: NSNumber(value: Int(d))) ?? "")/\(nf.string(from: NSNumber(value: Int(t))) ?? "") \(e["unit"] as? String ?? "")")
            }
            if let note = e["note"] as? String, !note.isEmpty { parts.append(note) }
            if let eta = e["eta"] as? Double { parts.append(left(eta)); stageEta = eta }
            countText = parts.joined(separator: " · ")
            showStage()
        case "stage_end":
            let ok = e["ok"] as? Bool ?? true, warn = e["warn"] as? Bool ?? false
            let sec = Int(e["elapsed"] as? Double ?? 0), summary = e["summary"] as? String ?? ""
            let mark = warn ? "⚠" : ok ? "✓" : "✗", time = "\(sec / 60):\(String(format: "%02d", sec % 60))"
            curFrac = 1
            estimate.finish(seconds: e["elapsed"] as? Double ?? 0); stageEta = nil; updateTotalLeft()
            if let i = stages.indices.last, stages[i].state == .running {   // a step that says "reused" (inputs unchanged) or "kept" was not made again
                let text = summary.lowercased()
                stages[i].state = !ok ? .failed : (text.contains("reused") || text.contains("kept")) ? .reused : .rebuilt
                stages[i].seconds = sec; stages[i].summary = summary
            }
            if appPart {
                updateFraction()
                appendLine("\(mark) [\(stage.k)/\(stage.n)] \(stage.name) · \(inner.name) (\(time))" + (summary.isEmpty ? "" : ": \(summary)"))
            } else {
                updateFraction()
                appendLine("\(mark) [\(stage.k)/\(stage.n)] \(stage.name) (\(time))" + (summary.isEmpty ? "" : ": \(summary)"))
            }
        case "say":
            for l in (e["msg"] as? String ?? "").components(separatedBy: "\n") { appendLine(l) }
        case "game":
            appendLine("Game: \(e["name"] as? String ?? "?") \(e["version"] as? String ?? "")")
        case "shaders_stale":   // the engine's reason for compiling the cached shaders again: the translation chain changed, or the game profile's shader inputs
            let n = e["count"] as? Int ?? 0, nf = NumberFormatter(); nf.numberStyle = .decimal
            let why = (e["reason"] as? String) == "chain" ? "the translation chain changed (\(e["old"] as? String ?? "?") to \(e["new"] as? String ?? "?"))" : "the game profile's shader inputs changed"
            notices.append("The shaders are compiled again: \(why). About \(nf.string(from: NSNumber(value: n)) ?? "\(n)") libraries; later builds reuse them.")
        default: break
        }
    }

    // Every second while a build runs: the elapsed time moves, and a step that has logged nothing for a minute says it is still running
    func tick() {
        guard process != nil else { return }
        elapsed = Date().timeIntervalSince(buildStart)
        updateTotalLeft()
        refreshPower()
        if stage.k > 0, Date().timeIntervalSince(lastBeat) >= 60 {
            appendLine("  … \(stage.name) still running, \(clock(Date().timeIntervalSince(stepStart))) in this step" + (countText.isEmpty ? "" : " (\(countText))"))
        }
    }

    func playDone() {
        let url = Bundle.main.resourceURL?.appendingPathComponent("BuildDone.mp3")
        let sound = url.flatMap { FileManager.default.fileExists(atPath: $0.path) ? NSSound(contentsOf: $0, byReference: true) : nil } ?? NSSound(named: "Glass")
        sound?.play()
    }

    // MARK: - Build

    var appURL: URL? { readyPath.map { URL(fileURLWithPath: $0) } ?? output?.appendingPathComponent("Ocarina of Time.app") }
    // MARK: Applications
    // Is the game in Applications the one this build made? Compared by content (the files of Contents/MacOS), so an older build, another title or a half-copied app is "different"
    enum InstallState { case unknown, current, different, absent }
    @Published var installState = InstallState.unknown
    @Published var installNote = ""      // why the last replace did not work: the install script's NOTE line
    @Published var installing = false
    static let installedApp = URL(fileURLWithPath: ProcessInfo.processInfo.environment["BOWSHOT_INSTALL_DIR"] ?? "/Applications").appendingPathComponent("Ocarina of Time.app")   // BOWSHOT_INSTALL_DIR is for tests, as in bowshot_install.sh
    var builtApp: URL? { output?.appendingPathComponent("Ocarina of Time.app") }   // the one this build made: Open Game opens it, whatever Applications holds
    var builtFolderText: String { (output.map { $0.path } ?? "the Bowshot-build folder" as String).replacingOccurrences(of: NSHomeDirectory(), with: "~") }

    var doneSubtitle: String {
        switch installState {
        case .current: return "Ocarina of Time.app is in your Applications folder."
        case .different: return "Applications has another copy. This build is in \(builtFolderText)."
        case .absent, .unknown: return "Ocarina of Time.app is in Bowshot-build, in your game folder."
        }
    }

    private func macOSFiles(_ app: URL) -> [String]? {
        guard FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/Info.plist").path),
              let names = try? FileManager.default.contentsOfDirectory(atPath: app.appendingPathComponent("Contents/MacOS").path), !names.isEmpty else { return nil }
        return names.sorted()
    }

    func checkInstall() {
        guard let built = builtApp, let files = macOSFiles(built) else { installState = .unknown; return }
        let inst = Self.installedApp
        guard FileManager.default.fileExists(atPath: inst.path) else { installState = .absent; return }
        let same = macOSFiles(inst) == files && files.allSatisfy {
            FileManager.default.contentsEqual(atPath: built.appendingPathComponent("Contents/MacOS/\($0)").path, andPath: inst.appendingPathComponent("Contents/MacOS/\($0)").path)
        }
        installState = same ? .current : .different
    }

    // Put the built app into Applications again (scripts/bowshot_install.sh replaces an app of the same title that is not running); when it cannot, the note says why
    func replaceInApplications() {
        guard !installing, let built = builtApp, let script = Bundle.main.resourceURL?.appendingPathComponent("engine/scripts/bowshot_install.sh"), FileManager.default.fileExists(atPath: script.path) else { return }
        installing = true; installNote = ""
        DispatchQueue.global().async {
            let task = Process(); task.executableURL = URL(fileURLWithPath: "/bin/bash"); task.arguments = [script.path, built.path]
            let pipe = Pipe(); task.standardOutput = pipe; task.standardError = pipe
            var text = ""
            do { try task.run(); text = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""; task.waitUntilExit() } catch { text = "NOTE: The install could not start." }
            let note = text.components(separatedBy: "\n").last { $0.hasPrefix("NOTE: ") }.map { String($0.dropFirst(6)) } ?? ""
            DispatchQueue.main.async {
                self.installing = false; self.checkInstall()
                self.installNote = self.installState == .current ? "" : (note.isEmpty ? "Applications still has the other copy." : note)
            }
        }
    }

    func startBuild() {
        guard process == nil, setupProcess == nil, setupReady, folderProblem == nil, !keysMissing else { return }
        guard let resources = Bundle.main.resourceURL else { fail("The app resources are missing."); return }
        let test = ProcessInfo.processInfo.environment["BOWSHOT_BUILD_SCRIPT"]   // interface test: a script that plays the engine's events
        let script = test.map { URL(fileURLWithPath: $0) } ?? resources.appendingPathComponent("engine/scripts/bowshot_build.sh")
        guard FileManager.default.fileExists(atPath: script.path) else { fail("Builder files are missing; use a complete release archive."); return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = [script.path, "--build", folder]
        var env = ProcessInfo.processInfo.environment; env["BOWSHOT_PROGRESS"] = "json"; if needsKeys, let k = keysFile { env["BOWSHOT_KEYS"] = k }; task.environment = env   // the engine's progress as events for the bar
        let pipe = Pipe()
        task.standardOutput = pipe; task.standardError = pipe
        task.standardInput = FileHandle.nullDevice
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { handle.readabilityHandler = nil; return }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { self?.append(text) }
        }
        task.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async { self?.buildEnded(status: finished.terminationStatus) }
        }
        output = URL(fileURLWithPath: folder).appendingPathComponent("Bowshot-build")
        log.setAttributedString(NSAttributedString()); pending = ""; lastWarning = nil; sawError = false; readyNext = false; readyPath = nil
        stage = (0, 0, "", ""); firstStages = 0; appPart = false; inner = (0, 0, ""); curFrac = 0; countText = ""
        stages = []; notices = []; freed = ""; cacheBytes = 0; cachesFreed = 0
        stageTitle = "Starting…"; stageIndex = ""; stageDetail = ""; fraction = 0; elapsed = 0; failed = false; failure = ""
        buildStart = Date(); lastBeat = buildStart; stepStart = buildStart; stageStart = buildStart
        estimate = BuildEstimate(forecast: forecastText); stageEta = nil; totalLeft = ""
        do {
            try task.run(); process = task; building = true; stopping = false; step = .build
            awake = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Building the game")   // no idle sleep (the screen can still turn off), no App Nap
            refreshPower(); updateDock()
            ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        } catch { fail("Could not start the builder: \(error.localizedDescription)") }
    }

    var reusedCount: Int { stages.filter { $0.state == .reused }.count }
    var rebuiltCount: Int { stages.filter { $0.state == .rebuilt }.count }

    func fail(_ message: String) { failed = true; failure = message; step = .build }

    // Stopping a build: the script and everything it started (the engine, the shader compilers) get SIGTERM, children first, and SIGKILL if they are still there after the wait
    var cancelled = false
    private func descendants(of root: pid_t) -> [pid_t] {
        let ps = Process(); ps.executableURL = URL(fileURLWithPath: "/bin/ps"); ps.arguments = ["-axo", "pid=,ppid="]
        let pipe = Pipe(); ps.standardOutput = pipe
        guard (try? ps.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); ps.waitUntilExit()
        var children: [pid_t: [pid_t]] = [:]
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            let f = line.split(separator: " ").compactMap { pid_t($0) }
            if f.count == 2 { children[f[1], default: []].append(f[0]) }
        }
        var found: [pid_t] = [], queue = [root]
        while let next = queue.popLast() { for c in children[next] ?? [] { found.append(c); queue.append(c) } }
        return found
    }
    /// Stops the running build and waits (at most 8 s) until it is gone. What the finished steps made is kept: the next build resumes from there
    func stopBuild() {
        guard let task = process else { return }
        cancelled = true
        terminateTree(of: task.processIdentifier)
    }

    /// The Stop Build button: the same, off the main thread so the window keeps answering during the wait; buildEnded runs when the script exits
    func stopBuildFromButton() {
        guard let task = process, !stopping else { return }
        cancelled = true; stopping = true
        let pid = task.processIdentifier
        DispatchQueue.global().async { [weak self] in self?.terminateTree(of: pid) }
    }

    private func terminateTree(of root: pid_t) {
        let pids = descendants(of: root) + [root]
        for pid in pids.reversed() { kill(pid, SIGTERM) }
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline && pids.contains(where: { kill($0, 0) == 0 }) { usleep(100_000) }
        for pid in pids where kill(pid, 0) == 0 { kill(pid, SIGKILL) }
    }

    func buildEnded(status: Int32) {
        process = nil; building = false; stopping = false
        if let a = awake { ProcessInfo.processInfo.endActivity(a); awake = nil }
        updateDock()
        ticker?.invalidate(); ticker = nil
        append("", flush: true)
        elapsed = Date().timeIntervalSince(buildStart)
        if cancelled {   // stopped by the player: not a failure, back to the Game screen
            cancelled = false; failed = false; failure = ""
            appendLine("Build stopped. The steps that were finished are kept.")
            step = .game
            return
        }
        if status == 0 {
            if appPart {
                let sec = Int(Date().timeIntervalSince(stepStart))
                appendLine("✓ [\(stage.k)/\(stage.n)] \(stage.name) (\(sec / 60):\(String(format: "%02d", sec % 60)))")
            }
            fraction = 1; finishedIn = elapsed
            step = .done
            playDone()
            endDock("Done")
        } else {
            failed = true
            endDock("!")
            if let i = stages.indices.last, stages[i].state == .running { stages[i].state = .failed }
            if let r = lastWarning, NSMaxRange(r) <= log.length {   // the engine's reason, shown in red
                log.addAttribute(.foregroundColor, value: NSColor.systemRed, range: r)
                let reason = (log.string as NSString).substring(with: r).replacingOccurrences(of: "[RED] ", with: "")
                if failure.isEmpty || !sawError { failure = reason.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            if failure.isEmpty { failure = "The build stopped (exit \(status)) without a message. The full log is build.log in Bowshot-build." }
            if !sawError && lastWarning == nil { appendLine("ERROR: The build stopped (exit \(status)) without a message. The full log is build.log in Bowshot-build.") }
        }
    }

    // MARK: - After a failure

    /// A way forward for the failures that have one, read from the engine's message: nil for the others (the log and the report are then the way)
    var advice: (text: String, button: String, go: () -> Void)? {
        let t = failure.lowercased()
        if t.contains("xcode") || t.contains("metal toolchain") || t.contains("xcrun") {
            return ("The message names a build tool. Check that Xcode and the Metal Toolchain are installed and selected.", "Check Your Mac", { [weak self] in self?.failed = false; self?.failure = ""; self?.step = .setup; self?.refreshSetup() })
        }
        if t.contains("no space left") || t.contains("disk full") || t.contains("not enough space") || t.contains("free space") {
            return ("The message is about disk space. Free some space, or choose a game folder on a disk with more.", "Choose Another Folder", { [weak self] in self?.buildAgain(); self?.refreshDisk() })
        }
        return nil
    }

    private static func machineModel() -> String {
        var size = 0; sysctlbyname("hw.model", nil, &size, nil, 0)
        guard size > 0 else { return "unknown Mac" }
        var buf = [CChar](repeating: 0, count: size); sysctlbyname("hw.model", &buf, &size, nil, 0)
        return String(cString: buf)
    }

    /// What a bug report needs and nothing private: the versions, the Mac, the step, the message and the end of the log, with the home folder and the game folder named by a placeholder
    var report: String {
        func clean(_ s: String) -> String {
            var out = s
            if !folder.isEmpty { out = out.replacingOccurrences(of: folder, with: "<game folder>") }
            return out.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        }
        let version = (Bundle.main.object(forInfoDictionaryKey: "BowshotVersion") as? String) ?? "unknown"
        let gb = Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824).rounded())
        let tail = log.string.split(separator: "\n", omittingEmptySubsequences: true).suffix(30).map { clean(String($0)) }.joined(separator: "\n")
        return """
        Bowshot \(version)
        macOS \(ProcessInfo.processInfo.operatingSystemVersionString)
        Mac: \(Self.machineModel()), \(gb) GB memory, \(diskFreeText.isEmpty ? "free space unknown" : diskFreeText + " free")
        Step: \(stageIndex.isEmpty ? "before the first step" : stageIndex + ", " + stageTitle)
        Problem: \(clean(failure))

        Last lines of the log:
        \(tail)
        """
    }

    func copyReport() {
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(report, forType: .string)
        reportCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in self?.reportCopied = false }
    }

    /// Opens a new issue and leaves the report on the clipboard. Nothing is put in the address: the player reads the report and pastes it
    func reportOnGitHub() {
        copyReport()
        if let url = URL(string: "https://github.com/xBritik/Bowshot/issues/new") { NSWorkspace.shared.open(url) }
    }

    func showOutput() { if let url = output { NSWorkspace.shared.open(url) } }
    func showApp() { if let url = builtApp ?? appURL, FileManager.default.fileExists(atPath: url.path) { NSWorkspace.shared.activateFileViewerSelecting([url]) } else { showOutput() } }
    func openGame() { if let url = builtApp.flatMap({ FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }) ?? appURL { NSWorkspace.shared.open(url) } }   // the app this build made, even when Applications holds another
    func buildAgain() { failed = false; failure = ""; step = .game }
}

// The app's icon with a progress bar over its foot, drawn in the Dock tile while a build runs
final class DockProgress: NSView {
    var fraction: Double = 0 { didSet { needsDisplay = true } }
    override func draw(_ dirtyRect: NSRect) {
        NSApp.applicationIconImage.draw(in: bounds)
        let bar = NSRect(x: bounds.width * 0.1, y: bounds.height * 0.06, width: bounds.width * 0.8, height: bounds.height * 0.09)
        NSColor.black.withAlphaComponent(0.55).setFill()
        NSBezierPath(roundedRect: bar, xRadius: bar.height / 2, yRadius: bar.height / 2).fill()
        var done = bar; done.size.width = max(bar.height, bar.width * CGFloat(min(max(fraction, 0), 1)))
        NSColor.controlAccentColor.setFill()
        NSBezierPath(roundedRect: done, xRadius: done.height / 2, yRadius: done.height / 2).fill()
    }
}
