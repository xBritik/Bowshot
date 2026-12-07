// Bowshot: parts of the Mac settings window that sit beside the game's own rows (Launcher.swift): the search field, the list of earlier saves with its restore, and the line that names
// the connected controller. Nothing here asks the player for a permission: it reads the settings, the save folders of the app's own Application Support and the pads the system already lists.
import AppKit
import GameController
import SwiftUI

// MARK: - Search

enum SearchMatch {
    /// Case and accents do not count
    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) }

    /// Every word of the query is somewhere in the fields (a prefix of a word, or inside one)
    static func matches(_ query: String, in fields: [String]) -> Bool {
        let words = fold(query).split(whereSeparator: { $0.isWhitespace })
        guard !words.isEmpty else { return false }
        let text = fold(fields.joined(separator: " "))
        return words.allSatisfy { text.contains($0) }
    }
}

extension Notification.Name { static let launcherFindSetting = Notification.Name("bowshot.launcher.findSetting") }

/// A field of the page's own, not .searchable: this window has no toolbar for the system's search field to live in
struct SettingsSearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Search settings", text: $text)
                .textFieldStyle(.plain)
                .focused(focused)
                .onExitCommand { text = ""; focused.wrappedValue = false }
                .accessibilityLabel("Search settings")
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).help("Clear the search").accessibilityLabel("Clear the search")
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}

// MARK: - Earlier saves

/// One backup of the save the game or the cloud sync made (save_sync.c: <save>-backups/<date> <side>), or the one this window makes before it puts another back
struct SaveBackup: Identifiable, Equatable {
    let url: URL
    let date: Date
    let side: String          // start, local, cloud, or "before restore"
    var files = 0
    var bytes: Int64 = 0
    var id: String { url.lastPathComponent }
    /// What the copy is, in the player's words
    var kind: String {
        switch side {
        case "start": return "Made when the game started"
        case "local": return "This Mac's save, replaced by a cloud sync"
        case "cloud": return "The iCloud save, replaced by a cloud sync"
        default: return "Kept before a restore"
        }
    }
    var empty: Bool { files == 0 }
}

enum SaveBackups {
    enum Failure: LocalizedError {
        case noSave, copy(String)
        var errorDescription: String? {
            switch self {
            case .noSave: return "This window does not know where the game's save is."
            case .copy(let why): return why
            }
        }
    }

    /// The save as launcher.c names it (DM_SAVE, set before the window); its copies are beside it, in <save>-backups
    static var save: String? { getenv("DM_SAVE").map { String(cString: $0) } }
    static var folder: URL? { save.map { URL(fileURLWithPath: $0 + "-backups") } }

