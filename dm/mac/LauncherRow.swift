// One launcher setting as a row (a menu, a slider with its percentage, a toggle), shared by the iOS launcher (Launcher.swift) and the Mac app's settings window (dm/mac/Launcher.swift).
// A row whose setting is fixed by an env file or by the launch environment is shown but disabled.
import SwiftUI

extension LauncherModel {
    func binding(_ s: Setting) -> Binding<String> { Binding(get: { self.values[s.env] ?? s.def }, set: { self.values[s.env] = $0 }) }
}

struct SettingRow: View {
    let s: Setting
    @ObservedObject var m: LauncherModel

    private var locked: Bool { m.fixed.contains(s.env) }
    private var note: String {
        guard locked else { return s.note }
        return (s.note.isEmpty ? "" : s.note + " · ") + (m.fromLaunch.contains(s.env) ? "Set at launch" : "Set by an env file")
    }
    // Bowshot: a short note (a cost, the reason a row is greyed out or fixed) stays under the label; a long one is the row's tooltip, so the page stays short
    private static let longNote = 110
    private var inlineNote: String { note.count <= Self.longNote || locked || !m.isEnabled(s) ? note : "" }
    private var changed: Bool { m.isChanged(s) && m.isEnabled(s) }
    private var resetHelp: String { "Reset to \(m.valueText(s, m.baseline(s)))" }
    private var settingLabel: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(s.label)
                // Bowshot: a row that is not at its default carries a small button that puts it back. It is always laid out, only drawn when the row changed, so the row does not grow or shift when it appears
                Button { m.resetRow(s) } label: { Image(systemName: "arrow.counterclockwise").font(.system(size: 11, weight: .bold)).frame(width: 20, height: 20).contentShape(Rectangle()) }
                    .buttonStyle(.borderless).foregroundStyle(Color.accentColor)
                    .opacity(changed ? 1 : 0).allowsHitTesting(changed).accessibilityHidden(!changed)
                    .help("Restore default")
                    .accessibilityLabel("Restore default").accessibilityHint(resetHelp)
            }
            if !inlineNote.isEmpty { Text(inlineNote).font(.subheadline).foregroundStyle(.secondary) }   // 11 pt: the note names a cost the player must read
        }
    }

    var body: some View {
        Group {
            switch s.kind {
            case "choice" where s.env == "DM_MOUSE_CAMERA":   // Bowshot: how the game is played, the tabs of the Controls group (the gamepad's rows or the keyboard and mouse's), as two equal full-width segments: the system segmented control keeps its own width in a Form row
                let options = offeredOptions(s, current: m.values[s.env])
                let selection = m.binding(s)
                HStack(spacing: 2) {
                    ForEach(options, id: \.[0]) { option in
                        let on = selection.wrappedValue == option[0]
                        Button { selection.wrappedValue = option[0] } label: {
                            Text(option[1]).fontWeight(on ? .semibold : .regular).frame(maxWidth: .infinity, minHeight: 26)
                                .background(RoundedRectangle(cornerRadius: 6).fill(on ? Color.accentColor : Color.clear))
                                .foregroundStyle(on ? launcherOnAccent : Color.primary)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(2).background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.2)))
                .accessibilityElement(children: .contain).accessibilityLabel(s.label)
            case "choice":
                Picker(selection: m.binding(s)) {
                    ForEach(offeredOptions(s, current: m.values[s.env]), id: \.[0]) { Text($0[1]).tag($0[0]) }
                } label: {
                    settingLabel
                }
                .pickerStyle(.menu)
            case "range":
                switch m.rangeDisplay(s) {
                case .slider(let value, let bounds, let step, let label):
                    let shown = label
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            settingLabel
                            Spacer()
                            Text(shown).monospacedDigit().foregroundStyle(.secondary)
                        }
                        Slider(value: Binding(get: { s.validRangeValue(m.values[s.env] ?? s.def) ?? value },
                                              set: { m.values[s.env] = String(format: "%.4f", $0) }),
                               in: bounds, step: step)
                            .labelsHidden()
                            .accessibilityLabel(s.label)
                            .accessibilityValue(shown)
                    }
                case .raw(let text):
                    HStack {
                        settingLabel
                        Spacer()
                        Text(text).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            default:
                // greyed out, so it does nothing, and shows Off as apply() will send it (Dynamic resolution below the game's own size)
                Toggle(isOn: Binding(get: { m.isEnabled(s) && (m.values[s.env] ?? s.def) == s.onValue }, set: { m.values[s.env] = $0 ? s.onValue : s.offValue })) {
                    settingLabel
                }
                .controlSize(.mini)   // a mini switch keeps every row of the grouped form the same height
            }
        }
        .help(inlineNote.isEmpty ? note : "")
        .contextMenu { if changed { Button(resetHelp) { m.resetRow(s) } } }
        .accessibilityHint(inlineNote.isEmpty ? note : "")   // a long note is a tooltip for the pointer: VoiceOver reads it as the hint
        .disabled(locked || !m.isEnabled(s))
        .opacity(m.isEnabled(s) ? 1 : 0.45)   // greyed out until the setting it depends on has the value its label names
    }
}

