// Keyboard and mouse remapping in the settings window (Advanced settings, Keyboard and mouse). The host reads the result as DM_KBD_MAP (the keyboard alone) and
// DM_KBD_MAP_MOUSE (while the mouse camera holds the pointer), set at Play (KeyMapStore.applyEnv) only when the player changed a layout; an unchanged layout leaves the
// host on its own defaults. An env.txt that sets one of them wins, and its layout is shown but not editable.
//
// A key is a macOS virtual key code: a position on the keyboard, the same key on QWERTY, AZERTY, QWERTZ or Dvorak, so a map holds for every layout the Mac is set to.
// The section shows each key as the layout in use prints it (the Y key reads Z on a French keyboard) and follows a change of layout while the window is open.
// The names, the actions and the defaults below are copies of dm/host/kbd_names.h; dm/tools/tests/test_kbd_map.py fails when they differ.
import AppKit
import Carbon.HIToolbox
import SwiftUI

enum KeyMapLayer: Int, CaseIterable, Identifiable {
    case keyboard = 0, mouse = 1
    var id: Int { rawValue }
    var env: String { self == .keyboard ? "DM_KBD_MAP" : "DM_KBD_MAP_MOUSE" }
    var title: String { self == .keyboard ? "Keyboard" : "Keyboard and mouse" }
    var defaultText: String { self == .keyboard ? KeyTables.defaultKeyboard : KeyTables.defaultMouse }
    var defaultsKey: String { "keys.map.\(rawValue)" }
}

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
    static let keyNames: [(String, Int)] = [
        ("A", 0), ("S", 1), ("D", 2), ("F", 3), ("H", 4), ("G", 5), ("Z", 6), ("X", 7), ("C", 8), ("V", 9), ("B", 11), ("Q", 12), ("W", 13), ("E", 14), ("R", 15),
        ("Y", 16), ("T", 17), ("1", 18), ("2", 19), ("3", 20), ("4", 21), ("6", 22), ("5", 23), ("=", 24), ("9", 25), ("7", 26), ("-", 27), ("8", 28), ("0", 29),
        ("]", 30), ("O", 31), ("U", 32), ("[", 33), ("I", 34), ("P", 35), ("RETURN", 36), ("L", 37), ("J", 38), ("'", 39), ("K", 40), (";", 41), ("\\", 42),
        (",", 43), ("/", 44), ("N", 45), ("M", 46), (".", 47), ("TAB", 48), ("SPACE", 49), ("`", 50), ("DELETE", 51), ("ESC", 53),
        ("LSHIFT", 56), ("LOPTION", 58), ("LCTRL", 59), ("RSHIFT", 60), ("ROPTION", 61), ("RCTRL", 62),
        ("LEFT", 123), ("RIGHT", 124), ("DOWN", 125), ("UP", 126),
        ("MOUSE1", 256), ("MOUSE2", 257), ("MOUSE3", 258),
    ]
    static let defaultKeyboard = "A=J,B=K,X=U,Y=I,LS=F,RS=G,L=Q,R=E,ZL=Z,ZR=C,PLUS=RETURN,MINUS=TAB,LEFT=LEFT,UP=UP,RIGHT=RIGHT,DOWN=DOWN,LUP=W,LLEFT=A,LDOWN=S,LRIGHT=D,SHAKE=SPACE"
    static let defaultMouse = "A=SPACE,B=MOUSE2,X=E,Y=Q,L=F,R=R,ZL=MOUSE1,ZR=MOUSE3,PLUS=ESC,MINUS=TAB,LEFT=LEFT,UP=UP,RIGHT=RIGHT,DOWN=DOWN,LUP=W,LLEFT=A,LDOWN=S,LRIGHT=D,SHAKE=C"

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
            if let code = KeyTables.code(named: parts[1]) { map.keys[action, default: []].append(code) }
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
    @Published private(set) var maps: [KeyMap]
    @Published var message: String?
    let fixedByEnv: [Bool]   // env.txt (or the launch environment) sets the layer's variable: it is shown, not edited

    init() {
        maps = KeyMapLayer.allCases.map { Self.saved($0) }
        fixedByEnv = KeyMapLayer.allCases.map { getenv($0.env) != nil }
    }

    private static func saved(_ layer: KeyMapLayer) -> KeyMap {
        if let text = UserDefaults.standard.string(forKey: layer.defaultsKey) { return KeyMap.parse(text) }
        return KeyMap.parse(layer.defaultText)
    }
    private static func isDefault(_ map: KeyMap, _ layer: KeyMapLayer) -> Bool { map.sameKeys(as: KeyMap.parse(layer.defaultText)) }

    func map(_ layer: KeyMapLayer) -> KeyMap { maps[layer.rawValue] }
    func isDefault(_ layer: KeyMapLayer) -> Bool { Self.isDefault(map(layer), layer) }

    /// Gives the action the key; the action that had it loses it (as in the host's map). An action keeps at most three keys, the oldest going first
    func assign(_ layer: KeyMapLayer, _ action: String, code: Int) {
        var m = map(layer)
        if let other = m.action(of: code, except: action) {
            m.keys[other]?.removeAll { $0 == code }
            message = "\(KeyLabel.text(code)) moved from \(KeyTables.actionTitles[other] ?? other) to \(KeyTables.actionTitles[action] ?? action)."
        } else { message = nil }
        var list = m.keys[action] ?? []
        if !list.contains(code) { list.append(code) }
        if list.count > 3 { list.removeFirst(list.count - 3) }
        m.keys[action] = list
        set(layer, m)
    }
    func remove(_ layer: KeyMapLayer, _ action: String, code: Int) {
        var m = map(layer); m.keys[action]?.removeAll { $0 == code }; message = nil; set(layer, m)
    }
    func reset(_ layer: KeyMapLayer) { message = nil; set(layer, KeyMap.parse(layer.defaultText)) }

    private func set(_ layer: KeyMapLayer, _ m: KeyMap) {
        maps[layer.rawValue] = m
        if Self.isDefault(m, layer) { UserDefaults.standard.removeObject(forKey: layer.defaultsKey) }
        else { UserDefaults.standard.set(m.text, forKey: layer.defaultsKey) }
    }

    /// DM_KBD_MAP and DM_KBD_MAP_MOUSE for the host: only for a layer the player changed, and not over one an env file sets
    @discardableResult static func applyEnv() -> Int {
        var changed = 0
        for layer in KeyMapLayer.allCases {
            guard getenv(layer.env) == nil, UserDefaults.standard.string(forKey: layer.defaultsKey) != nil else { continue }
            let m = saved(layer)
            if isDefault(m, layer) { continue }
            setenv(layer.env, m.text, 1); changed += 1
        }
        fputs("launcher: \(changed) keyboard layout(s) changed\n", stderr)
        return changed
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
        return character(code) ?? "Key \(code)"
    }

    /// The layout's name ("U.S.", "French") for the line under the list
    static var layoutName: String {
        guard let src = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(src, kTISPropertyLocalizedName) else { return "" }
        return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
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
            return s.trimmingCharacters(in: .controlCharacters).isEmpty ? nil : s
        }
    }
}

