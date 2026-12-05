// Mac app launcher: the settings window shown before the game starts, in the launcher's own process (launcher.c calls dm_mac_launcher before it starts the host). Its settings come from the
// app's Resources/dm/launcher.json (dm/games/settings.py with SETTINGS_PLATFORM=mac); the model and the rows are the iOS launcher's (dm/ios/Sources/LauncherSettings.swift, LauncherRow.swift),
// and so is the store: launcher.<VAR> in the app's preferences, which LauncherModel reads on both windowed and no-window launches (docs/frontends.md, Saved choices). Basic settings (level basic) come
// first, the others under Advanced settings, each in the list's sections. Play puts the settings into this process's environment, which the host inherits; Quit and closing the window end the
// app without the game. Bowshot: there is no "Show this window at launch" checkbox, so the window is always shown (DM_LAUNCHER=0 or --no-launcher skip it, launcher.c then applies the saved choices). The window never takes focus by itself: an app
// opened in the background (open -g) keeps its window behind until the player switches to it
import AppKit
import AVFAudio
import CoreAudio
import QuartzCore
import SwiftUI

private func info(_ key: String) -> String? { Bundle.main.object(forInfoDictionaryKey: key) as? String }

/// The author's Ko-fi page (the README's): the link at the foot of the window and the support message
let supportPageURL = URL(string: "https://ko-fi.com/G8M72B0DPM")!

/// The host's comparison of the two saves (dm/host/save_sync.c). This launcher links save_sync.o but imports no C header (pack_app.py builds it with swiftc and no bridging
/// header), so the symbol is declared here.
@_silgen_name("save_sync_report")
private func save_sync_report(_ save: UnsafePointer<CChar>, _ title: UnsafePointer<CChar>, _ folder: UnsafePointer<CChar>?, _ waitMs: Int32,
                              _ out: UnsafeMutablePointer<CChar>, _ n: Int) -> Int32

/// Cloud saves before Play: this Mac's save against the cloud's (SaveSyncReport, shared with the iPhone launcher), and the question it needs, as alerts.
/// It runs with the window's Play and, with the window off, before dmMacLauncher returns; DM_LAUNCHER=0 asks nothing (the host takes the newer save).
enum SaveCheck {
    enum Outcome { case play(String?), retry, cancel }

    /// The folder as launcher.c will pass it (cloud_saves_folder): DM_SAVE_SYNC from the launch environment or an env file, else the window's choice; "" or "0" = off.
    static func effectiveFolder(defaults: UserDefaults = .standard) -> String {
        getenv("DM_SAVE_SYNC").map { String(cString: $0) } ?? (defaults.string(forKey: "cloudSaves.folder") ?? "")
    }

    /// Blocks while the cloud's file comes (SaveSyncReport.waitMs at most): call it off the main thread. nil: no report (sync is then left to the host as before)
    static func report(folder: String? = nil) -> SaveSyncReport? {
        // getenv, not ProcessInfo.environment: launcher.c sets DM_SAVE and applies the env files in this process before the window
        guard let save = getenv("DM_SAVE") else { fputs("launcher: save sync: no DM_SAVE\n", stderr); return nil }
        guard let id = info("DMTitleID"), !id.isEmpty else { fputs("launcher: save sync: no DMTitleID\n", stderr); return nil }
        let folder = folder ?? effectiveFolder()
        var buf = [CChar](repeating: 0, count: 1024)
        let r = (folder.isEmpty ? "0" : folder).withCString { save_sync_report(save, id, $0, SaveSyncReport.waitMs, &buf, buf.count) }
        let line = String(cString: buf)
        guard r == 0 else { fputs("launcher: save sync: no report on \(String(cString: save))\n", stderr); return nil }
        fputs("launcher: save sync: \(line)\n", stderr)
        return SaveSyncReport(line: line)
    }

    /// The question the report needs, as a modal alert; `cancel` names the way back ("Cancel" to the window, "Quit" without one)
    static func ask(_ r: SaveSyncReport?, cancel: String) -> Outcome {
        switch SaveSyncReport.step(r) {
        case .play(let choice): return .play(choice)
        case .choose:
            guard let r else { return .play(nil) }
            let a = NSAlert()
            a.messageText = SaveSyncReport.chooseTitle
            a.informativeText = r.chooseMessage(here: "Mac")
            a.alertStyle = .warning
            a.addButton(withTitle: r.localLabel(here: "Mac"))
            a.addButton(withTitle: r.cloudLabel)
            a.addButton(withTitle: cancel)
            a.buttons[0].keyEquivalent = ""   // no default: Return must not pick a save (the newer is not always the one to keep)
            a.buttons[2].keyEquivalent = "\u{1b}"
            switch a.runModal() {
            case .alertFirstButtonReturn: return .play(r.localChoice)
            case .alertSecondButtonReturn: return .play(r.cloudChoice)
            default: return .cancel
            }
        case .missing:
            guard let r else { return .play(nil) }
            let a = NSAlert()
            a.messageText = SaveSyncReport.missingTitle
            a.informativeText = r.missingMessage(here: "Mac")
            a.alertStyle = .warning
            a.addButton(withTitle: "Try Again")
            a.addButton(withTitle: "Play Without Sending")
            a.addButton(withTitle: r.sendLabel(here: "Mac"))
            a.addButton(withTitle: cancel)
            a.buttons[2].hasDestructiveAction = true
            a.buttons[3].keyEquivalent = "\u{1b}"
            switch a.runModal() {
            case .alertFirstButtonReturn: return .retry
            case .alertSecondButtonReturn: return .play("offline")   // this Mac's save, not sent: the next start compares again
            case .alertThirdButtonReturn: return .play(r.localChoice)   // local:none
            default: return .cancel
            }
        case .unreadable:
            let a = NSAlert()
            a.messageText = SaveSyncReport.unreadableTitle
            a.informativeText = r?.unreadableMessage(here: "Mac") ?? ""
            a.addButton(withTitle: "Play This Mac's Save")
            a.addButton(withTitle: "Try Again")
            a.addButton(withTitle: cancel)
            a.buttons[2].keyEquivalent = "\u{1b}"
            switch a.runModal() {
            case .alertFirstButtonReturn: return .play("offline")   // the mount does not wait for the cloud again
            case .alertSecondButtonReturn: return .retry
            default: return .cancel
            }
        }
    }

