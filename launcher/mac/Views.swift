// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI

// The builder is a guided flow of four screens (Your Mac, Game, Build, Done): a step bar on top, one screen, and its actions at the foot.
// System controls on the settings window's look (dm/mac/Launcher.swift): a darker page, cards that stand out by colour, System Settings tiles; 20 pt margins, 8 pt between related things.
let margin: CGFloat = 20

struct ContentView: View {
    @ObservedObject var m: BuilderModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            StepBar(current: m.step).padding(.horizontal, margin).padding(.top, 4).padding(.bottom, 14)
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
        .background(Color(nsColor: Look.page))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: m.step)
        .sheet(isPresented: Binding(get: { m.updater != nil }, set: { if !$0 { m.updater?.cancel(); m.updater = nil } })) {
            if let u = m.updater { UpdateSheet(u: u, busy: m.busy, quit: m.quitForUpdate) { m.updater = nil }.bowshotControls() }
        }
    }
}

// A newer Bowshot is out: a strip under the step bar, on every screen, with the release's tile, the versions, the link to the release page, Later (hidden until the next start)
// and Update… (the update window; off while a build runs). Its buttons stay separate for VoiceOver and the keyboard
struct UpdateBanner: View {
    let release: UpdateCheck.Release
    let canUpdate: Bool
    let update: () -> Void
    let later: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Tile(symbol: "arrow.down", color: .accentColor, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Bowshot \(release.version) is available").fontWeight(.semibold)
                    HStack(spacing: 4) {
                        if let current = UpdateCheck.runningVersion { Text("You have \(current).").foregroundStyle(.secondary); Text("·").foregroundStyle(.tertiary).accessibilityHidden(true) }
                        Link("View the Release", destination: release.url).buttonStyle(.link).pointerStyle(.link)
                            .help("Open the release page of Bowshot \(release.version) in your browser")
                    }
                    .font(.subheadline)
                }
                Spacer(minLength: 12)
                Button("Later", action: later).buttonStyle(.borderless).foregroundStyle(.secondary)
                    .help("Hide this until Bowshot opens again")
                if release.zip != nil, release.sums != nil {
                    Button("Update…", action: update).disabled(!canUpdate)
                        .help(canUpdate ? "Download Bowshot \(release.version) and install it next to this one" : "Wait for the build to finish, then update")
                }
            }
            .padding(.horizontal, margin).padding(.vertical, 10)
            .background(Color.accentColor.opacity(0.08))
            Divider()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bowshot \(release.version) is available")
    }
}

// MARK: - Look

/// The builder's colours, shared with the game app's settings window (dm/mac/Launcher.swift): a page a step darker than the system's window in dark mode, and cards that stand out from it by colour,
/// not by a border (the design system's page and surface tokens)
enum Look {
    static let page = NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.10, alpha: 1) : .windowBackgroundColor }
    /// A light tint over the page in dark mode, a light shade in light mode: the settings window's grouped cards look the same (a white card on the light page would not show)
    static let surface = NSColor(name: nil) { a in a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.165, alpha: 1) : NSColor(white: 0, alpha: 0.045) }
    static let column: CGFloat = 560   // every screen's content is one column this wide at most
}

/// A Mac System Settings tile: a white symbol on a rounded square in one colour, as the settings window's groups have
struct Tile: View {
    let symbol: String
    var color: Color = .gray
    var size: CGFloat = 24
    @Environment(\.appearsActive) private var active
    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous).fill(color.gradient))
            .saturation(active ? 1 : 0.4)   // custom chrome dims with the window, like the system's
            .accessibilityHidden(true)
    }
}

// MARK: - Step bar

