// Keyboard and mouse remapping in the settings window (Controls, the Keyboard and mouse tab). The host reads the result as DM_KBD_MAP, set at Play
// (KeyMapStore.applyEnv) only when the player changed the map; an unchanged map leaves the host on its own defaults. An env.txt that sets it wins, and its map is shown
// but not editable. The map is used while the game is played with the keyboard and mouse (Play with, Controls menu in play); the keyboard is read with a gamepad too. Esc is reserved (it gives the pointer back).
//
// A key is a macOS virtual key code: a position on the keyboard, the same key on QWERTY, AZERTY, QWERTZ or Dvorak, so a map holds for every layout the Mac is set to.
// The section shows each key as the layout in use prints it (the Y key reads Z on a French keyboard) and follows a change of layout while the window is open.
// The names, the actions and the defaults below are copies of dm/host/kbd_names.h; dm/tools/tests/test_kbd_map.py fails when they differ.
import AppKit
import Carbon.HIToolbox
import SwiftUI

enum KeyTables {
    static let mouseCode = 256   // KBD_MOUSE_CODE: 256 left, 257 right, 258 middle
    static let actionNames = [
        "A", "B", "X", "Y", "LS", "RS", "L", "R", "ZL", "ZR", "PLUS", "MINUS", "LEFT", "UP", "RIGHT", "DOWN",
        "LUP", "LLEFT", "LDOWN", "LRIGHT", "RUP", "RLEFT", "RDOWN", "RRIGHT", "SHAKE",
    ]
    static let actionTitles: [String: String] = [
        "A": "A", "B": "B", "X": "X", "Y": "Y", "LS": "Left stick press", "RS": "Right stick press", "L": "L", "R": "R",
        "ZL": "ZL (Z-targeting)", "ZR": "ZR", "PLUS": "+ (Plus)", "MINUS": "\u{2212} (Minus)",
        "LEFT": "D-pad left", "UP": "D-pad up", "RIGHT": "D-pad right", "DOWN": "D-pad down",
        "LUP": "Move up", "LLEFT": "Move left", "LDOWN": "Move down", "LRIGHT": "Move right",
        "RUP": "Camera up", "RLEFT": "Camera left", "RDOWN": "Camera down", "RRIGHT": "Camera right", "SHAKE": "Shake the controller",
    ]
    // What each button does in Ocarina of Time (Switch 2), worded as the game's Basic Controls screen (the D-pad up and down from the Vulkk controls guide)
    static let actionRoles: [String: String] = [
        "A": "Actions; Dash (Hold)", "B": "Put Away", "X": "Jump", "Y": "Attack", "RS": "Reset Camera (Press)",
        "L": "Quick Select Items", "R": "Quick Select Items", "ZL": "Target", "ZR": "Use Item", "PLUS": "Open Menu", "MINUS": "Open Map",
        "LEFT": "Play Ocarina", "UP": "Equip Accessory", "RIGHT": "Talk to Navi", "DOWN": "Equip Boots",
            ]
    // The shake stays valid in DM_KBD_MAP but is not offered (the game does not read a shake). The left stick and the camera come first in the list
    /// The list's groups, as the in-game key window has them (k_groups in dm/host/kbd_names.h)
    static let groups: [(title: String, actions: [String])] = [
        ("Movement", ["LUP", "LLEFT", "LDOWN", "LRIGHT"]), ("Camera", ["RUP", "RLEFT", "RDOWN", "RRIGHT", "RS"]),
        ("Action buttons", ["A", "B", "X", "Y"]), ("Triggers", ["L", "R", "ZL", "ZR"]), ("Menus", ["PLUS", "MINUS"]),
        ("D-pad", ["LEFT", "UP", "RIGHT", "DOWN"]), ("Left stick", ["LS"]),
    ]
    static let shownActions = groups.flatMap(\.actions)
    static let keyNames: [(String, Int)] = [
        ("A", 0), ("S", 1), ("D", 2), ("F", 3), ("H", 4), ("G", 5), ("Z", 6), ("X", 7), ("C", 8), ("V", 9), ("B", 11), ("Q", 12), ("W", 13), ("E", 14), ("R", 15),
        ("Y", 16), ("T", 17), ("1", 18), ("2", 19), ("3", 20), ("4", 21), ("6", 22), ("5", 23), ("=", 24), ("9", 25), ("7", 26), ("-", 27), ("8", 28), ("0", 29),
        ("]", 30), ("O", 31), ("U", 32), ("[", 33), ("I", 34), ("P", 35), ("RETURN", 36), ("L", 37), ("J", 38), ("'", 39), ("K", 40), (";", 41), ("\\", 42),
        (",", 43), ("/", 44), ("N", 45), ("M", 46), (".", 47), ("TAB", 48), ("SPACE", 49), ("`", 50), ("DELETE", 51), ("ESC", 53),
        ("LSHIFT", 56), ("LOPTION", 58), ("LCTRL", 59), ("RSHIFT", 60), ("ROPTION", 61), ("RCTRL", 62),
        ("LEFT", 123), ("RIGHT", 124), ("DOWN", 125), ("UP", 126),
        ("MOUSE1", 256), ("MOUSE2", 257), ("MOUSE3", 258),
    ]
    static let defaultTemplate = "A=LSHIFT,B=R,X=SPACE,Y=MOUSE1,LS=LCTRL,RS=MOUSE3,L=Q,R=F,ZL=MOUSE2,ZR=E,PLUS=TOPLEFT,MINUS=TAB,LEFT=LEFT,UP=UP,RIGHT=RIGHT,DOWN=DOWN,LUP=W,LLEFT=A,LDOWN=S,LRIGHT=D,RUP=I,RLEFT=J,RDOWN=K,RRIGHT=L"
    /// TOPLEFT is the key above Tab: its code is 10 on an ISO keyboard (left of 1, @ on a French one) and 50 on an ANSI or JIS one (the grave key)
    static var defaultKeys: String {
        let iso = KBGetLayoutType(Int16(CGEventSource(stateID: .hidSystemState)?.keyboardType ?? 0)) == kKeyboardISO
        return defaultTemplate.replacingOccurrences(of: "TOPLEFT", with: iso ? "#10" : "#50")
    }
    static let env = "DM_KBD_MAP"
    static let defaultsKey = "keys.map"