    static func apply(_ choice: String?) {
        guard let choice else { return }
        setenv("DM_SAVE_SYNC_CHOICE", choice, 1)
        fputs("launcher: DM_SAVE_SYNC_CHOICE=\(choice)\n", stderr)
    }

    /// With the window off: the check and its question before the game, the app in front only while it asks. false: the player quit
    static func withoutWindow(defaults: UserDefaults = .standard) -> Bool {
        let folder = effectiveFolder(defaults: defaults)
        guard SaveSyncReport.syncEnabled(folder) else { return true }
        final class Box: @unchecked Sendable { let lock = NSLock(); var report: SaveSyncReport?; var waiting = false }
        let app = NSApplication.shared
        defer { app.setActivationPolicy(.prohibited) }
        while true {
            let box = Box(), sem = DispatchSemaphore(value: 0)
            DispatchQueue.global(qos: .userInitiated).async {
                let r = report(folder: folder)
                box.lock.lock(); box.report = r; box.lock.unlock()
                sem.signal()
                DispatchQueue.main.async { if box.waiting { app.abortModal() } }   // runs inside the waiting alert's modal loop, if there is one
            }
            if sem.wait(timeout: .now() + 0.5) == .timedOut {   // a cloud file to download: say so, and let the player go on without it
                app.setActivationPolicy(.regular); app.activate(ignoringOtherApps: true)
                let a = NSAlert()
                a.messageText = "Checking the cloud save…"
                a.informativeText = "Waiting for iCloud to deliver this game's save."
                a.addButton(withTitle: "Play Without It")
                a.addButton(withTitle: "Quit")
                box.waiting = true
                let answer = a.runModal()
                box.waiting = false
                if answer == .alertFirstButtonReturn { apply("offline"); return true }
                if answer == .alertSecondButtonReturn { return false }
                sem.wait()   // aborted: the report is in
            }
            box.lock.lock(); let r = box.report; box.lock.unlock()
            if case .play(let choice) = SaveSyncReport.step(r) { apply(choice); return true }
            app.setActivationPolicy(.regular); app.activate(ignoringOtherApps: true)
            switch ask(r, cancel: "Quit") {
            case .play(let choice): apply(choice); return true
            case .retry: continue
            case .cancel: return false
            }
        }
    }
}

/// The window's page colour: the system's window colour in light mode, a darker grey than the system's in dark mode. The grouped form's cards are translucent plates (a light tint in dark mode, a dark one
/// in light mode), so the page must be dark enough in dark mode, and light in light mode (the under-page grey made the cards muddy), for the groups to stand out
let launcherPageColor = NSColor(name: nil) { appearance in
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.10, alpha: 1) : .windowBackgroundColor
}

struct ScrollMetrics: Equatable { var content: CGFloat; var container: CGFloat; var width: CGFloat }