struct StepBar: View {
    let current: Step
    @Environment(\.appearsActive) private var appearsActive
    var body: some View {
        HStack(spacing: 10) {
            ForEach(Step.allCases, id: \.rawValue) { s in
                let done = s.rawValue < current.rawValue, now = s == current
                HStack(spacing: 8) {
                    ZStack {
                        Circle().fill(done || now ? Color.accentColor : Color.clear)
                        if !(done || now) { Circle().strokeBorder(Color(nsColor: .tertiaryLabelColor), lineWidth: 1.5) }
                        if done {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                        } else {
                            Text("\(s.rawValue + 1)").font(.caption.weight(.semibold))
                        }
                    }
                    .foregroundStyle(done || now ? Color(nsColor: .alternateSelectedControlTextColor) : Color.secondary)   // the system text colour on an accent fill
                    .frame(width: 22, height: 22)
                    Text(s.title).fontWeight(now ? .semibold : .regular).foregroundStyle(now ? .primary : .secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Step \(s.rawValue + 1), \(s.title)" + (now ? ", current" : done ? ", done" : ""))
                if s != Step.allCases.last {
                    Capsule().fill(done ? Color.accentColor.opacity(0.6) : Color(nsColor: .separatorColor)).frame(height: 2).frame(maxWidth: .infinity)
                }
            }
        }
        .opacity(appearsActive ? 1 : 0.6)
    }
}

// MARK: - Shared parts

/// A screen's head: its tile, its title and one sentence. Left-aligned on the screen's column, as a Mac sheet or settings pane is
struct ScreenHeader: View {
    let image: String
    let tint: Color
    let title: String
    let subtitle: String
    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Tile(symbol: image, color: tint, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.title2.weight(.semibold))
                Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: Look.column)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A group's heading above a card, as the settings window has
struct CardHeading: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.headline)
            Spacer()
            if let trailing { Text(trailing).font(.subheadline).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 4)
        .accessibilityAddTraits(.isHeader)
    }
}

// The actions of a screen, at its foot: the secondary ones on the left, the main one on the right, large as the settings window's Play
struct Footer<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 8) { leading; Spacer(); trailing }
                .controlSize(.large)
                .padding(.horizontal, margin).padding(.vertical, 14)
        }
    }
}

struct Card<Content: View>: View {
    var tint: Color? = nil   // the build's progress: the one card with the accent's tint, as the settings window's Quality
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(nsColor: Look.surface)))
            .overlay { if let tint { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.10)).allowsHitTesting(false) } }
            .frame(maxWidth: Look.column)
    }
}

/// The line between two rows of a card, from the text's edge (after the row's tile)
struct RowDivider: View {
    var inset: CGFloat = 48
    var body: some View { Divider().padding(.leading, inset) }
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

extension BuilderModel {
    /// "1 step reused, 5 made"
    var stepsSummary: String { "\(reusedCount) step\(reusedCount == 1 ? "" : "s") reused, \(rebuiltCount) made" }
}

// MARK: - 1. Your Mac

/// One screen's column, scrolled when the window is short; centred across the window
struct ScreenColumn<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(spacing: margin) { content }
                .padding(.horizontal, margin).padding(.top, 28).padding(.bottom, margin)
                .frame(maxWidth: .infinity)
        }
    }
}

struct SetupScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var showLog = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenColumn {
                ScreenHeader(image: "wrench.and.screwdriver.fill", tint: .accentColor, title: "Set up your Mac",
                             subtitle: "A few tools are needed to build the game, once.")
                if !m.checked {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Checking your Mac…").foregroundStyle(.secondary) }
                        .frame(maxWidth: Look.column, alignment: .leading)
                } else {
                    Card {
                        ForEach(Array(Requirement.allCases.enumerated()), id: \.element) { i, r in
                            RequirementLine(m: m, r: r)
                            if i < Requirement.allCases.count - 1 { RowDivider() }
                        }
                    }
                    if let busy = m.setupBusy {
                        HStack(spacing: 8) { ProgressView().controlSize(.small); Text(busy).foregroundStyle(.secondary) }.frame(maxWidth: Look.column, alignment: .leading)
                    }
                    if m.setupBusy != nil || m.log.length > 0 { LogDisclosure(m: m, open: $showLog).frame(maxWidth: Look.column) }   // nothing to show before the first install
                }
            }
            Footer {
                Button("Check Again") { m.refreshSetup() }.disabled(m.setupBusy != nil)
            } trailing: {
                Button("Continue") { m.step = .game }
                    .help("Go on to choosing your game (Return)")
                    .buttonStyle(.bsProminent).keyboardShortcut(.defaultAction).disabled(!m.setupReady)
            }
        }
        .onChange(of: m.setupBusy) { _, busy in if busy != nil { showLog = true } }
    }
}