    static func code(named name: String) -> Int? {
        let u = name.uppercased()
        if u.hasPrefix("#") { return Int(u.dropFirst()).flatMap { $0 >= 0 && $0 <= mouseCode + 2 ? $0 : nil } }
        return keyNames.first { $0.0 == u }?.1
    }
}

/// One layer's map: the keys of each action, in the order they were added
struct KeyMap: Equatable {
    var keys: [String: [Int]] = [:]

    /// The host's text form ("A=J,B=#40,RS=NONE"): the first entry of an action replaces what it had, more entries add keys
    static func parse(_ text: String) -> KeyMap {
        var map = KeyMap(), seen = Set<String>()
        for token in text.split(whereSeparator: { $0 == "," || $0 == " " }) {
            let parts = token.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2, KeyTables.actionNames.contains(parts[0].uppercased()) else { continue }
            let action = parts[0].uppercased()
            if seen.insert(action).inserted { map.keys[action] = [] }
            if parts[1].uppercased() == "NONE" { continue }
            if let code = KeyTables.code(named: parts[1]), code != 53 { map.keys[action, default: []].append(code) }
        }
        return map
    }

    /// Every action written out (an action without a key as NONE), as `#<code>` entries, so the host's own defaults never mix in
    var text: String {
        KeyTables.actionNames.flatMap { action -> [String] in
            let codes = keys[action] ?? []
            return codes.isEmpty ? ["\(action)=NONE"] : codes.map { "\(action)=#\($0)" }
        }.joined(separator: ",")
    }

    /// The map the host builds from its defaults and a DM_KBD_MAP text: an action named there takes its keys, and a key given to an action leaves the others that the text does not name
    static func effective(env: String) -> KeyMap {
        var m = parse(KeyTables.defaultKeys)
        let e = parse(env)
        let given = Set(e.keys.values.flatMap { $0 })
        for (action, keys) in e.keys { m.keys[action] = keys }
        for (action, keys) in m.keys where e.keys[action] == nil { m.keys[action] = keys.filter { !given.contains($0) } }
        return m
    }

    /// The same keys whatever the order they were added in
    func sameKeys(as other: KeyMap) -> Bool {
        KeyTables.actionNames.allSatisfy { Set(keys[$0] ?? []) == Set(other.keys[$0] ?? []) }
    }

    func action(of code: Int, except: String) -> String? {
        KeyTables.actionNames.first { $0 != except && (keys[$0] ?? []).contains(code) }
    }
}

final class KeyMapStore: ObservableObject {
    static let shared = KeyMapStore()
    @Published private(set) var map: KeyMap
    @Published var warning: (action: String, text: String)?   // a key the player gave to an action that another action has: shown under the action, nothing changes
    let fixedByEnv: Bool   // env.txt (or the launch environment) sets DM_KBD_MAP: the map is shown, not edited

    init() {
        fixedByEnv = getenv(KeyTables.env) != nil
        if let env = getenv(KeyTables.env) { map = KeyMap.effective(env: String(cString: env)) }   // an env file or the launch environment wins: its map is what is shown
        else { map = Self.saved() }
    }