struct LauncherView: View {
    @ObservedObject var m: LauncherModel
    let done: (Bool) -> Void
    let fit: (CGFloat) -> Void
    var runPerf: (() -> Void)? = nil   // the performance test (PerfTest.swift): nil for a game without a route or its reference save
    @State private var advanced = false   // closed at every start: the window opens on what most players change
    @State private var checking = false
    @State private var lastContent: CGFloat = 0   // the Form's content height at the last measure
    @State private var lastWidth: CGFloat = 0
    @State private var query = ""   // Bowshot: the search field; with a query, the results replace the page's groups
    @FocusState private var searchFocused: Bool
    @State private var check = 0   // which Play the running check is for: one the player went on from without it is dropped
    @State private var update: UpdateCheck.Release?   // Bowshot: a newer Bowshot than the one that built this app (UpdateCheck, once a day; DM_UPDATE_CHECK=0 in env.txt turns it off)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info("CFBundleName") ?? "Game").font(.title2.weight(.semibold))
                    Text("Version \(info("CFBundleShortVersionString") ?? "1.0")").foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding([.horizontal, .top], 20)
            SettingsSearchField(text: $query, focused: $searchFocused).padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8)   // the settings scroll under this gap, not against the field
            Form {
                if !query.trimmingCharacters(in: .whitespaces).isEmpty { searchResults }
                else {
                if !m.presets.isEmpty { QualitySection(m: m) }   // Bowshot: one slider for the settings that trade picture against memory, heat and speed
                settingSections(basic: true)
                CloudSavesSection()
                SaveBackupsSection()
                Section {
                    Button { advanced.toggle() } label: {   // the whole line opens it, not only the arrow of a DisclosureGroup
                        HStack(spacing: 10) {
                            Image(systemName: GroupStyle.symbol("Advanced settings").name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(GroupStyle.advanced.gradient))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Advanced settings").font(.headline)
                                Text("Quality details, performance, mods").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).accessibilityHidden(true)
                                .rotationEffect(.degrees(advanced ? 90 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(advanced ? "Expanded" : "Collapsed")
                }
                if advanced {
                    if !m.qualityDetailRows.isEmpty {   // Bowshot: the settings the Quality slider sets, each still its own
                        Section {
                            ForEach(m.qualityDetailRows) { SettingRow(s: $0, m: m) }
                        } header: {
                            GroupLabel("Quality details")
                        } footer: {
                            Text("The Quality slider sets these together. Change one and the slider says Custom.")
                        }
                    }
                    settingSections(basic: false)
                    ModsSection()   // Bowshot: replacement game files, Mods.swift
                    if let runPerf = runPerf {
                        Section {
                            Button("Run performance test…", action: runPerf)
                        } header: {
                            GroupLabel("Performance test")
                        } footer: {
                            Text("Plays a fixed route in the game window with the settings above, from a copy of a reference save, then shows a report of frame rate, GPU time and memory. Your own save is not used.")
                        }
                    }
                    whilePlayingSection   // Bowshot: the game window's key shortcuts, an Advanced group
                    resetSection
                }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .onScrollGeometryChange(for: ScrollMetrics.self) {
                ScrollMetrics(content: $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom, container: $0.containerSize.height, width: $0.containerSize.width)
            } action: { _, now in
                // The window follows the content (Advanced opened or closed, a row appearing), never the container or the width: a window the player made shorter would be pushed back
                // to the content's height at once, and a text that wraps again in a narrower window would grow it. The height is the content's, not a step of it: closing Advanced
                // after a window clamped to the screen brings back the size it had, not a smaller one
                defer { lastContent = now.content; lastWidth = now.width }
                guard lastContent == 0 || (abs(now.content - lastContent) > 0.5 && abs(now.width - lastWidth) < 0.5) else { return }
                fit(now.content - now.container)
            }
            HStack {
                if let v = Bundle.main.object(forInfoDictionaryKey: "BowshotVersion") as? String, !v.isEmpty {   // Bowshot: the builder this app was made with
                    Text("Built with Bowshot \(v)").font(.footnote).foregroundStyle(.secondary)
                }
                Link("Buy me a coffee <3", destination: supportPageURL).font(.footnote).lineLimit(1).pointerCursor()   // the same Ko-fi page as the README's
                    .help("Open the Ko-fi page of Bowshot's author in your browser")
                if let release = update { Link("Bowshot \(release.version) is available", destination: release.url).font(.footnote).lineLimit(1) }
                Spacer()
                if checking {
                    ProgressView().controlSize(.small)
                    Text("Checking the cloud save…").foregroundStyle(.secondary)
                    Button("Play Without It") { checking = false; SaveCheck.apply("offline"); done(true) }
                }
                Button("Quit") { done(false) }.keyboardShortcut(.cancelAction)
                Button("Play") { start() }.keyboardShortcut(.defaultAction).disabled(checking)
            }
            .padding(20)
        }
        .frame(minWidth: 520, idealWidth: 560)
        .background(Color(nsColor: launcherPageColor))   // the page is darker than the grouped cards in both looks, so each group stands out; the header and the buttons share it
        .onReceive(NotificationCenter.default.publisher(for: .launcherFindSetting)) { _ in searchFocused = true }
        .onAppear {
            UpdateCheck.automaticCheck(current: UpdateCheck.runningVersion) { outcome in if case .newer(let release) = outcome { update = release } }
        }
    }

    private var resetSection: some View {
        Section {
            Button("Reset to tested defaults") { m.reset() }
                .disabled(!m.changed)
        } footer: {
            Text(m.changedCount == 0 ? "Every setting is at the value this game was tested with." : "\(m.changedCount) setting\(m.changedCount == 1 ? "" : "s") differ from the tested values. Reset brings them all back.")
        }
    }

    private var whilePlayingSection: some View {
        Section {   // Bowshot: the game window's View menu (front_mac.m)
            if m.settings.contains(where: { $0.env == "DM_RENDER_SCALE" }) {
                LabeledContent("Render scale up / down") { HStack(spacing: 6) { KeyCombo("⌘="); KeyCombo("⌘−") } }
            }
            LabeledContent("Performance HUD") { KeyCombo("⌥⌘P") }
            LabeledContent("Memory use") { KeyCombo("⌥⌘I") }
        } header: {
            GroupLabel("While you play", tint: GroupStyle.advanced, suffix: "Advanced")
        }
    }

    /// The search's results: the settings that match, in their groups (Advanced ones say so), then the parts of the page that are not settings rows when their words match
    @ViewBuilder private var searchResults: some View {
        let rows = m.searchRows(query)
        let groups = m.sections.filter { name in rows.contains { $0.sectionTitle == name } }
        let quality = !m.presets.isEmpty && SearchMatch.matches(query, in: ["quality slider stop"] + m.presets.map(\.name))
        let mic = !rows.contains { $0.env == "DM_MIC" } && SearchMatch.matches(query, in: ["microphone input device"])   // the device row follows the microphone row when that one is a result
        let cloud = SearchMatch.matches(query, in: ["cloud saves icloud drive folder sync"])
        let backups = SearchMatch.matches(query, in: ["save backups restore"])
        let mods = SearchMatch.matches(query, in: ["mods import replacement game files romfs"])
        let keymap = SearchMatch.matches(query, in: ["keyboard keys remap remapping mouse buttons layout azerty qwerty bindings"])
        let perf = runPerf != nil && SearchMatch.matches(query, in: ["performance test route report frame rate benchmark"])
        let keys = SearchMatch.matches(query, in: ["while you play keyboard shortcuts performance hud memory use render scale"])
        let reset = m.changed && SearchMatch.matches(query, in: ["reset tested defaults"])
        if quality { QualitySection(m: m) }
        ForEach(groups, id: \.self) { name in
            let inGroup = rows.filter { $0.sectionTitle == name }
            Section {
                ForEach(inGroup) { row in
                    SettingRow(s: row, m: m)
                    if row.env == "DM_MIC" { MicrophoneDeviceRow(enabled: m.values["DM_MIC"] == "1") }
                }
            } header: {
                let advanced = inGroup.allSatisfy { !$0.basic }
                HStack(spacing: 14) {
                    GroupLabel(name, tint: advanced ? GroupStyle.advanced : nil, suffix: advanced ? "Advanced" : nil)
                    if inGroup.contains(where: { $0.env == "DM_PAD_LAYOUT" }) { ControllerBadge(m: m) }   // Bowshot: the controller the Mac sees, beside the group's title
                }
            }
        }
        Group {
            if mic { Section { MicrophoneDeviceRow(enabled: m.values["DM_MIC"] == "1") } }
            if cloud { CloudSavesSection() }
            if backups { SaveBackupsSection() }
            if mods { ModsSection() }
            if keymap && m.values["DM_MOUSE_CAMERA"] == "1" { KeyMapSection() }
            if perf, let runPerf { Section { Button("Run performance test…", action: runPerf) } header: { GroupLabel("Performance test") } }
            if keys { whilePlayingSection }
            if reset { resetSection }
            if !quality && groups.isEmpty && !mic && !cloud && !backups && !mods && !keymap && !perf && !keys && !reset {
                Section { Text("No setting matches \u{201C}\(query.trimmingCharacters(in: .whitespaces))\u{201D}.").foregroundStyle(.secondary) }
            }
        }
    }

    /// Play, once the cloud's save is compared with this Mac's: a save that changed on both sides is the player's pick, not the newer file's (SaveCheck)
    private func start() {
        let folder = SaveCheck.effectiveFolder()
        guard SaveSyncReport.syncEnabled(folder) else { done(true); return }
        check += 1; checking = true
        let mine = check
        DispatchQueue.global(qos: .userInitiated).async {
            let r = SaveCheck.report(folder: folder)
            DispatchQueue.main.async {
                guard checking, check == mine else { return }   // the player played without it
                checking = false
                switch SaveCheck.ask(r, cancel: "Cancel") {
                case .play(let choice): SaveCheck.apply(choice); done(true)
                case .retry: start()
                case .cancel: break   // back to the window, nothing chosen
                }
            }
        }
    }

    @ViewBuilder private func settingSections(basic: Bool) -> some View {
        ForEach(m.sections(basic: basic), id: \.self) { section in
            let rows = m.rows(in: section, basic: basic)
            if !rows.isEmpty {
                Section {
                    ForEach(rows) { row in
                        SettingRow(s: row, m: m)
                        if row.env == "DM_MIC" { MicrophoneDeviceRow(enabled: m.values["DM_MIC"] == "1") }   // Bowshot: the input device sits under the toggle, dimmed while the microphone is off
                    }
                    if basic && section == "Controls" && m.values["DM_MOUSE_CAMERA"] == "1" { KeyMapRows() }   // Bowshot: the keyboard and mouse tab's keys, KeyMap.swift
                } header: {
                    HStack(spacing: 14) {
                        GroupLabel(section, tint: basic ? nil : GroupStyle.advanced, suffix: basic ? nil : "Advanced")
                        if rows.contains(where: { $0.env == "DM_PAD_LAYOUT" }) { ControllerBadge(m: m) }   // Bowshot: the controller the Mac sees, beside the group's title
                    }
                }
            }
        }
    }
}

/// Bowshot: the Quality slider, a stop for each of the game's presets (launcher.json's "presets"), the lightest on the left and the best picture on the right. A stop sets the rows
/// under "Quality details" (Advanced settings) together, and the Frame rate row under the slider; changing one of them leaves the slider on its nearest stop and says Custom.
/// The stop's name is written once, in the row of names that are buttons; the stop a Mac's memory suits says so
struct QualitySection: View {
    @ObservedObject var m: LauncherModel
    @State private var dragging: Double?   // the thumb while it is held: the stop under it is applied at once and again when it is let go, so a click on the stop a Custom mix rests on still sets it

    var body: some View {
        let count = m.presets.count, shown = m.nearestPreset, custom = m.presetIndex == nil
        let title = custom ? "Custom" : m.presets[shown].name
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Slider(value: Binding(get: { dragging ?? Double(shown) }, set: { dragging = $0; m.choosePreset(Int($0.rounded())) }), in: 0...Double(count - 1), step: 1) { editing in
                    if !editing, let v = dragging { m.choosePreset(Int(v.rounded())) }   // the stop overwrites the Custom values, even when the thumb did not move
                    if !editing { dragging = nil }
                }
                .labelsHidden()
                .accessibilityLabel("Quality")
                .accessibilityValue(title)
                .accessibilityHint("From the lightest on the left to the best picture on the right")
                .padding(.bottom, 16)
                .overlay(alignment: .bottom) {
                    // The names hang from the slider itself, as the render scale's marks did: each centred under its stop, the first and the last kept inside the track
                    GeometryReader { g in
                        ForEach(Array(m.presets.enumerated()), id: \.element.id) { i, p in
                            let half = (Double(p.name.count) * 6 + 8) / 2
                            let x = 10 + Double(i) / Double(max(count - 1, 1)) * (g.size.width - 20)
                            let current = i == shown && !custom
                            Button { m.choosePreset(i) } label: {
                                Text(p.name).font(.caption2).fixedSize().padding(.horizontal, 4).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .fontWeight(current ? .semibold : .regular)
                            .foregroundStyle(current ? Color.primary : Color.secondary)
                            .help("Set the quality to \(p.name)")
                            .position(x: min(max(x, half), g.size.width - half), y: 8)
                        }
                    }
                    .frame(height: 16)
                    .accessibilityHidden(true)
                }
                Text(custom ? "Custom: your own mix of the settings under Advanced settings. Move the slider to set them all again." : m.presets[shown].note)
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if !custom, m.recommendedPreset == shown {
                    Label { Text("Recommended for this Mac").foregroundStyle(.secondary) } icon: { Image(systemName: "checkmark.seal.fill").foregroundStyle(Color.accentColor) }.font(.footnote)   // the words in the secondary colour: accent text on the accent tint is thin in light mode
                }
            }
            .rowTint(GroupStyle.heroRows)   // the slider is the window's main control: its card has the accent's tint
            ForEach(m.qualityBasicRows) { SettingRow(s: $0, m: m).rowTint(GroupStyle.heroRows) }   // Frame rate: a stop sets it, and it stays one to change alone
        } header: {
            GroupLabel("Quality")
        }
    }
}

/// A key combination drawn as a key: the text in the primary colour on a filled, outlined plate, so it reads against the grouped form's background
struct KeyCombo: View {
    let keys: String
    init(_ keys: String) { self.keys = keys }
    var body: some View {
        Text(keys).font(.system(.body, design: .monospaced).weight(.medium)).tracking(3).foregroundStyle(.primary)
            .padding(.leading, 8).padding(.trailing, 5)   // tracking adds 3 points after the last key too: the plate is even.padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.2)))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.primary.opacity(0.45), lineWidth: 0.75))
            .accessibilityLabel(keys.replacingOccurrences(of: "⌘", with: "Command ").replacingOccurrences(of: "⌥", with: "Option ").replacingOccurrences(of: "−", with: "Minus").replacingOccurrences(of: "=", with: "Equals"))
    }
}

/// The microphone's input device, one row (no section of its own): under the Microphone toggle, dimmed while the microphone is off
struct MicrophoneDeviceRow: View {
    var enabled: Bool
    @AppStorage("launcher.DM_MIC_DEVICE") private var savedDevice = "default"
    @State private var devices = MicrophoneInputDevices.list()

    var body: some View {
        Group {
            if let uid = getenv("DM_MIC_DEVICE") {
                let value = String(cString: uid)
                LabeledContent("Microphone input", value: devices.first { $0.uid == value }?.name ?? "System Default")
            } else {
                Picker("Microphone input", selection: $savedDevice) {
                    Text("System Default").tag("default")
                    if savedDevice != "default", !devices.contains(where: { $0.uid == savedDevice }) {
                        Text("Selected device unavailable").tag(savedDevice)
                    }
                    ForEach(devices) { Text($0.name).tag($0.uid) }
                }
            }
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)   // the label too, as SettingRow dims a row that waits for another setting (a disabled Picker keeps its label bright)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            devices = MicrophoneInputDevices.list()
        }
    }
}