/// One requirement: its tile, what it is and its state, then on the right Installed with a check, or the button that installs it
struct RequirementLine: View {
    @ObservedObject var m: BuilderModel
    let r: Requirement
    private var tile: (String, Color) {
        switch r {
        case .memory: return ("memorychip.fill", .green)
        case .xcode: return ("hammer.fill", .blue)
        case .metal: return ("cpu.fill", .purple)
        case .tools: return ("shippingbox.fill", .orange)
        }
    }
    var body: some View {
        let row = m.row(r)
        HStack(spacing: 12) {
            Tile(symbol: tile.0, color: tile.1, size: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                Text(row.detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if let b = row.button { Button(b) { m.perform(r) }.disabled(!row.enabled) }
            else if !row.ok && m.setupBusy != nil { ProgressView().controlSize(.small) }
            else if row.ok {
                Label("Ready", systemImage: "checkmark.circle.fill").labelStyle(.iconOnly).font(.system(size: 18)).foregroundStyle(.green)
                    .help("Ready")
            } else {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 16)).foregroundStyle(.orange).accessibilityLabel("Not ready")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - 2. Game

struct GameScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var targeted = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenColumn {
                ScreenHeader(image: "gamecontroller.fill", tint: .green, title: "Choose your game",
                             subtitle: "The folder with your own copy of Ocarina of Time.")
                if m.folder.isEmpty { DropZone(m: m, targeted: targeted) } else { ChosenFolder(m: m) }
                if !m.forecast.isEmpty && m.folderProblem == nil { ForecastCard(all: m.forecast) }
                VStack(alignment: .leading, spacing: 6) {
                    CardHeading(title: "Before you start")
                    Card {
                        Fact(symbol: "clock.fill", color: .blue, text: m.forecastTime ?? "The first build takes about 1 h 15 on an M3 Pro. Later builds are faster.")
                        RowDivider()
                        if m.onBattery {
                            Fact(symbol: "battery.25percent", color: .orange, text: "Your Mac is on its battery. Plug it in before you start.", warning: true)
                        } else {
                            Fact(symbol: "bolt.fill", color: .yellow, text: "Keep your Mac plugged in and this window open.")
                        }
                        RowDivider()
                        if m.diskLow {
                            Fact(symbol: "externaldrive.fill", color: .orange, text: "\(m.diskName.isEmpty ? "This disk" : "\"\(m.diskName)\"") has \(m.diskFreeText) free, and the build needs 60 GB. Free some space or choose another disk.", warning: true,
                                 button: ("Choose Folder…", { m.chooseFolder() }))
                        } else if m.diskFree != nil {
                            Fact(symbol: "externaldrive.fill", color: .gray, text: "The build needs 60 GB. \(m.diskName.isEmpty ? "This disk" : "\"\(m.diskName)\"") has \(m.diskFreeText) free.")
                        } else {
                            Fact(symbol: "externaldrive.fill", color: .gray, text: "The build needs 60 GB of free space.")
                        }
                    }
                }
                .frame(maxWidth: Look.column)
            }
            Footer {
                Button("Back") { m.step = .setup }
            } trailing: {
                Button("Build My Local Game") { m.startBuild() }
                    .help("Start building the game on this Mac (Return)")
                    .buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
                    .disabled(m.folderProblem != nil || !m.setupReady || m.keysMissing)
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
            CardHeading(title: "Since your last build")
            Card {
                ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
                    let s = symbol(r.state)
                    HStack(spacing: 12) {
                        Image(systemName: s.name).font(.system(size: 16)).foregroundStyle(s.color).frame(width: 26).accessibilityHidden(true)
                        Text(r.title)
                        Spacer(minLength: 8)
                        Text(s.label).foregroundStyle(.secondary)
                    }
                    .help(r.detail)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                    if i < rows.count - 1 { RowDivider() }
                }
            }
        }
        .frame(maxWidth: Look.column, alignment: .leading)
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
                Label(n, systemImage: "info.circle").font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !m.stages.isEmpty {
                CardHeading(title: "Steps", trailing: m.stages.contains { $0.state == .running } ? nil : m.stepsSummary)
                Card {
                    ForEach(Array(m.stages.enumerated()), id: \.element.id) { i, s in
                        let l = look(s.state)
                        HStack(spacing: 12) {
                            if s.state == .running { ProgressView().controlSize(.small).frame(width: 26) }
                            else { Image(systemName: l.name).font(.system(size: 16)).foregroundStyle(l.color).frame(width: 26) }
                            Text(s.name)
                            Spacer(minLength: 8)
                            Text(s.state == .reused ? "Reused" : s.state == .running ? "Running" : "\(m.clock(Double(s.seconds)))")
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .help(s.summary)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(s.name), \(l.label)")
                        if i < m.stages.count - 1 { RowDivider() }
                    }
                }
            }
        }
        .frame(maxWidth: Look.column, alignment: .leading)
    }
}

