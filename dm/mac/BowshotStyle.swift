// Bowshot's own controls, shared by the game's settings window (dm/mac/Launcher.swift) and the builder (launcher/mac/Views.swift): the design system's buttons, switches, menus, sliders and
// fields instead of AppKit's, so both windows have one look of their own. Each keeps the behaviour of the control it replaces: the keyboard (Return on the default button, the arrows on a
// slider), VoiceOver (a toggle, an adjustable value, a pop-up's value), the disabled state, and the window's key state (the accent turns grey in a window that is not in front, as AppKit's does).
import SwiftUI
import AppKit

/// The colours the controls are drawn with, from the design system's tokens (dark, then light)
enum BS {
    static func dynamic(_ dark: UInt32, _ light: UInt32) -> Color {
        func rgb(_ v: UInt32) -> NSColor { NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1) }
        return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? rgb(dark) : rgb(light) })
    }
    static let control = dynamic(0x333336, 0xFFFFFF)        // a button's or a menu's plate: it stands out from a card in both looks
    static let controlHover = dynamic(0x3D3D40, 0xF4F4F6)
    static let controlBorder = dynamic(0x47474A, 0xD0D0D5)  // the 1 px edge of a plate
    static let track = dynamic(0x3A3A3C, 0xDCDCE1)          // control-fill: a switch that is off, a slider's track, the segments' and the search field's ground
    static let trackHover = dynamic(0x444447, 0xD4D4DA)
    static let tick = dynamic(0x5C5C60, 0xB0B0B6)           // control-border: a slider's stops
    static let onAccent = Color(nsColor: .alternateSelectedControlTextColor)
    static let thumbShadow = Color.black.opacity(0.3)
}

// MARK: - Buttons

/// A plain button: a flat plate with a 1 px edge, 22 pt tall (30 at .large), radius 6 (8). The default button (`prominent`) is filled with the accent; a destructive one has a red label
struct BSButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View { BSButtonBody(configuration: configuration, prominent: prominent) }
}

extension ButtonStyle where Self == BSButtonStyle {
    static var bs: BSButtonStyle { BSButtonStyle() }
    static var bsProminent: BSButtonStyle { BSButtonStyle(prominent: true) }
}

private struct BSButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let prominent: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlSize) private var size
    @Environment(\.appearsActive) private var active
    @State private var hover = false

    var body: some View {
        let large = size == .large || size == .extraLarge
        let filled = prominent && active && enabled   // the default button of a window in front; in another window it is a plain one, as AppKit's
        let shape = RoundedRectangle(cornerRadius: large ? 8 : 6, style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: filled ? .semibold : .regular))
            .lineLimit(1)
            .foregroundStyle(filled ? BS.onAccent : configuration.role == .destructive ? Color.red : Color.primary)
            .padding(.horizontal, large ? 18 : 11)
            .frame(minHeight: large ? 30 : 22)
            .background(shape.fill(filled ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(hover ? BS.controlHover : BS.control)))
            .overlay(shape.strokeBorder(filled ? Color.clear : BS.controlBorder, lineWidth: 1))
            .brightness(filled && hover ? 0.06 : 0)
            .opacity(configuration.isPressed ? 0.72 : enabled ? 1 : 0.45)
            .contentShape(shape)
            .onHover { hover = $0 && enabled }
    }
}

// MARK: - Switch

/// The label on the left, a 28 x 16 pill on the right: the accent when on, the track's grey when off, a white knob
struct BSSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View { BSSwitchBody(configuration: configuration) }
}

extension ToggleStyle where Self == BSSwitchStyle {
    static var bs: BSSwitchStyle { BSSwitchStyle() }
}

private struct BSSwitchBody: View {
    let configuration: ToggleStyle.Configuration
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appearsActive) private var active

    var body: some View {
        let on = configuration.isOn
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 0)
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? (active ? Color.accentColor : Color.gray) : BS.track)
                Circle().fill(Color.white).shadow(color: BS.thumbShadow, radius: 1, y: 0.5).padding(2)
            }
            .frame(width: 28, height: 16)
            .animation(.easeInOut(duration: 0.15), value: on)
            .padding(4).contentShape(Rectangle())   // a target larger than the pill
            .padding(-4)
            .onTapGesture { if enabled { configuration.isOn.toggle() } }
        }
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

// MARK: - Pop-up menu

/// A menu of choices: a plate with the current choice and a chevron, which opens a system menu with the current choice under the pointer, as a pop-up button does
struct BSPopup: View {
    let title: String   // what VoiceOver says the menu chooses
    let options: [(tag: String, text: String)]
    @Binding var selection: String
    @State private var anchor = BSMenuAnchor()

    var body: some View {
        let current = options.first { $0.tag == selection }?.text ?? selection
        Button { anchor.pop(options, selected: selection) { selection = $0 } } label: {
            HStack(spacing: 6) {
                Text(current).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(BSMenuButtonStyle())
        .background(BSMenuAnchorView(anchor: anchor))
        .fixedSize()
        .accessibilityLabel(title).accessibilityValue(current)
        .accessibilityAddTraits(.isButton).accessibilityHint("Opens a menu")
    }
}

/// The pop-up's plate: filled with the controls' ground and without an edge, with less room on the right, where the chevron is
private struct BSMenuButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { BSMenuButtonBody(configuration: configuration) }
}

private struct BSMenuButtonBody: View {
    let configuration: ButtonStyle.Configuration
    @Environment(\.isEnabled) private var enabled
    @State private var hover = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(Color.primary)
            .padding(.leading, 9).padding(.trailing, 7)
            .frame(minHeight: 22)
            .background(shape.fill(hover ? BS.trackHover : BS.track))   // no edge: a filled plate on the controls' ground, as the search field
            .opacity(configuration.isPressed ? 0.72 : enabled ? 1 : 0.45)
            .contentShape(shape)
            .onHover { hover = $0 && enabled }
    }
}