private struct MicrophoneInputDevice: Identifiable, Hashable {
    let uid: String
    let name: String
    var id: String { uid }
}

private enum MicrophoneInputDevices {
    static func list() -> [MicrophoneInputDevice] {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<AudioDeviceID>.size) else { return [] }
        var ids = [AudioDeviceID](repeating: kAudioObjectUnknown, count: Int(size) / MemoryLayout<AudioDeviceID>.stride)
        let status = ids.withUnsafeMutableBytes { bytes in
            AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, bytes.baseAddress!)
        }
        guard status == noErr else { return [] }
        return ids.compactMap { device in
            guard hasInput(device), let uid = string(device, selector: kAudioDevicePropertyDeviceUID),
                  let name = string(device, selector: kAudioObjectPropertyName), !uid.isEmpty else { return nil }
            return MicrophoneInputDevice(uid: uid, name: dualSenseOverUSB(device) ? "\(name) (USB)" : name)
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func hasInput(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                                 mScope: kAudioDevicePropertyScopeInput,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &address, 0, nil, &size) == noErr,
              size >= UInt32(MemoryLayout<AudioBufferList>.size) else { return false }
        let data = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { data.deallocate() }
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, data) == noErr else { return false }
        let buffers = UnsafeMutableAudioBufferListPointer(data.assumingMemoryBound(to: AudioBufferList.self))
        return buffers.contains { $0.mNumberChannels > 0 }
    }

    // A DualSense or DualSense Edge on USB: CoreAudio exposes its USB VID:PID at the end of ModelUID ("<name>:054C:0CE6" / ":0DF2").
    private static func dualSenseOverUSB(_ device: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyTransportType,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &transport) == noErr,
              transport == kAudioDeviceTransportTypeUSB,
              let model = string(device, selector: kAudioDevicePropertyModelUID) else { return false }
        let parts = model.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count >= 3,
              let vid = UInt32(parts[parts.count - 2], radix: 16),
              let pid = UInt32(parts[parts.count - 1], radix: 16) else { return false }
        return vid == 0x054C && (pid == 0x0CE6 || pid == 0x0DF2)
    }

    private static func string(_ device: AudioDeviceID, selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(mSelector: selector,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var value: CFString?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let status = withUnsafeMutablePointer(to: &value) { pointer in
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, UnsafeMutableRawPointer(pointer))
        }
        guard status == noErr, let value else { return nil }
        return value as String
    }
}

