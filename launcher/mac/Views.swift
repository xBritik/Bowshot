// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI

// The builder is a guided flow of four screens (Your Mac, Game, Build, Done): a step bar on top, one screen, and its actions at the foot.
// System parts only (bordered buttons, progress bars, grouped rows); 20 pt margins, 8 pt between related things.
let margin: CGFloat = 20

struct ContentView: View {
    @ObservedObject var m: BuilderModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            StepBar(current: m.step).padding(.horizontal, margin).padding(.vertical, 14)
            Divider()
            if let release = m.update { UpdateBanner(release: release, canUpdate: m.canUpdate, update: { m.beginUpdate(release) }) { m.update = nil } }
            Group {
                switch m.step {
                case .setup: SetupScreen(m: m)
                case .game: GameScreen(m: m)
                case .build: BuildScreen(m: m)
                case .done: DoneScreen(m: m)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 680, minHeight: 540)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: m.step)
        .sheet(isPresented: Binding(get: { m.updater != nil }, set: { if !$0 { m.updater?.cancel(); m.updater = nil } })) {
            if let u = m.updater { UpdateSheet(u: u, busy: m.busy, quit: m.quitForUpdate) { m.updater = nil } }
        }
    }
}

// A newer Bowshot is out: a line under the step bar with Update (the update window; off while a build runs) and the link to the release page, and Later to hide it until the next start
struct UpdateBanner: View {
    let release: UpdateCheck.Release
    let canUpdate: Bool
    let update: () -> Void
    let later: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.accentColor).accessibilityHidden(true)
            Text("Bowshot \(release.version) is available.").font(.callout)
            Link("View the release", destination: release.url).font(.callout)
            Spacer()
            if release.zip != nil, release.sums != nil {
                Button("Update…", action: update).disabled(!canUpdate)
                    .help(canUpdate ? "Download Bowshot \(release.version) and install it next to this one" : "Wait for the build to finish, then update")
            }
            Button("Later", action: later).buttonStyle(.borderless).foregroundStyle(.secondary)
        }
        .padding(.horizontal, margin).padding(.vertical, 8)
        .background(Color.accentColor.opacity(0.12))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Step bar

struct StepBar: View {
    let current: Step
    @Environment(\.appearsActive) private var appearsActive
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Step.allCases, id: \.rawValue) { s in
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(s.rawValue < current.rawValue ? Color.accentColor : Color.clear)
                        Circle().strokeBorder(s.rawValue <= current.rawValue ? Color.accentColor : Color(nsColor: .tertiaryLabelColor), lineWidth: 1.5)
                        if s.rawValue < current.rawValue {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(nsColor: .alternateSelectedControlTextColor))   // the system text color on an accent fill
                        } else {
                            Text("\(s.rawValue + 1)").font(.caption.weight(.semibold)).foregroundStyle(s == current ? Color.accentColor : Color.secondary)
                        }
                    }
                    .frame(width: 22, height: 22)
                    Text(s.title).font(.callout.weight(s == current ? .semibold : .regular)).foregroundStyle(s == current ? .primary : .secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Step \(s.rawValue + 1), \(s.title)" + (s == current ? ", current" : s.rawValue < current.rawValue ? ", done" : ""))
                if s != Step.allCases.last { Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 1).frame(maxWidth: .infinity) }
            }
        }
        .opacity(appearsActive ? 1 : 0.6)   // custom chrome dims with the window, like the system's
    }
}

// MARK: - Shared parts

struct ScreenHeader: View {
    let image: String
    let tint: Color
    let title: String
    let subtitle: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: image).font(.system(size: 36, weight: .regular)).foregroundStyle(tint).accessibilityHidden(true)
            Text(title).font(.title2.weight(.bold))
            Text(subtitle).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 480)
    }
}

// The actions of a screen, at its foot: the secondary one on the left, the main one on the right
struct Footer<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack { leading; Spacer(); trailing }.padding(margin)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color(nsColor: .separatorColor)))
    }
}