struct DropZone: View {
    @ObservedObject var m: BuilderModel
    let targeted: Bool
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: targeted ? "folder.fill.badge.plus" : "folder.fill").font(.system(size: 34)).foregroundStyle(targeted ? Color.accentColor : Color.secondary)
                .accessibilityHidden(true)
            Text("Drop your game folder here").font(.headline)
            Text("It holds your game as .nup, .nsp, .nsz, .xci or .xcz files.").font(.subheadline).foregroundStyle(.secondary)
            Button("Choose Folder…") { m.chooseFolder() }.controlSize(.large).padding(.top, 4)
        }
        .padding(.vertical, 26)
        .frame(maxWidth: Look.column)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(targeted ? Color.accentColor.opacity(0.12) : Color(nsColor: Look.surface).opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(targeted ? Color.accentColor : Color(nsColor: .tertiaryLabelColor), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
    }
}

struct ChosenFolder: View {
    @ObservedObject var m: BuilderModel
    var body: some View {
        let problem = m.folderProblem
        Card {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: m.folder)).resizable().frame(width: 36, height: 36).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: problem == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(problem == nil ? Color.green : Color.orange)
                            .accessibilityLabel(problem == nil ? "Game found" : "Problem")
                        Text(problem == nil ? m.gameFiles : "This folder cannot be used").font(.headline).lineLimit(1).truncationMode(.middle)
                    }
                    Text(problem ?? (m.folder as NSString).abbreviatingWithTildeInPath).font(.subheadline).foregroundStyle(.secondary)
                        .lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button("Change…") { m.chooseFolder() }
            }
            .padding(12)
            if m.needsKeys && problem == nil {   // NSP and XCI files are encrypted: the player's own prod.keys, found or chosen, read with the game, so on its card
                RowDivider(inset: 60)
                HStack(spacing: 12) {
                    Tile(symbol: "key.fill", color: m.keysFile == nil ? .orange : .gray, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: m.keysFile == nil ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(m.keysFile == nil ? Color.orange : Color.green)
                                .accessibilityLabel(m.keysFile == nil ? "Missing" : "Keys found")
                            Text("prod.keys").font(.headline)
                        }
                        Text(m.keysFile.map { ($0 as NSString).abbreviatingWithTildeInPath } ?? "NSP and XCI files need the keys dumped from your own console.")
                            .font(.subheadline).foregroundStyle(.secondary).lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    Button(m.keysFile == nil ? "Choose…" : "Change…") { m.chooseKeys() }
                }
                .padding(12)
            }
        }
        .contextMenu {
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: m.folder)]) }
            Button("Copy Path") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(m.folder, forType: .string) }
        }
    }
}