/// Cloud saves: a folder the save is synced through (dm/host/save_sync.h), the one the iPhone app picks in its launcher's Cloud saves section. It is kept in this app's
/// preferences as cloudSaves.folder, which launcher.c puts into DM_SAVE_SYNC before the host starts; a DM_SAVE_SYNC an env file or the launch environment set wins, and is shown here.
struct CloudSavesSection: View {
    @AppStorage("cloudSaves.folder") private var folder = ""
    private let fixed: String? = {
        let env = ProcessInfo.processInfo.environment
        let keys = ((env["DM_ENV_FILE_KEYS"] ?? "") + " " + (env["DM_ENV_LAUNCH_KEYS"] ?? "")).split(separator: " ")
        return keys.contains("DM_SAVE_SYNC") || env["DM_SAVE_SYNC"] != nil ? env["DM_SAVE_SYNC"] : nil
    }()

    var body: some View {
        Section {
            LabeledContent("iCloud Drive folder") {
                HStack(spacing: 8) {   // one row: the folder, then what changes it
                    Text(fixed.map { "\(Self.shown($0)) (env.txt)" } ?? (folder.isEmpty ? "Off" : Self.shown(folder)))
                        .foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                    if fixed == nil {
                        Button(folder.isEmpty ? "Choose…" : "Change…", action: choose)
                        if !folder.isEmpty { Button("Turn Off") { folder = "" } }
                    }
                }
            }
        } header: {
            GroupLabel("Cloud saves")
        } footer: {
            Text("Choose the iCloud Drive folder the iPhone app uses for this game. The save comes in when the game starts and goes out after each save; a save that is replaced is kept in the save's -backups folder.")
        }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.allowsMultipleSelection = false; panel.canCreateDirectories = true
        panel.prompt = "Use for Cloud Saves"
        panel.message = "The folder the iPhone app chose in its launcher's Cloud saves"
        panel.directoryURL = URL(fileURLWithPath: folder.isEmpty ? Self.drive : folder)
        if panel.runModal() == .OK, let url = panel.url { folder = url.path }
    }