// The log: selectable and copyable (Command-C reaches it through the Edit menu), errors in red, warnings in orange
struct LogView: NSViewRepresentable {
    let storage: NSTextStorage

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        let text = scroll.documentView as! NSTextView
        text.layoutManager?.replaceTextStorage(storage)
        text.isEditable = false; text.isSelectable = true; text.usesFindBar = true
        text.backgroundColor = .textBackgroundColor
        text.textContainerInset = NSSize(width: 6, height: 6)
        context.coordinator.text = text
        context.coordinator.observer = NotificationCenter.default.addObserver(forName: NSTextStorage.didProcessEditingNotification, object: storage, queue: .main) { [weak text] _ in
            DispatchQueue.main.async { text?.scrollToEndOfDocument(nil) }   // not inside the edit: scrolling there makes the layout manager generate glyphs mid-edit, which throws
        }
        return scroll
    }
    func updateNSView(_ view: NSScrollView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator {
        var text: NSTextView?
        var observer: NSObjectProtocol?
        deinit { if let o = observer { NotificationCenter.default.removeObserver(o) } }
    }
}

// A disclosure that opens and closes from its whole label line (SwiftUI's DisclosureGroup only answers to its small arrow)
struct ClickDisclosure<Content: View>: View {
    let title: String
    @Binding var isExpanded: Bool
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { isExpanded.toggle() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0)).frame(width: 12)
                    Text(title).font(.callout)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            if isExpanded { content }
        }
    }
}

struct LogDisclosure: View {
    @ObservedObject var m: BuilderModel
    @Binding var open: Bool
    var height: CGFloat = 150
    var body: some View {
        ClickDisclosure(title: open ? "Hide details" : "Show details", isExpanded: $open) {
            LogView(storage: m.log)
                .frame(height: height)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color(nsColor: .separatorColor)))
                .padding(.top, 8)
        }
    }
}

// MARK: - 1. Your Mac

struct SetupScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var showLog = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: margin) {
                    ScreenHeader(image: "wrench.and.screwdriver", tint: .accentColor, title: "Set up your Mac",
                                 subtitle: "A few tools are needed, once.")
                    if !m.checked {
                        HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking your Mac…").foregroundStyle(.secondary) }
                    } else {
                        Card {
                            ForEach(Array(Requirement.allCases.enumerated()), id: \.element) { i, r in
                                RequirementLine(m: m, r: r)
                                if i < Requirement.allCases.count - 1 { Divider().padding(.leading, 56) }
                            }
                        }
                        .frame(maxWidth: 560)
                        if let busy = m.setupBusy {
                            HStack(spacing: 8) { ProgressView().controlSize(.small); Text(busy).foregroundStyle(.secondary) }.frame(maxWidth: 560, alignment: .leading)
                        }
                        if m.setupBusy != nil || m.log.length > 0 { LogDisclosure(m: m, open: $showLog).frame(maxWidth: 560) }   // nothing to show before the first install
                    }
                }
                .padding(margin)
                .frame(maxWidth: .infinity)
            }
            Footer {
                Button("Check Again") { m.refreshSetup() }.disabled(m.setupBusy != nil)
            } trailing: {
                Button("Continue") { m.step = .game }
                    .help("Go on to choosing your game (Return)")
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(!m.setupReady)
            }
        }
        .onChange(of: m.setupBusy) { _, busy in if busy != nil { showLog = true } }
    }
}

