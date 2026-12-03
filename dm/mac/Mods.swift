// Mods: replacement game files from the player, served over the game's files while they are on (dm/host/mods.h, hle_fs.c rom_overlay_env). A mod is a folder
// <Application Support>/nxnative/<title ID>/mods/<name>/ with the game's files under romfs/ (the usual Switch layout). The Mods section of the settings window imports a .zip or a folder,
// lists the installed mods with a switch each, their order (the higher one wins when two change the same file) and deletes them. The order and the mods turned off are kept in the app's
// preferences. At Play, DM_MODS lists the romfs folders of the mods that are on, top of the list first (ModStore.applyEnv); with none on it is unset and the game starts exactly as
// without mods. The size table the host raises for a mod file bigger than the one it replaces is the host's own work (launcher.c sets DM_MODS_RSTB and DM_MODS_WORK).
// Made from the iPhone launcher of kid-with-sword-remake (Mods.swift, MIT), whose host work this takes.
import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class ModStore: ObservableObject {
    struct Mod: Identifiable, Equatable {
        let id: String            // its folder's name
        var on: Bool
        var valid: Bool           // it has a romfs folder (and a name the list can carry)
        var files = 0
        var bytes: Int64 = 0
        var note = ""
        var warn = false
    }
    static let shared = ModStore()
    private static let orderKey = "mods.order", offKey = "mods.off"

    @Published private(set) var mods: [Mod] = []
    @Published private(set) var busy = false
    @Published var message: String?
    private var generation = 0

    static var dir: URL {
        let id = (Bundle.main.object(forInfoDictionaryKey: "DMTitleID") as? String) ?? "game"
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/nxnative/\(id)/mods", isDirectory: true)
    }
    var enabledCount: Int { mods.filter { $0.on && $0.valid }.count }

    init() { mods = Self.scan(); check() }

    /// The folders in the mods folder (hidden ones are the host's), in the saved order, then new ones by name; each on unless turned off
    static func scan() -> [Mod] {
        let fm = FileManager.default
        let names = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).filter { n in
            var d: ObjCBool = false
            return !n.hasPrefix(".") && fm.fileExists(atPath: dir.appendingPathComponent(n).path, isDirectory: &d) && d.boolValue
        }
        let defaults = UserDefaults.standard
        let order = defaults.stringArray(forKey: orderKey) ?? [], off = Set(defaults.stringArray(forKey: offKey) ?? [])
        let listed = order.filter(names.contains) + names.filter { !order.contains($0) }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        return listed.map { n in
            var d: ObjCBool = false
            let romfs = fm.fileExists(atPath: dir.appendingPathComponent(n).appendingPathComponent("romfs").path, isDirectory: &d) && d.boolValue
            return Mod(id: n, on: !off.contains(n), valid: romfs && !n.contains(":"))   // DM_MODS is ':'-separated
        }
    }
    /// DM_MODS for the host: the romfs folders of the mods that are on, top of the list first. Unset when none is on
    @discardableResult static func applyEnv() -> Int {
        let on = scan().filter { $0.on && $0.valid }.map { dir.appendingPathComponent($0.id).appendingPathComponent("romfs").path }
        if on.isEmpty { unsetenv("DM_MODS") } else { setenv("DM_MODS", on.joined(separator: ":"), 1) }
        fputs("launcher: \(on.count) mod(s) on\n", stderr)
        return on.count
    }

    func reload() {
        var list = Self.scan()
        for i in list.indices { if let old = mods.first(where: { $0.id == list[i].id }) { list[i].files = old.files; list[i].bytes = old.bytes; list[i].note = old.note; list[i].warn = old.warn } }
        mods = list; save(); check()
    }
    private func save() {
        UserDefaults.standard.set(mods.map(\.id), forKey: Self.orderKey)
        UserDefaults.standard.set(mods.filter { !$0.on }.map(\.id), forKey: Self.offKey)
    }
    func setOn(_ id: String, _ on: Bool) {
        guard let i = mods.firstIndex(where: { $0.id == id }) else { return }
        mods[i].on = on; save(); check()
    }
    func move(_ id: String, by step: Int) {
        guard let i = mods.firstIndex(where: { $0.id == id }), mods.indices.contains(i + step) else { return }
        mods.swapAt(i, i + step); save(); check()
    }
    func delete(_ id: String) {
        do { try FileManager.default.removeItem(at: Self.dir.appendingPathComponent(id)) } catch { message = "\(id) couldn't be deleted: \(error.localizedDescription)" }
        reload()
    }

    /// Each mod's files and size, and which of its files a mod above it that is on also has
    private func check() {
        generation += 1
        let gen = generation, list = mods
        DispatchQueue.global(qos: .utility).async {
            var seen: [String: String] = [:]   // file → the first mod that is on and has it
            var out = list
            for i in out.indices {
                let m = out[i]
                guard m.valid else {
                    out[i].note = m.id.contains(":") ? "Its name has a colon (:). Rename the folder." : "No romfs folder inside, so it isn't used. A mod's files go in a folder named romfs."
                    out[i].warn = true; continue
                }
                let romfs = Self.dir.appendingPathComponent(m.id).appendingPathComponent("romfs")
                var files: [String] = [], bytes: Int64 = 0
                if let e = FileManager.default.enumerator(atPath: romfs.path) {   // paths relative to romfs (the host skips hidden names at every level, so this does)
                    while let rel = e.nextObject() as? String {
                        guard let a = e.fileAttributes, a[.type] as? FileAttributeType == .typeRegular, !rel.split(separator: "/").contains(where: { $0.hasPrefix(".") }) else { continue }
                        files.append(rel); bytes += (a[.size] as? NSNumber)?.int64Value ?? 0
                    }
                }
                var lines = ["\(files.count) file\(files.count == 1 ? "" : "s") · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))"]
                if m.on {
                    var under: [String: Int] = [:]
                    for f in files { if let top = seen[f] { under[top, default: 0] += 1 } else { seen[f] = m.id } }
                    for (top, n) in under.sorted(by: { $0.key < $1.key }) { lines.append("\(n) of its files are also in \(top), higher in the list, so \(top)'s are used.") }
                }
                if files.isEmpty { lines.append("It has no files."); out[i].warn = true }
                out[i].files = files.count; out[i].bytes = bytes; out[i].note = lines.joined(separator: "\n")
            }
            DispatchQueue.main.async {
                guard gen == self.generation else { return }
                for o in out { if let i = self.mods.firstIndex(where: { $0.id == o.id }) { self.mods[i].files = o.files; self.mods[i].bytes = o.bytes; self.mods[i].note = o.note; self.mods[i].warn = o.warn } }
            }
        }
    }

    // MARK: Import

    /// Imports what the panel gave: .zip files or folders. A folder with romfs inside is a mod of its own name; a folder that is itself named romfs is the mod of the folder around it; a
    /// folder holding several mods gives each. Nothing is left behind when an import fails
    func importItems(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        busy = true; message = nil
        DispatchQueue.global(qos: .userInitiated).async {
            var added: [String] = [], notes: [String] = []
            for u in urls {
                let r = Self.importOne(u)
                added += r.added
                if !r.note.isEmpty { notes.append(urls.count > 1 ? "\(u.lastPathComponent): \(r.note)" : r.note) }
            }
            DispatchQueue.main.async { self.finish(added: added, notes: notes) }
        }
    }
    private func finish(added: [String], notes: [String]) {
        busy = false
        if !added.isEmpty {   // new mods go to the top, on
            let order = UserDefaults.standard.stringArray(forKey: Self.orderKey) ?? []
            UserDefaults.standard.set(added + order.filter { !added.contains($0) }, forKey: Self.orderKey)
            let off = (UserDefaults.standard.stringArray(forKey: Self.offKey) ?? []).filter { !added.contains($0) }
            UserDefaults.standard.set(off, forKey: Self.offKey)
        }
        message = ((added.isEmpty ? [] : ["Added \(added.joined(separator: ", "))."]) + notes).joined(separator: " ")
        reload()
    }

    private static func importOne(_ url: URL) -> (added: [String], note: String) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return ([], "It can't be read.") }
        let fallback = isDir.boolValue ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
        var scratch: URL?
        var root = url
        if !isDir.boolValue {
            guard url.pathExtension.lowercased() == "zip" else { return ([], "Only .zip files and folders can be imported (7z and RAR archives must be unpacked first).") }
            let tmp = dir.appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)
            do { try fm.createDirectory(at: tmp, withIntermediateDirectories: true) } catch { return ([], "The mods folder can't be written: \(error.localizedDescription)") }
            scratch = tmp
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto"); p.arguments = ["-x", "-k", url.path, tmp.path]
            let err = Pipe(); p.standardError = err; p.standardOutput = FileHandle.nullDevice
            do { try p.run() } catch { try? fm.removeItem(at: tmp); return ([], "The archive can't be opened: \(error.localizedDescription)") }
            p.waitUntilExit()
            if p.terminationStatus != 0 { try? fm.removeItem(at: tmp); return ([], "The archive can't be unpacked (encrypted or damaged?).") }
            root = tmp
        }
        defer { if let s = scratch { try? fm.removeItem(at: s) } }
        // every romfs folder at any depth, the outermost of each branch: the mod is named after the folder around it (the archive's or folder's own name at the top)
        var found: [(name: String, romfs: URL)] = []
        func walk(_ d: URL, name: String, depth: Int) {
            guard depth < 8, let kids = try? fm.contentsOfDirectory(at: d, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return }
            for k in kids.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard (try? k.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true, k.lastPathComponent != "__MACOSX" else { continue }
                if k.lastPathComponent.lowercased() == "romfs" { found.append((name, k)) } else { walk(k, name: k.lastPathComponent, depth: depth + 1) }
            }
        }
        if root.lastPathComponent.lowercased() == "romfs" { found.append((fallback, root)) } else { walk(root, name: fallback, depth: 0) }
        guard !found.isEmpty else { return ([], "No romfs folder inside, so there is nothing to import. A mod's files go in a folder named romfs.") }
        var added: [String] = [], notes: [String] = []
        for f in found {
            let name = f.name.replacingOccurrences(of: ":", with: "-").replacingOccurrences(of: "/", with: "-")
            guard !name.isEmpty, !name.hasPrefix(".") else { continue }
            var target = dir.appendingPathComponent(name, isDirectory: true), n = 2
            while fm.fileExists(atPath: target.path) { target = dir.appendingPathComponent("\(name) \(n)", isDirectory: true); n += 1 }
            do {
                try fm.createDirectory(at: target, withIntermediateDirectories: true)
                try fm.copyItem(at: f.romfs, to: target.appendingPathComponent("romfs"))
                added.append(target.lastPathComponent)
            } catch {
                try? fm.removeItem(at: target)
                notes.append("\(name) couldn't be copied: \(error.localizedDescription)")
            }
        }
        fputs("launcher: mods: import \(url.path): \(added.count) added\n", stderr)
        return (added, notes.joined(separator: " "))
    }
}