    static let drive = NSHomeDirectory() + "/Library/Mobile Documents/com~apple~CloudDocs"   // iCloud Drive, as the Finder shows it

    /// A path under iCloud Drive as the Finder and the Files app name it: iCloud Drive › Documents › dev › Zelda; any other path as it is
    static func shown(_ path: String) -> String {
        guard path == drive || path.hasPrefix(drive + "/") else { return path }
        return (["iCloud Drive"] + path.dropFirst(drive.count).split(separator: "/").map(String.init)).joined(separator: " › ")
    }
}

private final class Launcher: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model: LauncherModel
    var window: NSWindow?
    var play = false
    var perf = false   // "Run performance test": dm_mac_launcher answers 2 and launcher.c plays the route instead of the game

    let showSupport: Bool   // every third time the window opens: the support message, a sheet the player can close
    init(_ model: LauncherModel, support: Bool = false) { self.model = model; showSupport = support }

    func applicationDidFinishLaunching(_ n: Notification) {
        let name = info("CFBundleName") ?? "Game"
        let menu = NSMenu(), item = NSMenuItem(), app = NSMenu()
        if perfAvailable() {
            let t = NSMenuItem(title: "Run Performance Test…", action: #selector(menuPerf), keyEquivalent: "t"); t.target = self; t.keyEquivalentModifierMask = [.command, .shift]
            app.addItem(t); app.addItem(.separator())
        }
        let find = NSMenuItem(title: "Find", action: #selector(menuFind), keyEquivalent: "f"); find.target = self
        app.addItem(find); app.addItem(.separator())
        app.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        app.addItem(withTitle: "Quit \(name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = app; menu.addItem(item); NSApp.mainMenu = menu
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 660), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = name; w.titleVisibility = .hidden   // the header below names the game: the title bar says it once, for Mission Control and VoiceOver
        w.isReleasedWhenClosed = false; w.delegate = self
        w.titlebarAppearsTransparent = true; w.backgroundColor = launcherPageColor   // the title bar is the page's colour too
        w.contentMinSize = NSSize(width: 520, height: 320)   // short enough for a 1280 x 720 screen: the header and the buttons stay, the Form scrolls
        w.contentMaxSize = NSSize(width: 760, height: CGFloat.greatestFiniteMagnitude)   // a wider window would only stretch the rows across a large display
        window = w
        if let screen = w.screen ?? NSScreen.main {
            let visible = screen.visibleFrame
            var frame = w.frame
            frame.size.height = min(frame.height, visible.height)   // a small screen: the window is as tall as the space below the menu bar and above the Dock
            frame.size.width = min(frame.width, visible.width)
            w.setFrame(frame, display: false)
            w.setFrameTopLeftPoint(NSPoint(x: visible.midX - w.frame.width / 2, y: visible.maxY))
        }
        let host = NSHostingView(rootView: LauncherView(m: model, done: { [weak self] in self?.finish($0) }, fit: { [weak self] in self?.fit($0) },
                                                runPerf: perfAvailable() ? { [weak self] in self?.menuPerf() } : nil))
        host.sizingOptions = []   // the Form's measured scroll content owns the height, including after collapse
        w.contentView = host
        host.layoutSubtreeIfNeeded()
        // no activation and no ordering in front of another app's windows: LaunchServices activates an app opened from Finder or the Dock (applicationDidBecomeActive), open -g does not
        if NSApp.isActive { w.makeKeyAndOrderFront(nil) } else { w.orderBack(nil) }
        calm()
        if showSupport { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.askSupport() } }   // after the window has shown, so it is a sheet on the window and not a surprise at the first frame
    }

    /// A coffee cup on a rounded tile in Ko-fi's coral, drawn like the icon tiles of the settings groups, for the support message
    private static let supportIcon: NSImage = {
        let size = NSSize(width: 64, height: 64)
        return NSImage(size: size, flipped: false) { rect in
            let tile = NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: 15, yRadius: 15)
            NSGradient(starting: NSColor(srgbRed: 0.96, green: 0.50, blue: 0.46, alpha: 1), ending: NSColor(srgbRed: 0.90, green: 0.38, blue: 0.36, alpha: 1))?.draw(in: tile, angle: -90)
            let config = NSImage.SymbolConfiguration(pointSize: 30, weight: .semibold).applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
            if let cup = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: "Coffee cup")?.withSymbolConfiguration(config) {
                cup.draw(in: NSRect(x: (rect.width - cup.size.width) / 2, y: (rect.height - cup.size.height) / 2, width: cup.size.width, height: cup.size.height))
            }
            return true
        }
    }()

    /// Support Bowshot: one sheet, over the settings. Open Ko-fi opens the page in the browser; Not Now (Escape) closes it and the settings are as they were
    private func askSupport() {
        guard let w = window else { return }
        let a = NSAlert()
        a.icon = Self.supportIcon
        a.messageText = "Help keep Bowshot going"
        a.informativeText = "I'm dedicating my time to Bowshot right now, and I add new features every week.\n\nIf it lets you play your game on your Mac, a donation on Ko-fi would help me a lot. Thank you."
        a.addButton(withTitle: "Buy Me a Coffee")
        a.addButton(withTitle: "Not Now")
        a.buttons[1].keyEquivalent = "\u{1b}"
        a.beginSheetModal(for: w) { answer in
            fputs("launcher: support message: \(answer == .alertFirstButtonReturn ? "Ko-fi opened" : "closed")\n", stderr)
            if answer == .alertFirstButtonReturn { NSWorkspace.shared.open(supportPageURL) }
        }
    }
    func applicationDidBecomeActive(_ n: Notification) { window?.makeKeyAndOrderFront(nil); calm() }

    /// The window opens with nothing focused: the search field would otherwise take the first keys typed before the player has clicked anywhere (once, when the window first shows)
    private var openedCalm = false
    private func calm() {
        guard !openedCalm, let w = window else { return }
        w.makeFirstResponder(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in   // SwiftUI hands the field its focus after the first layout
            guard let self, !self.openedCalm, let w = self.window else { return }
            w.makeFirstResponder(nil)
            self.openedCalm = true
        }
    }

    @objc func menuFind() { NotificationCenter.default.post(name: .launcherFindSetting, object: nil) }

    /// Run Performance Test (the menu, and the button under Advanced settings): asks once, then the window closes like Play and the route runs in the game window
    @objc func menuPerf() {
        guard window != nil else { return }
        let a = NSAlert()
        a.messageText = "Run the performance test?"
        a.informativeText = "The game opens and plays a fixed route by itself, about a few minutes, with the settings now shown in this window. Do not touch the keyboard or a controller while it runs: the report is only comparable if nothing else moves the camera. A copy of a reference save is used, so your own save does not change. The report opens when it ends."
        a.addButton(withTitle: "Run Test"); a.addButton(withTitle: "Cancel")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        perf = true
        finish(true)
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {   // ⌘Q, or a logout or restart: the app ends without the game (exit 0, as Quit)
        fputs("launcher: quit without starting the game\n", stderr)
        return .terminateNow   // not terminateCancel, which a logout or restart takes as a refusal and stops
    }
    func windowWillClose(_ n: Notification) { finish(false) }

    func fit(_ extraHeight: CGFloat) {
        guard let w = window, let screen = w.screen else { return }
        let frame = LauncherWindowLayout.fitted(w.frame, extraHeight: extraHeight, visible: screen.visibleFrame)
        if abs(frame.height - w.frame.height) > 0.5 { w.setFrame(frame, display: true, animate: w.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) }   // a step of height would jump; the window slides to it
    }

    func finish(_ play: Bool) {
        guard let w = window else { return }
        window = nil; self.play = play
        // The main thread blocks in launcher.c's waitpid once run() returns, so the window must leave the screen now: no fade-out (it runs on later run-loop passes),
        // and dmMacLauncher flushes the order-out (AppKit commits it at the end of a pass). Without both, the window stayed on screen, not responding, until the game ended
        w.animationBehavior = .none
        w.delegate = nil; w.orderOut(nil)
        NSApp.stop(nil)
        NSApp.postEvent(NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0)!, atStart: true)   // run returns at the next event
    }
}