/// One fact in a card: its tile, one sentence, and what the player can do about it
struct Fact: View {
    let symbol: String
    var color: Color = .gray
    let text: String
    var warning = false                  // the sentence is a problem: its tile is orange and the text stays primary
    var button: (title: String, run: () -> Void)?
    var body: some View {
        HStack(spacing: 12) {
            Tile(symbol: symbol, color: warning ? .orange : color, size: 26)
            Text(text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let button { Button(button.title, action: button.run) }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 3. Build

struct BuildScreen: View {
    @ObservedObject var m: BuilderModel
    @State private var showLog = false
    @State private var confirmStop = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenColumn {
                if m.failed {
                    ScreenHeader(image: "xmark", tint: .red, title: "The build stopped",
                                 subtitle: m.failure.isEmpty ? "Something went wrong. The details below say what." : m.failure)
                    if let advice = m.advice {
                        Card { Fact(symbol: "lightbulb.fill", color: .yellow, text: advice.text, button: (advice.button, advice.go)) }
                    }
                } else {
                    ScreenHeader(image: "hammer.fill", tint: .accentColor, title: "Building your game",
                                 subtitle: "This runs on your Mac and takes a while. Keep it plugged in and this window open.")
                    Card(tint: .accentColor) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(m.stageTitle).font(.headline)
                                Spacer()
                                Text(m.stageIndex).foregroundStyle(.secondary)
                            }
                            ProgressView(value: m.fraction).progressViewStyle(.linear)
                                .accessibilityLabel("Build progress").accessibilityValue("\(Int(m.fraction * 100)) percent")
                            HStack(alignment: .firstTextBaseline) {
                                Text(m.stageDetail.isEmpty ? " " : m.stageDetail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                                Spacer()
                                Text("\(Int(m.fraction * 100)) %").font(.subheadline.monospacedDigit().weight(.semibold))
                            }
                            Divider()
                            HStack(spacing: 16) {
                                Label("\(m.clock(m.elapsed)) elapsed", systemImage: "clock").monospacedDigit()
                                if !m.totalLeft.isEmpty { Label("Whole build: \(m.totalLeft)", systemImage: "hourglass").help("An estimate from your earlier builds") }
                                Spacer()
                            }
                            .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(14)
                    }
                    if m.onBattery {
                        Label("Your Mac is running on its battery. Plug it in: the build uses a lot of power.", systemImage: "battery.25percent")
                            .font(.subheadline).foregroundStyle(.orange).frame(maxWidth: Look.column, alignment: .leading)
                    } else {
                        Label("The Mac stays awake while the build runs. The screen can still turn off.", systemImage: "moon.zzz.fill")
                            .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: Look.column, alignment: .leading)
                    }
                }
                if !m.stages.isEmpty || !m.notices.isEmpty { StageList(m: m) }
                LogDisclosure(m: m, open: $showLog, height: m.failed ? 220 : 160).frame(maxWidth: Look.column)
            }
            if m.failed {
                Footer {
                    Button("Back to Game") { m.buildAgain() }
                    Button(m.reportCopied ? "Report Copied" : "Copy Report") { m.copyReport() }
                        .help("Copy the versions, your Mac's model, the step and the end of the log. Your home folder and game folder are replaced by placeholders.")
                } trailing: {
                    Button("Report on GitHub…") { m.reportOnGitHub() }
                        .help("Open a new issue on GitHub and copy the report: paste it into the issue")
                    Button("Try Again") { m.startBuild() }.buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
                }
            } else {
                Footer {
                    Text("Closing the window also stops the build, after asking.").font(.subheadline).foregroundStyle(.secondary)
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
    /// The game app's own icon once it exists, else the icon a build gives a game without one
    private var gameIcon: NSImage {
        if let app = m.builtApp, FileManager.default.fileExists(atPath: app.path) { return NSWorkspace.shared.icon(forFile: app.path) }
        if let url = Bundle.main.resourceURL?.appendingPathComponent("engine/launcher/mac/GameAppIcon.png"), let image = NSImage(contentsOf: url) { return image }
        return NSApp.applicationIconImage
    }
    var body: some View {
        VStack(spacing: 0) {
            ScreenColumn {
                VStack(spacing: 10) {
                    ZStack(alignment: .bottomTrailing) {
                        Image(nsImage: gameIcon).resizable().frame(width: 96, height: 96)
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 30)).symbolRenderingMode(.palette).foregroundStyle(.white, .green)
                            .background(Circle().fill(Color(nsColor: Look.page)).padding(-2))
                            .offset(x: 4, y: 4)
                    }
                    .accessibilityHidden(true)
                    Text("Your game is ready").font(.title.weight(.semibold)).padding(.top, 6)
                    Text(m.doneSubtitle).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    Text("Built in \(m.clock(m.finishedIn)).").font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: 480)
                if m.installState == .different || m.installState == .absent {
                    VStack(spacing: 6) {
                        Button { m.replaceInApplications() } label: {
                            Label(m.installing ? "Copying…" : (m.installState == .different ? "Replace in Applications" : "Copy to Applications"), systemImage: "arrow.down.app")
                        }
                        .controlSize(.large).disabled(m.installing)
                        if !m.installNote.isEmpty { Text(m.installNote).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                    }
                    .frame(maxWidth: Look.column)
                }
                Card {
                    Fact(symbol: "lock.fill", color: .blue, text: "The app contains your game. Keep it private.")
                    RowDivider()
                    Fact(symbol: "hand.raised.fill", color: .gray, text: "If your Mac blocks the first launch, click Open Anyway in System Settings › Privacy & Security.")
                    if !m.freed.isEmpty {
                        RowDivider()
                        Fact(symbol: "trash.fill", color: .gray, text: "Freed \(m.freed)")
                    }
                    if m.cacheBytes > 0 {
                        RowDivider()
                        Fact(symbol: "internaldrive.fill", color: .gray, text: "Build caches: \(size(m.cacheBytes)). They only speed up your next build.",
                             button: (m.freeingCaches ? "Deleting…" : "Delete Caches…", { if !m.freeingCaches { confirmDelete = true } }))
                    } else if m.cachesFreed > 0 {
                        RowDivider()
                        Fact(symbol: "checkmark", color: .green, text: "Build caches deleted: \(size(m.cachesFreed)) freed.")
                    }
                }
                if !m.stages.isEmpty {
                    ClickDisclosure(title: m.stepsSummary, isExpanded: $showSteps) { StageList(m: m).padding(.top, 6) }
                        .frame(maxWidth: Look.column, alignment: .leading)
                }
            }
            Footer {
                Button("Build Again") { m.buildAgain() }
            } trailing: {
                Button("Show in Finder") { m.showApp() }
                Button("Open Game") { m.openGame() }
                    .help("Open the game from this build (Return)").buttonStyle(.bsProminent).keyboardShortcut(.defaultAction)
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