    private static let stamp: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"; return f
    }()

    /// "2026-12-02 19.51.38 start", "... local 2": the date, then the side, then a number when two copies had the same second. Anything else in the folder is the player's own and is left out
    static func parse(_ name: String) -> (date: Date, side: String)? {
        guard name.count > 20, let date = stamp.date(from: String(name.prefix(19))), name.dropFirst(19).first == " " else { return nil }
        var side = String(name.dropFirst(20))
        if let sp = side.lastIndex(of: " "), side[side.index(after: sp)...].allSatisfy(\.isNumber), !side[side.index(after: sp)...].isEmpty { side = String(side[..<sp]) }
        guard ["start", "local", "cloud", "before restore"].contains(side) else { return nil }
        return (date, side)
    }

    private static func count(_ url: URL) -> (files: Int, bytes: Int64) {
        guard let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else { return (0, 0) }
        var files = 0, bytes: Int64 = 0
        for case let u as URL in walk {
            guard let v = try? u.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), v.isRegularFile == true else { continue }
            files += 1; bytes += Int64(v.fileSize ?? 0)
        }
        return (files, bytes)
    }

    /// The copies, the newest first
    static func list(in folder: URL? = SaveBackups.folder) -> [SaveBackup] {
        guard let folder, let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        return names.compactMap { name -> SaveBackup? in
            guard let p = parse(name) else { return nil }
            let url = folder.appendingPathComponent(name)
            var b = SaveBackup(url: url, date: p.date, side: p.side)
            let a = count(url.appendingPathComponent("save")), d = count(url.appendingPathComponent("save_device"))
            b.files = a.files + d.files; b.bytes = a.bytes + d.bytes
            return b
        }.sorted { ($0.date, $0.id) > ($1.date, $1.id) }
    }

    /// The four things a save is made of, as a backup holds them and as the game finds them: the save folder, the device save folder, and their size records
    private static func items(_ live: String) -> [(name: String, live: URL, folder: Bool)] {
        [("save", URL(fileURLWithPath: live), true), ("save_device", URL(fileURLWithPath: live + "_device"), true),
         ("save.size", URL(fileURLWithPath: live + ".size"), false), ("save_device.size", URL(fileURLWithPath: live + "_device.size"), false)]
    }

    /// Puts a copy back as the save. The save that is there now is first kept as "<date> before restore", so the restore can be undone with this same window. Every new file is
    /// made beside the old one before anything is swapped: a failure while copying changes nothing, and one while swapping puts back what was already swapped
    @discardableResult
    static func restore(_ backup: SaveBackup, now: Date = Date()) throws -> URL {
        let fm = FileManager.default
        guard let live = save, let root = folder else { throw Failure.noSave }
        let todo = items(live)
        do {
            // 1. the save as it is now, kept
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            let stage = root.appendingPathComponent(".restore-stage-\(getpid())")
            try? fm.removeItem(at: stage)
            try fm.createDirectory(at: stage, withIntermediateDirectories: true)
            for i in todo where fm.fileExists(atPath: i.live.path) { try fm.copyItem(at: i.live, to: stage.appendingPathComponent(i.name)) }
            var kept = root.appendingPathComponent(stamp.string(from: now) + " before restore"), n = 1
            while fm.fileExists(atPath: kept.path) { n += 1; kept = root.appendingPathComponent(stamp.string(from: now) + " before restore \(n)") }
            try fm.moveItem(at: stage, to: kept)
            // 2. the copy's files, made beside the live ones
            var made: [(live: URL, new: URL, old: URL)] = []
            for i in todo {
                let new = URL(fileURLWithPath: i.live.path + ".restore-new"), old = URL(fileURLWithPath: i.live.path + ".restore-old")
                try? fm.removeItem(at: new); try? fm.removeItem(at: old)
                let source = backup.url.appendingPathComponent(i.name)
                if fm.fileExists(atPath: source.path) { try fm.copyItem(at: source, to: new) }
                else if i.folder { try fm.createDirectory(at: new, withIntermediateDirectories: true) }   // the copy held no files there: the save has none
                else { continue }   // a size record the copy does not have: the live one goes
                made.append((i.live, new, old))
            }
            // 3. the swap
            var swapped: [(live: URL, old: URL)] = []
            do {
                for i in todo {
                    let m = made.first { $0.live == i.live }
                    let had = fm.fileExists(atPath: i.live.path)
                    let old = URL(fileURLWithPath: i.live.path + ".restore-old")
                    if had { try fm.moveItem(at: i.live, to: old) }
                    swapped.append((i.live, old))
                    if let m { try fm.moveItem(at: m.new, to: i.live) }
                }
            } catch {
                for s in swapped.reversed() {
                    try? fm.removeItem(at: s.live)
                    if fm.fileExists(atPath: s.old.path) { try? fm.moveItem(at: s.old, to: s.live) }
                }
                for m in made { try? fm.removeItem(at: m.new) }
                throw error
            }
            for s in swapped { try? fm.removeItem(at: s.old) }
            return kept
        } catch let e as Failure { throw e }
        catch { throw Failure.copy("The save could not be put back: \(error.localizedDescription). The save you had is unchanged.") }
    }

    static func syncIsOn() -> Bool { SaveSyncReport.syncEnabled(SaveCheck.effectiveFolder()) }
}

struct SaveBackupsSection: View {
    @State private var backups = SaveBackups.list()
    @State private var showing = false
    @State private var message: String?