enum LauncherWindowLayout {
    static func fitted(_ frame: NSRect, extraHeight: CGFloat, visible: NSRect) -> NSRect {
        let top = min(frame.maxY, visible.maxY)
        let height = max(min(frame.height + extraHeight, top - visible.minY), min(320, visible.height))
        return NSRect(x: frame.minX, y: top - height, width: frame.width, height: height)
    }
}

// Called on the main thread after settings and cloud-save decisions. The OS can present
// its consent alert even when the settings window is suppressed.
@_cdecl("dm_mac_microphone_consent")
public func dmMacMicrophoneConsent() -> Int32 {
    switch AVAudioApplication.shared.recordPermission {
    case .granted: return 1
    case .undetermined:
        _ = NSApplication.shared
        var allowed: Bool?
        AVAudioApplication.requestRecordPermission { granted in
            DispatchQueue.main.async { allowed = granted }
        }
        while allowed == nil {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        }
        if allowed == true {
            fputs("launcher: microphone permission allowed\n", stderr)
            return 1
        }
    default: break
    }
    fputs("launcher: microphone permission denied\n", stderr)
    return 0
}

private var cachedLauncherSettings: [Setting]?
private var cachedLauncherPresets: [Preset] = []
private var loadedLauncherSettings = false

private func launcherPresets() -> [Preset] { _ = launcherSettings(); return cachedLauncherPresets }