/// Takes the next key (or a Shift, Control or Option, or a middle click) the player presses and hands its code over; Cancel or another row ends it
final class KeyCapture: ObservableObject {
    @Published private(set) var action: String?
    private var monitor: Any?
    private var layer: KeyMapLayer = .keyboard
    private var done: ((Int) -> Void)?

    func begin(_ action: String, layer: KeyMapLayer, done: @escaping (Int) -> Void) {
        stop()
        self.action = action; self.layer = layer; self.done = done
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
                guard self.layer == .mouse, e.buttonNumber == 2 else { return e }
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

struct KeyMapSection: View {
    var tint: Color?   // the row background of the group, when it sits under Advanced settings
    @ObservedObject private var store = KeyMapStore.shared
    @StateObject private var capture = KeyCapture()
    @State private var layer: KeyMapLayer = .keyboard
    @State private var layoutChanged = 0   // bumped when the keyboard layout changes, so the labels are read again

    var body: some View {
        let editable = !store.fixedByEnv[layer.rawValue]
        Section {
            Picker("Layout", selection: $layer) { ForEach(KeyMapLayer.allCases) { Text($0.title).tag($0) } }
                .pickerStyle(.segmented).labelsHidden().rowTint(tint)
            if !editable {
                Text("\(layer.env) is set in env.txt, which wins over this list.").font(.footnote).foregroundStyle(.secondary).rowTint(tint)
            }
            ForEach(KeyTables.actionNames, id: \.self) { action in row(action, editable: editable) }
            if let m = store.message { Text(m).font(.footnote).foregroundStyle(.secondary).rowTint(tint) }
            Button("Reset \(layer.title.lowercased()) keys") { capture.stop(); store.reset(layer) }
                .disabled(!editable || store.isDefault(layer)).rowTint(tint)
        } header: {
            GroupLabel("Keyboard and mouse", symbolTitle: "Keyboard", tint: tint == nil ? nil : GroupStyle.advanced)
        } footer: {
            Text("Keys are positions on the keyboard, shown as your layout prints them\(KeyLabel.layoutName.isEmpty ? "" : " (now \(KeyLabel.layoutName))"), so a layout holds on QWERTY, AZERTY and the others. \"Keyboard\" is used by default; \"Keyboard and mouse\" while Mouse camera is on, with the mouse buttons as keys. Changes apply when you press Play.")
        }
        .id(layoutChanged)
        .onReceive(NotificationCenter.default.publisher(for: NSTextInputContext.keyboardSelectionDidChangeNotification)) { _ in layoutChanged += 1 }
        .onChange(of: layer) { _, _ in capture.stop() }
        .onDisappear { capture.stop() }
    }

    @ViewBuilder private func row(_ action: String, editable: Bool) -> some View {
        let codes = store.map(layer).keys[action] ?? []
        let listening = capture.action == action
        HStack(spacing: 6) {
            Text(KeyTables.actionTitles[action] ?? action)
            Spacer(minLength: 8)
            ForEach(codes, id: \.self) { code in
                HStack(spacing: 2) {
                    Text(KeyLabel.text(code)).font(.callout.monospaced())
                    if editable { Button { store.remove(layer, action, code: code) } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.borderless).help("Remove this key").foregroundStyle(.secondary) }
                }
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.18)))
            }
            if layer == .mouse && editable {
                Menu {
                    Button("Left click") { store.assign(layer, action, code: KeyTables.mouseCode) }
                    Button("Right click") { store.assign(layer, action, code: KeyTables.mouseCode + 1) }
                    Button("Middle click") { store.assign(layer, action, code: KeyTables.mouseCode + 2) }
                } label: { Image(systemName: "computermouse") }
                .menuStyle(.borderlessButton).fixedSize().help("Give this action a mouse button")
            }
            Button(listening ? "Press a key\u{2026}" : (codes.isEmpty ? "Set key" : "Add key")) {
                if listening { capture.stop() }
                else { capture.begin(action, layer: layer) { store.assign(layer, action, code: $0) } }
            }
            .disabled(!editable)
        }
        .rowTint(tint)
    }
}