    var body: some View {
        if !backups.isEmpty || message != nil {
            Section {
                LabeledContent("Backups") {
                    HStack(spacing: 8) {
                        Text(backups.count == 1 ? "1 backup" : "\(backups.count) backups").foregroundStyle(.secondary)
                        Button("Restore…") { showing = true }.disabled(backups.isEmpty)
                    }
                }
                if let message { Text(message).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            } header: {
                GroupLabel("Save backups")
            } footer: {
                Text("The game keeps a backup of your save each time it starts. Choose one to restore: the save you have now is kept first, as a backup.")
            }
            .sheet(isPresented: $showing) {
                SaveBackupsSheet(backups: backups) { outcome in
                    showing = false
                    backups = SaveBackups.list()
                    if let outcome { message = outcome }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in backups = SaveBackups.list() }
        }
    }
}

struct SaveBackupsSheet: View {
    let backups: [SaveBackup]
    let done: (String?) -> Void
    @State private var selection: String?
    @State private var confirm = false
    @State private var failure: String?

    private var chosen: SaveBackup? { backups.first { $0.id == selection } }

    private func size(_ b: SaveBackup) -> String {
        b.empty ? "No save files" : "\(b.files) file\(b.files == 1 ? "" : "s"), \(ByteCountFormatter.string(fromByteCount: b.bytes, countStyle: .file))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Restore a Backup").font(.title3.weight(.semibold))
            Text("The newest backup is first. Choose the one to restore.").foregroundStyle(.secondary)
            List(backups, selection: $selection) { b in
                VStack(alignment: .leading, spacing: 2) {
                    Text(b.date, format: .dateTime.day().month().year().hour().minute()).font(.body)
                    Text("\(b.kind) · \(size(b))").font(.callout).foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
                .tag(b.id)
                .opacity(b.empty ? 0.5 : 1)
            }
            .frame(minHeight: 200)
            if let failure { Text(failure).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Button("Show in Finder") { if let f = SaveBackups.folder { NSWorkspace.shared.activateFileViewerSelecting([chosen?.url ?? f]) } }
                Spacer()
                Button("Cancel") { done(nil) }.keyboardShortcut(.cancelAction)
                Button("Restore…") { confirm = true }.keyboardShortcut(.defaultAction).disabled(chosen == nil || chosen?.empty == true)
            }
        }
        .padding(20)
        .frame(width: 460, height: 380)
        .onAppear { if selection == nil { selection = backups.first { !$0.empty }?.id } }   // the newest copy that holds a save is chosen: Return puts it back
        .confirmationDialog("Restore This Backup?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Restore") { restore() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The save you have now is kept as a backup first." + (SaveBackups.syncIsOn() ? " Your cloud save does not change: when you press Play, the launcher compares the two and asks which one to keep." : ""))
        }
    }

    private func restore() {
        guard let b = chosen else { return }
        do {
            try SaveBackups.restore(b)
            fputs("launcher: save restored from \(b.id)\n", stderr)
            done("The save from \(b.date.formatted(date: .abbreviated, time: .shortened)) is restored. The one you had before is kept as a backup.")
        } catch { failure = error.localizedDescription }
    }
}

// MARK: - The connected controller

enum PadLayoutGuess {
    /// The layout a controller's own labels follow, from its name
    static func layout(for name: String) -> (value: String, label: String)? {
        let n = name.lowercased()
        if n.contains("dualsense") || n.contains("dualshock") || n.contains("playstation") { return ("playstation", "PlayStation") }
        if n.contains("xbox") { return ("xbox", "Xbox") }
        if n.contains("switch") || n.contains("joy-con") || n.contains("nintendo") { return ("switch", "Nintendo Switch") }
        return nil
    }
}

final class ControllerWatcher: ObservableObject {
    @Published var names: [String] = []
    private var tokens: [NSObjectProtocol] = []

    init() {
        refresh()
        for name in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect] {
            tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refresh() })
        }
    }
    deinit { for t in tokens { NotificationCenter.default.removeObserver(t) } }

    func refresh() {
        names = GCController.controllers().map { $0.vendorName ?? $0.productCategory }.filter { !$0.isEmpty }
    }
}

/// Beside the title of the group that holds the Controller layout row: a green line naming the controller the Mac sees, with the layout it gets as its tooltip and, when its buttons are labelled for
/// another layout than the one set, a button that uses it. Gray when none is connected
struct ControllerBadge: View {
    @ObservedObject var m: LauncherModel
    @StateObject private var pads = ControllerWatcher()
    private let key = "DM_PAD_LAYOUT"