/// The view a pop-up's menu opens from, and the menu itself (an NSMenu: SwiftUI's Menu draws its label as AppKit's pop-up button, whatever the label is)
final class BSMenuAnchor {
    weak var view: NSView?

    private final class Target: NSObject {
        let run: () -> Void
        init(_ run: @escaping () -> Void) { self.run = run }
        @objc func go() { run() }
    }

    func pop(_ options: [(tag: String, text: String)], selected: String, choose: @escaping (String) -> Void) {
        guard let view else { return }
        let menu = NSMenu()
        menu.font = .systemFont(ofSize: 13)
        menu.minimumWidth = view.bounds.width
        var current: NSMenuItem?
        for o in options {
            let target = Target { choose(o.tag) }
            let item = NSMenuItem(title: o.text, action: #selector(Target.go), keyEquivalent: "")
            item.target = target
            item.representedObject = target   // the item holds its target: NSMenuItem's target is weak
            if o.tag == selected { item.state = .on; current = item }
            menu.addItem(item)
        }
        // the current item over the plate, its text where the plate's is (the menu's check column is about 18 pt wide)
        let top = view.isFlipped ? 0 : view.bounds.height
        menu.popUp(positioning: current, at: NSPoint(x: -9, y: top + (view.isFlipped ? -1 : 1)), in: view)
    }
}

private struct BSMenuAnchorView: NSViewRepresentable {
    let anchor: BSMenuAnchor
    func makeNSView(context: Context) -> NSView { let v = NSView(); anchor.view = v; return v }
    func updateNSView(_ v: NSView, context: Context) { anchor.view = v }
}

// MARK: - Slider

/// A 4 pt track filled with the accent up to an 18 pt white thumb, with a 2 pt mark at each stop when there are few. Drag or click anywhere on it; the arrow keys move it a stop
struct BSSlider: View {
    @Binding var value: Double
    let bounds: ClosedRange<Double>
    var step: Double? = nil
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appearsActive) private var active
    @State private var dragging = false
    static let thumb: CGFloat = 18

    private var stops: Int {
        guard let step, step > 0 else { return 0 }
        let n = Int(((bounds.upperBound - bounds.lowerBound) / step).rounded()) + 1
        return n <= 11 ? n : 0   // more marks than that read as a texture, not as stops
    }

    private func set(_ fraction: Double) {
        var v = bounds.lowerBound + min(max(fraction, 0), 1) * (bounds.upperBound - bounds.lowerBound)
        if let step, step > 0 { v = bounds.lowerBound + ((v - bounds.lowerBound) / step).rounded() * step }
        v = min(max(v, bounds.lowerBound), bounds.upperBound)
        if v != value { value = v }
    }

    private func nudge(_ by: Int) {
        let s = step ?? (bounds.upperBound - bounds.lowerBound) / 20
        let v = min(max(value + Double(by) * s, bounds.lowerBound), bounds.upperBound)
        onEditingChanged(true); value = v; onEditingChanged(false)
    }

    var body: some View {
        GeometryReader { g in
            let t = Self.thumb, w = g.size.width, h = g.size.height, usable = max(w - t, 1)
            let span = bounds.upperBound - bounds.lowerBound
            let fraction = span > 0 ? min(max((value - bounds.lowerBound) / span, 0), 1) : 0
            let x = t / 2 + usable * fraction
            ZStack {
                Capsule().fill(BS.track).frame(width: usable + 4, height: 4).position(x: w / 2, y: h / 2)
                Capsule().fill(active && enabled ? Color.accentColor : Color.gray).frame(width: max(x - t / 2 + 2, 4), height: 4).position(x: (t / 2 - 2 + x) / 2, y: h / 2)
                if stops > 1 {
                    ForEach(0..<stops, id: \.self) { i in
                        Capsule().fill(BS.tick).frame(width: 2, height: 8).position(x: t / 2 + usable * Double(i) / Double(stops - 1), y: h / 2)
                    }
                }
                Circle().fill(Color.white)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                    .shadow(color: BS.thumbShadow, radius: 1.5, y: 1)
                    .frame(width: t, height: t).position(x: x, y: h / 2)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { d in
                    guard enabled else { return }
                    if !dragging { dragging = true; onEditingChanged(true) }
                    set((d.location.x - t / 2) / usable)
                }
                .onEnded { _ in if dragging { dragging = false; onEditingChanged(false) } })
        }
        .frame(height: 20)
        .opacity(enabled ? 1 : 0.45)
        .focusable()
        .onKeyPress(.leftArrow) { nudge(-1); return .handled }
        .onKeyPress(.rightArrow) { nudge(1); return .handled }
        .accessibilityElement()
        .accessibilityAdjustableAction { $0 == .increment ? nudge(1) : nudge(-1) }
    }
}

// MARK: - Window

extension View {
    /// The window's controls in Bowshot's look: every button and switch that does not name a style of its own
    func bowshotControls() -> some View { self.buttonStyle(.bs).toggleStyle(.bs) }
}