/// The Mods section of the settings window
struct ModsSection: View {
    @ObservedObject private var store = ModStore.shared
    @State private var deleting: ModStore.Mod?
    var tint: Color?   // the row background of the group, when it sits under Advanced settings

    var body: some View {
        Section {
            HStack {
                Button("Import Mod…", action: pick)
                Button("Show Mods Folder", action: reveal)
                if store.busy { ProgressView().controlSize(.small) }
            }
            .disabled(store.busy)
            .rowTint(tint)
            if let m = store.message, !m.isEmpty { Text(m).font(.footnote).foregroundStyle(.secondary).rowTint(tint) }
            ForEach(store.mods) { mod in
                HStack(alignment: .top, spacing: 8) {
                    Toggle(isOn: Binding(get: { mod.on }, set: { store.setOn(mod.id, $0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mod.id)
                            if !mod.note.isEmpty { Text(mod.note).font(.caption).foregroundStyle(mod.warn ? Color.orange : Color.secondary) }
                        }
                    }
                    .disabled(!mod.valid)
                    Spacer(minLength: 0)
                    Button { store.move(mod.id, by: -1) } label: { Image(systemName: "chevron.up") }
                        .disabled(store.mods.first?.id == mod.id).help("Move up: the mods higher in the list win")
                    Button { store.move(mod.id, by: 1) } label: { Image(systemName: "chevron.down") }
                        .disabled(store.mods.last?.id == mod.id).help("Move down")
                    Button { deleting = mod } label: { Image(systemName: "trash") }.help("Delete this mod")
                }
                .buttonStyle(.borderless)
                .rowTint(tint)
            }
        } header: {
            GroupLabel(store.enabledCount == 0 ? "Mods" : "Mods (\(store.enabledCount) on)", symbolTitle: "Mods", tint: tint == nil ? nil : GroupStyle.advanced)
        } footer: {
            Text("Import a .zip or a folder with the mod's files in a romfs folder. When two mods change the same file, the one higher in the list is used. Mods load when you press Play. With a mod on, the game reads no controller for its first 20 seconds or so: a mod's piece of Link set up earlier is not drawn.")
        }
        .confirmationDialog("Delete \(deleting?.id ?? "this mod")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { mod in
            Button("Delete", role: .destructive) { store.delete(mod.id) }
        } message: { _ in Text("Its files are removed from the mods folder. This can't be undone.") }
    }

    private func pick() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true; panel.canChooseDirectories = true; panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.zip, .folder]
        panel.prompt = "Import"
        panel.message = "A mod: a .zip, or a folder with its files in a romfs folder"
        if panel.runModal() == .OK { store.importItems(panel.urls) }
    }
    private func reveal() {
        try? FileManager.default.createDirectory(at: ModStore.dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(ModStore.dir)
    }
}