    private static func saved() -> KeyMap {
        if let text = UserDefaults.standard.string(forKey: KeyTables.defaultsKey) { return KeyMap.parse(text) }
        return KeyMap.parse(KeyTables.defaultKeys)
    }
    private static func isDefault(_ map: KeyMap) -> Bool { map.sameKeys(as: KeyMap.parse(KeyTables.defaultKeys)) }

    var isDefault: Bool { Self.isDefault(map) }

    /// Gives the action the key, its only one. A key another action has is refused with a warning under the action: it is taken off that one first
    func assign(_ action: String, code: Int) {
        if code == 53 { warning = (action, "Esc is reserved to release mouse capture."); return }
        if let other = map.action(of: code, except: action) {
            warning = (action, "\(KeyLabel.text(code)) is already used by \(KeyTables.actionTitles[other] ?? other). Remove it there first.")
            return
        }
        warning = nil
        var m = map
        m.keys[action] = [code]
        set(m)
    }
    func remove(_ action: String, code: Int) {
        var m = map; m.keys[action]?.removeAll { $0 == code }; warning = nil; set(m)
    }
    func reset() { warning = nil; set(KeyMap.parse(KeyTables.defaultKeys)) }

    private func set(_ m: KeyMap) {
        map = m
        if Self.isDefault(m) { UserDefaults.standard.removeObject(forKey: KeyTables.defaultsKey) }
        else { UserDefaults.standard.set(m.text, forKey: KeyTables.defaultsKey) }
    }

    /// DM_KBD_MAP for the host: only when the player changed the map, and not over one an env file sets
    @discardableResult static func applyEnv() -> Int {
        guard getenv(KeyTables.env) == nil, UserDefaults.standard.string(forKey: KeyTables.defaultsKey) != nil else { return 0 }
        let m = saved()
        if isDefault(m) { return 0 }
        setenv(KeyTables.env, m.text, 1)
        fputs("launcher: keyboard map changed\n", stderr)
        return 1
    }
}

/// A key's name as the keyboard layout in use prints it
enum KeyLabel {
    private static let special: [Int: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Esc", 56: "Left Shift", 60: "Right Shift", 58: "Left Option", 61: "Right Option",
        59: "Left Control", 62: "Right Control", 123: "\u{2190}", 124: "\u{2192}", 125: "\u{2193}", 126: "\u{2191}",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        256: "Left click", 257: "Right click", 258: "Middle click",
    ]

    static func text(_ code: Int) -> String {
        if let s = special[code] { return s }
        // A layout that prints nothing, or a mark that needs a letter before it, for this key (a few scripts' layouts): the key's place on a US keyboard names it
        return character(code) ?? KeyTables.keyNames.first { $0.1 == code }?.0 ?? "Key \(code)"
    }

    private static func character(_ code: Int) -> String? {
        var source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue()
        if source == nil || TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) == nil {
            source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()   // an input method has no layout of its own: the Latin one under it
        }
        guard let src = source, let raw = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        let kbType = UInt32(CGEventSource(stateID: .hidSystemState)?.keyboardType ?? 0)   // ANSI, ISO or JIS: a few keys print differently
        return data.withUnsafeBytes { buf -> String? in
            guard let layout = buf.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var dead: UInt32 = 0, length = 0
            var chars = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDisplay), 0, kbType, OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, chars.count, &length, &chars)
            guard status == noErr, length > 0 else { return nil }
            let s = String(utf16CodeUnits: chars, count: length).uppercased()
            let t = s.trimmingCharacters(in: .controlCharacters)
            return t.isEmpty || t.unicodeScalars.allSatisfy({ CharacterSet.nonBaseCharacters.contains($0) }) ? nil : s
        }
    }
}

/// Takes the next key (or a Shift, Control or Option, or a middle click) the player presses and hands its code over; Cancel or another row ends it
final class KeyCapture: ObservableObject {
    @Published private(set) var action: String?
    private var monitor: Any?
    private var done: ((Int) -> Void)?

    func begin(_ action: String, done: @escaping (Int) -> Void) {
        stop()
        self.action = action; self.done = done
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .otherMouseDown]) { [weak self] e in
            guard let self else { return e }
            switch e.type {
            case .keyDown:
                if e.modifierFlags.contains(.command) { return e }   // the menu's shortcuts stay the menu's
                self.finish(Int(e.keyCode)); return nil
            case .flagsChanged:
                let bits: [Int: UInt] = [56: 0x2, 60: 0x4, 59: 0x1, 62: 0x2000, 58: 0x20, 61: 0x40]   // NX_DEVICE*KEYMASK of IOLLEvent.h
                if let bit = bits[Int(e.keyCode)], e.modifierFlags.rawValue & bit != 0 { self.finish(Int(e.keyCode)) }
                return e
            case .otherMouseDown:
                guard e.buttonNumber == 2 else { return e }
                self.finish(KeyTables.mouseCode + 2); return nil
            default: return e
            }
        }
    }
    private func finish(_ code: Int) { let d = done; stop(); d?(code) }
    func stop() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil; action = nil; done = nil
    }
    deinit { if let m = monitor { NSEvent.removeMonitor(m) } }
}