    var body: some View {
        if let s = m.settings.first(where: { $0.env == key }), m.visible(s) {
            let locked = m.fixed.contains(key)
            if let name = pads.names.first {
                let guess = PadLayoutGuess.layout(for: name)
                let current = m.values[key] ?? s.def
                let text = pads.names.count > 1 ? "\(name) and \(pads.names.count - 1) more connected" : "\(name) connected"
                HStack(spacing: 8) {
                    Label { Text(text).lineLimit(1) } icon: { Image(systemName: "gamecontroller.fill") }
                        .font(.subheadline).foregroundStyle(Color.green)
                        .help(detail(guess: guess, current: current))
                        .accessibilityLabel(text).accessibilityHint(detail(guess: guess, current: current))
                    if let g = guess, current != g.value, current != "auto", !locked {
                        Button("Use \(g.label)") { m.values[key] = g.value }.buttonStyle(.link).font(.subheadline)
                    }
                }
            } else {
                Label { Text("No controller connected").lineLimit(1) } icon: { Image(systemName: "gamecontroller") }
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func detail(guess: (value: String, label: String)?, current: String) -> String {
        guard let g = guess else { return "The Controller layout setting decides how its buttons are mapped." }
        if current == "auto" { return "With Automatic, the game uses the \(g.label) layout for it." }
        if current == g.value { return "Using the \(g.label) layout, as its buttons are labelled." }
        return "Its buttons are labelled for \(g.label), and the layout is set to \(m.valueText(m.settings.first { $0.env == key }!, current))."
    }
}

extension View {
    /// The pointing-hand cursor while the pointer is over the view (a link), put back when it leaves or the view goes away
    func pointerCursor() -> some View { modifier(PointerCursor()) }
}

private struct PointerCursor: ViewModifier {
    @State private var inside = false
    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                if hovering, !inside { NSCursor.pointingHand.push(); inside = true }
                else if !hovering, inside { NSCursor.pop(); inside = false }
            }
            .onDisappear { if inside { NSCursor.pop(); inside = false } }
    }
}

// MARK: - Support message

/// Bowshot: the support message, every third time the settings window opens (dm_mac_launcher counts the openings). A sheet over the settings: the author's words, the Ko-fi button, and Not Now
/// (Escape). Neither button answers Return: a player who presses Return to play must not land on the Ko-fi page, and must not dismiss the message without reading it
struct SupportSheet: View {
    let close: () -> Void
    /// Ko-fi's coral, darkened so the button's white title holds 4.5:1 (the design system's tile-support is #e06155; this is its text-safe shade)
    private static let coral = Color(.sRGB, red: 0.788, green: 0.290, blue: 0.247)

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
                Image(systemName: "cup.and.saucer.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Self.coral))
                    .overlay(Circle().strokeBorder(Color(nsColor: .windowBackgroundColor), lineWidth: 2.5))
                    .offset(x: 4, y: 4)
            }
            .accessibilityHidden(true)
            .padding(.top, 28)
            Text("Help Bowshot exist").font(.title2.weight(.semibold)).padding(.top, 16)
            // The lines break where the sentences do, not where the width runs out: each line is one phrase, and Thank you stands alone
            VStack(spacing: 10) {
                Text("I'm the only developer of Bowshot,\nand I work on it every day to make it better.")
                Text("If it lets you play your game on your Mac,\na donation on Ko-fi would help me a lot.")
                Text("Thank you.")
            }
            .font(.body).lineSpacing(2).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize()
            .padding(.top, 10).padding(.horizontal, 28)
            VStack(spacing: 8) {
                Button {
                    fputs("launcher: support message: Ko-fi opened\n", stderr)
                    NSWorkspace.shared.open(supportPageURL)
                    close()
                } label: {
                    Label("Buy Me a Coffee", systemImage: "cup.and.saucer.fill").font(.body.weight(.semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Self.coral))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .help("Open the Ko-fi page of Bowshot's author in your browser")
                Button("Not Now") { fputs("launcher: support message: closed\n", stderr); close() }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 28).contentShape(Rectangle())
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 22).padding(.horizontal, 28).padding(.bottom, 20)
        }
        .frame(width: 400)
    }
}