private func launcherSettings() -> [Setting]? {
    if loadedLauncherSettings { return cachedLauncherSettings }
    loadedLauncherSettings = true
    guard let url = Bundle.main.resourceURL?.appendingPathComponent("dm/launcher.json"),
          let data = try? Data(contentsOf: url) else { return nil }
    guard let file = try? JSONDecoder().decode(SettingsFile.self, from: data) else {
        fputs("[RED] launcher: dm/launcher.json cannot be read; starting the game\n", stderr)
        return nil
    }
    cachedLauncherSettings = file.settings
    cachedLauncherPresets = file.presets ?? []
    return file.settings
}

/// Where this app's performance test files are: the bundle's Resources, and the game's Application Support folder (as launcher.c names it)
private func perfPaths() -> (support: String, resources: String, id: String)? {
    guard let id = info("DMTitleID"), let res = Bundle.main.resourceURL?.path else { return nil }
    let sup = NSHomeDirectory() + "/Library/Application Support/nxnative/\(id)"
    return (sup, res, id)
}
private func perfAvailable() -> Bool {
    guard let p = perfPaths() else { return false }
    return dmMacPerfAvailable(p.support, p.resources, p.id) == 1
}

/// The report's settings table: each setting as the environment now has it, in the words of the window; a sub-setting whose parent is off is left out
private func perfSettingsRows(_ settings: [Setting]) -> [PerfSettingRow] {
    func current(_ s: Setting) -> String { getenv(s.env).map { String(cString: $0) } ?? s.def }
    var rows: [PerfSettingRow] = []
    for s in settings {
        if let need = s.needs, let eq = need.firstIndex(of: "="),
           let parent = settings.first(where: { $0.env == String(need[..<eq]) }), current(parent) != String(need[need.index(after: eq)...]) { continue }
        let v = current(s)
        var shown = v
        switch s.kind {
        case "choice": shown = s.options?.first { $0[0] == v }?[1] ?? v
        case "toggle": shown = v == s.onValue ? "On" : "Off"
        default: break
        }
        rows.append(PerfSettingRow(label: s.label, value: shown, isDefault: s.isDefault(v)))
    }
    return rows
}

// Record which settings in dm/launcher.json are already set in the launch environment, before launcher.c reads env.txt.
@_cdecl("dm_mac_record_launch_keys")
public func dmMacRecordLaunchKeys() {
    let settings = launcherSettings() ?? []
    let keys = settings.map(\.env).filter { getenv($0) != nil }
    setenv("DM_ENV_LAUNCH_KEYS", keys.joined(separator: " "), 1)
}

// 1: start the game (resolved settings from dm/launcher.json are in the environment), 0: the player quit, 2: run the performance test (same environment, nothing saved).
// showWindow == 0 (DM_LAUNCHER=0 or --no-launcher): resolve and apply saved choices + launcher.json defaults without initializing AppKit or SaveCheck.
@_cdecl("dm_mac_launcher")
public func dmMacLauncher(_ showWindow: Int32) -> Int32 {
    guard let settings = launcherSettings(), !settings.isEmpty else { return 1 }
    PerfRun.settingsRows = { perfSettingsRows(settings) }   // the report names the settings as the test applied them
    if showWindow == 0 {
        LauncherModel(settings, presets: launcherPresets()).apply(persist: false)
        ModStore.applyEnv()
        KeyMapStore.applyEnv()
        return 1
    }
    if (UserDefaults.standard.object(forKey: "window.show") as? Bool) == false && !NSEvent.modifierFlags.contains(.option) {
        fputs("launcher: settings window off (hold Option at launch to show it)\n", stderr)
        guard SaveCheck.withoutWindow() else { return 0 }
        LauncherModel(settings, presets: launcherPresets()).apply(persist: false)
        ModStore.applyEnv()
        KeyMapStore.applyEnv()
        return 1
    }
    let model = LauncherModel(settings, presets: launcherPresets())
    let launches = UserDefaults.standard.integer(forKey: "support.launches") + 1   // the times this window has opened: the support message comes every third
    UserDefaults.standard.set(launches, forKey: "support.launches")
    let app = NSApplication.shared, launcher = Launcher(model, support: launches % 3 == 0)
    app.setActivationPolicy(.regular)
    app.delegate = launcher
    fputs("launcher: \(settings.count) settings shown\n", stderr)
    app.run()
    CATransaction.flush()   // finish's order-out
    app.setActivationPolicy(.prohibited)   // the host is the game's app from here on
    guard launcher.play else { fputs("launcher: quit without starting the game\n", stderr); return 0 }
    if launcher.perf {   // the test applies the window's settings without keeping them: Play's choice stays what it was
        model.apply(persist: false)
        ModStore.applyEnv()
        KeyMapStore.applyEnv()
        return 2
    }
    model.apply(persist: true)
    ModStore.applyEnv()
    KeyMapStore.applyEnv()
    return 1
}