struct RequirementLine: View {
    @ObservedObject var m: BuilderModel
    let r: Requirement
    var body: some View {
        let row = m.row(r)
        HStack(spacing: 12) {
            Image(systemName: row.ok ? "checkmark.circle.fill" : "circle.dashed")
                .font(.system(size: 22)).foregroundStyle(row.ok ? Color.green : Color.secondary)
                .frame(width: 32).accessibilityLabel(row.ok ? "Ready" : "Not ready")
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(.headline)
                Text(row.detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let b = row.button { Button(b) { m.perform(r) }.disabled(!row.enabled) }
            else if !row.ok && m.setupBusy != nil { ProgressView().controlSize(.small) }
        }
        .padding(12)
    }
}

// MARK: - 2. Game

struct GameScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var targeted = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: margin) {
                    ScreenHeader(image: "shippingbox", tint: .accentColor, title: "Choose your game",
                                 subtitle: "Pick the folder with your copy of Ocarina of Time (.nup or .nsp files).")
                    if m.folder.isEmpty { DropZone(m: m, targeted: targeted) } else { ChosenFolder(m: m) }
                    if !m.forecast.isEmpty && m.folderProblem == nil { ForecastCard(all: m.forecast) }
                    Card {
                        Fact(symbol: "clock", text: m.forecastTime ?? "The first build takes about 1 h 15 on an M3 Pro. Later builds are faster.")
                        Divider().padding(.leading, 44)
                        if m.onBattery {
                            Fact(symbol: "battery.25percent", text: "Your Mac is on its battery. Plug it in before you start.", tint: .orange)
                        } else {
                            Fact(symbol: "bolt.fill", text: "Keep your Mac plugged in and this window open.")
                        }
                        Divider().padding(.leading, 44)
                        if m.diskLow {
                            Fact(symbol: "exclamationmark.triangle.fill", text: "\(m.diskName.isEmpty ? "This disk" : "\"\(m.diskName)\"") has \(m.diskFreeText) free, and the build needs 60 GB. Free some space or choose another disk.", tint: .orange,
                                 button: ("Choose Folder…", { m.chooseFolder() }))
                        } else if m.diskFree != nil {
                            Fact(symbol: "internaldrive", text: "The build needs 60 GB. \(m.diskName.isEmpty ? "This disk" : "\"\(m.diskName)\"") has \(m.diskFreeText) free.")
                        } else {
                            Fact(symbol: "internaldrive", text: "The build needs 60 GB of free space.")
                        }
                    }
                    .frame(maxWidth: 560)
                }
                .padding(margin)
                .frame(maxWidth: .infinity)
            }
            Footer {
                Button("Back") { m.step = .setup }
            } trailing: {
                Button("Build My Local Game") { m.startBuild() }
                    .help("Start building the game on this Mac (Return)")
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(m.folderProblem != nil || !m.setupReady)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
            guard let p = providers.first else { return false }
            _ = p.loadObject(ofClass: URL.self) { url, _ in if let url = url { DispatchQueue.main.async { m.drop(url) } } }
            return true
        }
        .onAppear { m.refreshSetup(); m.refreshForecast(); m.refreshPower(); m.refreshDisk() }
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { _ in m.refreshPower(); m.refreshDisk() }   // a plug pulled or a file deleted shows without leaving the screen
    }
}

// What the next build will reuse and what it will make again, from the earlier build's files (scripts/bowshot_forecast.py). A forecast: the build itself says what it did
struct ForecastCard: View {
    let all: [ForecastRow]
    private var rows: [ForecastRow] { all.filter { ["reuse", "redo", "new"].contains($0.state) } }   // a row the build decides later says nothing yet

    private func symbol(_ state: String) -> (name: String, color: Color, label: String) {
        switch state {
        case "reuse": return ("checkmark.circle.fill", .green, "Kept")
        case "redo": return ("arrow.triangle.2.circlepath.circle.fill", .orange, "Built again")
        case "new": return ("plus.circle.fill", .blue, "Built")
        default: return ("questionmark.circle", .secondary, "Decided later")
        }
    }

    var body: some View {
        if !rows.isEmpty { content }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Since your last build").font(.headline)
            Card {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    let s = symbol(r.state)
                    HStack(spacing: 12) {
                        Image(systemName: s.name).font(.system(size: 18)).foregroundStyle(s.color).frame(width: 32).accessibilityLabel(s.label)
                        Text(r.title).font(.callout)
                        Spacer(minLength: 8)
                        Text(s.label).font(.callout).foregroundStyle(s.color)
                    }
                    .help(r.detail)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                    if i < rows.count - 1 { Divider().padding(.leading, 56) }
                }
            }
        }
        .frame(maxWidth: 560, alignment: .leading)
    }
}

// Every step of the build with what became of it: reused (its inputs were as at the last build), made, or failed, with the time it took
struct StageList: View {
    @ObservedObject var m: BuilderModel

