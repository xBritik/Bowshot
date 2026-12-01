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
    // Bowshot: a range's named values (Ocarina of Time's Potato, 720p, Native) as fractions of the slider's width, written under it at their steps
    private var markPlaces: [(name: String, at: Double)] {
        guard let marks = s.marks, let lo = s.min, let hi = s.max, hi > lo else { return [] }
        return marks.compactMap { mk in mk.count == 2 ? Double(mk[0]).map { (name: mk[1], at: ($0 - lo) / (hi - lo)) } : nil }.filter { $0.at >= 0 && $0.at <= 1 }
    }

    // Bowshot: where each mark's name goes. A name runs right from its step, or left of it when it would pass the track's end (the last mark, or one close to the end).
    // Names are about 6 points a character. Each takes the first place, line by line (up to three), where it touches no name already placed, so Potato, 720p, Native and
    // Dynamic never overlap, however narrow the slider (the Mac's settings window puts it in the value column)
    struct MarkPlace: Identifiable { let id: Int; let name: String; let x: Double; let trailing: Bool; let row: Int }
    static let markRows = 3
    func markLayout(width: Double) -> [MarkPlace] {
        var taken = [[ClosedRange<Double>]](repeating: [], count: Self.markRows), out: [MarkPlace] = []
        for (i, m) in markPlaces.enumerated() {
            let x = 10 + m.at * (width - 20), w = Double(m.name.count) * 6 + 16
            let spans = [(false, (x - 4)...(x - 4 + w)), (true, (x - w + 4)...(x + 4))]
            let canRun = m.at <= 0.99 && x - 4 + w <= width
            var pick = (row: Self.markRows - 1, trailing: true, span: spans[1].1)   // nowhere free: the last line
            search: for row in 0..<Self.markRows {
                for (trailing, span) in spans where canRun || trailing {
                    if taken[row].allSatisfy({ !($0.lowerBound - 6 <= span.upperBound && span.lowerBound - 6 <= $0.upperBound) }) { pick = (row, trailing, span); break search }
                }
            }
            taken[pick.row].append(pick.span)
            out.append(MarkPlace(id: i, name: m.name, x: x, trailing: pick.trailing, row: pick.row))
        }
        return out
    }

    private var settingLabel: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(s.label)
            if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(.secondary) }
        }
    }

    var body: some View {
        Group {
            switch s.kind {
            case "choice":
                Picker(selection: m.binding(s)) {
                    ForEach(offeredOptions(s, current: m.values[s.env]), id: \.[0]) { Text($0[1] + ($0[0] == s.def ? " (default)" : "")).tag($0[0]) }   // Bowshot: the default named
                } label: {
                    settingLabel
                }
                .pickerStyle(.menu)
            case "range":
                switch m.rangeDisplay(s) {
                case .slider(let value, let bounds, let step, let label):
                    let shown = label + (abs(value - (Double(s.def) ?? .nan)) < 1e-4 ? " (default)" : "")   // Bowshot: "(default)" after the default value
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            settingLabel
                            Spacer()
                            Text(shown).monospacedDigit().foregroundStyle(.secondary)
                        }
                        // Bowshot: the marks hang from the slider itself (an overlay as wide as its track), so they stay under their steps whatever width the form gives
                        // the slider: on the Mac a grouped Form puts it in the value column, narrower than the row. Labels hidden, it takes the row's whole width.
                        // 4 decimals, so a step stays on its whole size (0.6667 of the game's own size, not 0.67)
                        Slider(value: Binding(get: { s.validRangeValue(m.values[s.env] ?? s.def) ?? value },
                                              set: { m.values[s.env] = String(format: "%.4f", $0) }),
                               in: bounds, step: step)
                            .labelsHidden()
                            .accessibilityLabel(s.label)
                            .accessibilityValue(shown)
                            .padding(.bottom, markPlaces.isEmpty ? 0 : 16 + 12 * Double(Self.markRows - 1))
                            .overlay(alignment: .bottom) {
                                if !markPlaces.isEmpty {
                                    GeometryReader { g in   // the thumb's centre, and the step ticks, stop about 10 points inside each end of the track
                                        ForEach(markLayout(width: g.size.width)) { l in
                                            // ▲ under its step: the name runs right from it, or left when it would pass the track's end
                                            Text(l.trailing ? l.name + " ▲" : "▲ " + l.name)
                                                .font(.caption2).foregroundStyle(.secondary).fixedSize()
                                                .frame(width: 0, alignment: l.trailing ? .trailing : .leading)
                                                .position(x: l.x + (l.trailing ? 4 : -4), y: 7 + Double(l.row) * 12)
                                        }
                                    }
                                    .frame(height: 14 + 12 * Double(Self.markRows - 1))
                                    .accessibilityHidden(true)
                                }
                            }
                    }
                case .raw(let text):
                    HStack {
                        settingLabel
                        Spacer()
                        Text(text).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            default:
                Toggle(isOn: Binding(get: { (m.values[s.env] ?? s.def) == s.onValue }, set: { m.values[s.env] = $0 ? s.onValue : s.offValue })) {
                    settingLabel
                }
            }
        }
        .disabled(locked || !m.isEnabled(s))
        .opacity(m.isEnabled(s) ? 1 : 0.45)   // greyed out until the setting it depends on has the value its label names
    }
}