// MARK: - Groups

/// Bowshot: the colours of the window's groups and sidebar pages. The settings people reach for have a colour each; everything under the sidebar's Advanced heading shares one (indigo), on the icon tile of its groups,
/// so the point where the page turns technical shows without tinting its rows
enum GroupStyle {
    static let advanced = Color.indigo
    static var heroRows: Color { Color.accentColor.opacity(0.12) }

    static func symbol(_ title: String) -> (name: String, color: Color) {
        switch title {
        case "Quality": return ("sparkles", .accentColor)
        case "Picture": return ("display", .green)
        case "Game": return ("switch.2", .green)
        case "Microphone": return ("mic.fill", .pink)
        case "Saves": return ("icloud.fill", .cyan)
        case "Controls": return ("gamecontroller.fill", .orange)
        case "Cloud saves": return ("icloud.fill", .cyan)
        case "Debug shortcuts": return ("keyboard.fill", .gray)
        case "Keyboard": return ("keyboard", advanced)
        case "Quality details": return ("slider.horizontal.3", advanced)
        case "Performance": return ("gauge.with.dots.needle.67percent", advanced)
        case "Performance test": return ("stopwatch.fill", advanced)
        case "Advanced settings": return ("gearshape.2.fill", advanced)
        default:
            return title.hasPrefix("Mods") ? ("puzzlepiece.extension.fill", advanced) : ("circle.grid.2x2.fill", .gray)
        }
    }
}

/// A group's heading: its icon on a rounded tile in the group's colour (a Mac System Settings tile: white symbol, 24 pt, radius 6), then its name
struct GroupLabel: View {
    let title: String
    var symbolTitle: String?   // the group whose icon this is, when the heading's text is longer ("Mods (2 on)")
    var tint: Color?
    var suffix: String?   // what sets a group apart from the one of the same name ('Advanced')
    init(_ title: String, symbolTitle: String? = nil, tint: Color? = nil, suffix: String? = nil) { self.title = title; self.symbolTitle = symbolTitle; self.tint = tint; self.suffix = suffix }

    var body: some View {
        let style = GroupStyle.symbol(symbolTitle ?? title)
        HStack(spacing: 8) {
            Image(systemName: style.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill((tint ?? style.color).gradient))
                .accessibilityHidden(true)
            Text(title).font(.headline)
            if let suffix { Text(suffix).font(.subheadline).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// The row background of a tinted group; a nil tint leaves the grouped form's own. A grouped Form on the Mac ignores listRowBackground, so the tint is drawn by the row itself: a plate as
    /// large as the row's insets (10 pt across, 10 up and down: the rows are that far apart) around the content, which takes no more room than the content did; the card's rounded corners clip it
    @ViewBuilder func rowTint(_ tint: Color?) -> some View {
        if let tint {
            self.padding(.horizontal, 10).padding(.vertical, 10).frame(maxWidth: .infinity, alignment: .leading).background(tint)
                .padding(.horizontal, -10).padding(.vertical, -10)
        } else { self }
    }
}