    private func look(_ s: StageState) -> (name: String, color: Color, label: String) {
        switch s {
        case .running: return ("circle.dotted", .accentColor, "Running")
        case .reused: return ("checkmark.circle.fill", .green, "Reused")
        case .rebuilt: return ("checkmark.circle.fill", .green, "Made")
        case .failed: return ("xmark.octagon.fill", .red, "Failed")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(m.notices.enumerated()), id: \.offset) { _, n in
                Label(n, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !m.stages.isEmpty {
                Card {
                    ForEach(Array(m.stages.enumerated()), id: \.element.id) { i, s in
                        let l = look(s.state)
                        HStack(spacing: 10) {
                            Image(systemName: l.name).foregroundStyle(l.color).frame(width: 22).accessibilityLabel(l.label)
                            Text(s.name).font(.callout)
                            Spacer(minLength: 8)
                            Text(s.state == .reused ? "reused" : s.state == .running ? "running" : "\(m.clock(Double(s.seconds)))")
                                .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .help(s.summary)
                        .accessibilityElement(children: .combine)
                        if i < m.stages.count - 1 { Divider().padding(.leading, 44) }
                    }
                }
            }
        }
        .frame(maxWidth: 560, alignment: .leading)
    }
}

struct DropZone: View {
    @ObservedObject var m: BuilderModel
    let targeted: Bool
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "folder").font(.system(size: 26)).foregroundStyle(.secondary).accessibilityHidden(true)
            Text("Drop your game folder here").font(.headline)
            Button("Choose Folder…") { m.chooseFolder() }
        }
        .frame(maxWidth: 560, minHeight: 130)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(targeted ? Color.accentColor.opacity(0.12) : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(targeted ? Color.accentColor : Color(nsColor: .tertiaryLabelColor), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
    }
}

struct ChosenFolder: View {
    @ObservedObject var m: BuilderModel
    var body: some View {
        let problem = m.folderProblem
        Card {
            HStack(spacing: 12) {
                Image(systemName: problem == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 22)).foregroundStyle(problem == nil ? Color.green : Color.orange)
                    .frame(width: 32).accessibilityLabel(problem == nil ? "Game found" : "Problem")
                VStack(alignment: .leading, spacing: 2) {
                    Text(problem == nil ? m.gameFiles : "This folder cannot be used").font(.headline).lineLimit(1).truncationMode(.middle)
                    Text(problem ?? (m.folder as NSString).abbreviatingWithTildeInPath).font(.callout).foregroundStyle(.secondary)
                        .lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button("Change…") { m.chooseFolder() }
            }
            .padding(12)
        }
        .frame(maxWidth: 560)
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: m.folder)]) }
            Button("Copy Path") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(m.folder, forType: .string) }
        }
    }
}

struct Fact: View {
    let symbol: String
    let text: String
    var tint: Color = .secondary         // orange for a warning
    var button: (title: String, run: () -> Void)?   // what the player can do about it
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(tint).frame(width: 32).accessibilityHidden(true)
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let button { Button(button.title, action: button.run) }
        }
        .padding(12)
    }
}

// MARK: - 3. Build

struct BuildScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var showLog = false
    @State private var confirmStop = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: margin) {
                    if m.failed {
                        ScreenHeader(image: "exclamationmark.octagon.fill", tint: .red, title: "The build stopped",
                                     subtitle: m.failure.isEmpty ? "Something went wrong. The details below say what." : m.failure)
                    } else {
                        ScreenHeader(image: "hammer", tint: .accentColor, title: "Building your game",
                                     subtitle: "This runs on your Mac and can take a long while. Keep it plugged in and this window open.")
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(m.stageTitle).font(.headline)
                                Spacer()
                                Text(m.stageIndex).font(.callout).foregroundStyle(.secondary)
                            }
                            ProgressView(value: m.fraction).progressViewStyle(.linear)
                                .accessibilityLabel("Build progress").accessibilityValue("\(Int(m.fraction * 100)) percent")
                            HStack(alignment: .firstTextBaseline) {
                                Text(m.stageDetail.isEmpty ? " " : m.stageDetail).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                                Spacer()
                                Text("\(Int(m.fraction * 100)) % · \(m.clock(m.elapsed)) elapsed").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            if !m.totalLeft.isEmpty {
                                Text("Whole build: \(m.totalLeft) (estimate)").font(.callout).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: 560)
                        if m.onBattery {
                            Label("Your Mac is running on its battery. Plug it in: the build uses a lot of power.", systemImage: "battery.25percent")
                                .font(.callout).foregroundStyle(.orange).frame(maxWidth: 560, alignment: .leading)
                        } else {
                            Label("The Mac stays awake while the build runs. The screen can still turn off.", systemImage: "moon.zzz")
                                .font(.callout).foregroundStyle(.secondary).frame(maxWidth: 560, alignment: .leading)
                        }
                    }
                    if m.failed, let advice = m.advice {
                        Card { Fact(symbol: "lightbulb", text: advice.text, button: (advice.button, advice.go)) }.frame(maxWidth: 560)
                    }
                    if !m.stages.isEmpty || !m.notices.isEmpty { StageList(m: m) }
                    LogDisclosure(m: m, open: $showLog, height: m.failed ? 220 : 160).frame(maxWidth: 560)
                }
                .padding(margin)
                .frame(maxWidth: .infinity)
            }
            if m.failed {
                Footer {
                    HStack {
                        Button("Back to Game") { m.buildAgain() }
                        Button(m.reportCopied ? "Report Copied" : "Copy Report") { m.copyReport() }
                            .help("Copy the versions, your Mac's model, the step and the end of the log. Your home folder and game folder are replaced by placeholders.")
                    }
                } trailing: {
                    HStack {
                        Button("Report on GitHub…") { m.reportOnGitHub() }
                            .help("Open a new issue on GitHub and copy the report: paste it into the issue")
                        Button("Try Again") { m.startBuild() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    }
                }
            } else {
                Footer {
                    Text("Closing the window also stops the build, after asking.").font(.callout).foregroundStyle(.secondary)
                } trailing: {
                    Button(m.stopping ? "Stopping…" : "Stop Build…") { confirmStop = true }
                        .disabled(m.stopping)
                        .help("Stop the build. The steps that are finished are kept (⌘.)")
                }
            }
        }
        .confirmationDialog("Stop the build?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Stop Build", role: .destructive) { m.stopBuildFromButton() }
            Button("Keep Building", role: .cancel) {}
        } message: {
            Text("The steps that are finished are kept, and your next build starts from there.")
        }
        .onChange(of: m.failed) { _, failed in if failed { showLog = true } }
    }
}