/// The keys of the keyboard and mouse, as rows: the content of the Keyboard and mouse tab of Controls (and of a search's result)
struct KeyMapRows: View {
    var tint: Color?   // the row background of the group, when it sits under Advanced settings
    @ObservedObject private var store = KeyMapStore.shared
    @StateObject private var capture = KeyCapture()
    @State private var layoutChanged = 0   // bumped when the keyboard layout changes, so the labels are read again

    var body: some View {
        let editable = !store.fixedByEnv
        Group {
            if !editable {
                Text("\(KeyTables.env) is set in env.txt, which wins over this list.").font(.footnote).foregroundStyle(.secondary).rowTint(tint)
            }
            ForEach(KeyTables.groups, id: \.title) { group in
                Text(group.title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.top, group.title == "Movement" ? 0 : 8).rowTint(tint)
                ForEach(group.actions, id: \.self) { action in row(action, editable: editable) }
            }
            Button("Reset keys") { capture.stop(); store.reset() }
                .disabled(!editable || store.isDefault).rowTint(tint)
        }
        .id(layoutChanged)
        .onReceive(NotificationCenter.default.publisher(for: NSTextInputContext.keyboardSelectionDidChangeNotification)) { _ in layoutChanged += 1 }
        .onDisappear { capture.stop() }
    }

    @ViewBuilder private func row(_ action: String, editable: Bool) -> some View {
        let code = store.map.keys[action]?.first
        let listening = capture.action == action
        let title = KeyTables.actionTitles[action] ?? action
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Text(title)
                    if let role = KeyTables.actionRoles[action] { Text(role).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 8)
                if let code {
                    HStack(spacing: 2) {
                        Text(KeyLabel.text(code)).font(.callout.monospaced())
                        if editable { Button { store.remove(action, code: code) } label: { Image(systemName: "xmark.circle.fill").frame(width: 20, height: 20).contentShape(Rectangle()) }.buttonStyle(.borderless).help("Remove this key").accessibilityLabel("Remove \(KeyLabel.text(code)) from \(title)").foregroundStyle(.secondary) }
                    }
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.18)))
                } else {   // a light mark that the action has no key: a dashed, quiet chip
                    Text("No key").font(.callout).foregroundStyle(.tertiary)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                }
                if editable {
                    Menu {
                        Button("Left click") { store.assign(action, code: KeyTables.mouseCode) }
                        Button("Right click") { store.assign(action, code: KeyTables.mouseCode + 1) }
                        Button("Middle click") { store.assign(action, code: KeyTables.mouseCode + 2) }
                    } label: { Image(systemName: "computermouse").frame(width: 24, height: 24) }
                    .menuStyle(.borderlessButton).fixedSize().help("Give this action a mouse button").accessibilityLabel("Give \(title) a mouse button")
                }
                Button(listening ? "Press a key\u{2026}" : (code == nil ? "Set key" : "Change key")) {
                    if listening { capture.stop() }
                    else { capture.begin(action) { store.assign(action, code: $0) } }
                }
                .accessibilityLabel(listening ? "Press a key for \(title)" : "\(code == nil ? "Set" : "Change") key for \(title)")
                .disabled(!editable)
            }
            if let w = store.warning, w.action == action {
                Label(w.text, systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.orange)
            }
            else if let code, KeyPictures.missing(action, code: code) {
                Label("The game has no picture for this key: the button keeps its Switch picture.", systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(.orange)
            }
        }
        .rowTint(tint)
    }
}

/// The buttons the game draws a key on (the library of pictures packing wrote, Resources/dm/overlay_keys), and the keys that library draws. A key it does not draw leaves the Switch picture
enum KeyPictures {
    static let actions: Set<String> = ["A", "B", "X", "Y", "L", "R", "ZL", "ZR", "PLUS", "MINUS"]
    private static let drawn: Set<String>? = {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("dm/overlay_keys/labels.tsv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }   // no library: the game draws no key, so there is nothing to warn about
        return Set(text.split(separator: "\n").map(String.init))
    }()
    /// Whether the key of this action will not be drawn on the game's button picture
    static func missing(_ action: String, code: Int) -> Bool {
        guard actions.contains(action), let drawn else { return false }
        return !drawn.contains(KeyLabel.text(code))
    }
}

/// The same rows as a group of their own, for a search that finds them
struct KeyMapSection: View {
    var tint: Color?
    var body: some View {
        Section {
            KeyMapRows(tint: tint)
        } header: {
            GroupLabel("Keyboard and mouse keys", symbolTitle: "Keyboard", tint: tint == nil ? nil : GroupStyle.advanced)
        }
    }
}