// MARK: - 4. Done

struct DoneScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var showSteps = false
    @State private var confirmDelete = false
    private func size(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
            ScrollView {   // the list of steps opens: the screen scrolls when it no longer fits
            VStack(spacing: margin) {
                Spacer(minLength: 0)
                ScreenHeader(image: "checkmark.seal.fill", tint: .green, title: "Your game is ready",
                             subtitle: m.doneSubtitle + " " + "Built in \(m.clock(m.finishedIn)).")
                Card {
                    Fact(symbol: "lock.fill", text: "The app contains your game. Keep it private.")
                    if m.installState != .current {
                        Divider().padding(.leading, 44)
                        Fact(symbol: "arrow.down.app", text: "Move it to Applications, or play it where it is.")
                    }
                    Divider().padding(.leading, 44)
                    Fact(symbol: "hand.raised", text: "If your Mac blocks the first launch, click Open Anyway in System Settings → Privacy & Security.")
                    if !m.freed.isEmpty {
                        Divider().padding(.leading, 44)
                        Fact(symbol: "trash", text: "Freed \(m.freed)")
                    }
                    if m.cacheBytes > 0 {
                        Divider().padding(.leading, 44)
                        Fact(symbol: "internaldrive", text: "Build caches: \(size(m.cacheBytes)). They only speed up your next build.",
                             button: (m.freeingCaches ? "Deleting…" : "Delete Caches…", { if !m.freeingCaches { confirmDelete = true } }))
                    } else if m.cachesFreed > 0 {
                        Divider().padding(.leading, 44)
                        Fact(symbol: "checkmark.circle", text: "Build caches deleted: \(size(m.cachesFreed)) freed.")
                    }
                }
                .frame(maxWidth: 560)
                if m.installState == .different || m.installState == .absent {
                    VStack(spacing: 6) {
                        if !m.installNote.isEmpty { Text(m.installNote).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                        Button(m.installing ? "Copying…" : (m.installState == .different ? "Replace in Applications" : "Copy to Applications")) { m.replaceInApplications() }
                            .disabled(m.installing)
                    }.frame(maxWidth: 560)
                }
                if !m.stages.isEmpty {
                    ClickDisclosure(title: "\(m.reusedCount) steps reused, \(m.rebuiltCount) made", isExpanded: $showSteps) { StageList(m: m).padding(.top, 6) }
                        .frame(maxWidth: 560, alignment: .leading)
                }
                Spacer(minLength: 0)
            }
            .padding(margin)
            .frame(maxWidth: .infinity, minHeight: geo.size.height)   // centred while it fits
            }
            }
            Footer {
                Button("Build Again") { m.buildAgain() }
            } trailing: {
                HStack {
                    Button("Show in Finder") { m.showApp() }
                    Button("Open Game") { m.openGame() }
                        .help("Open the game from this build (Return)").buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                }
            }
        }
        .onAppear { m.checkInstall(); m.measureCaches() }
        .alert("Delete the build caches?", isPresented: $confirmDelete) {
            Button("Keep Caches", role: .cancel) {}
            Button("Delete Anyway", role: .destructive) { m.deleteCaches() }
        } message: {
            Text("Not recommended. Your next build, such as after a Bowshot update, would compile everything again and take as long as the first one. Delete them only if you need the \(size(m.cacheBytes)).")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in m.checkInstall() }   // a drag into Applications, made in Finder, shows when the window is back
    }
}
