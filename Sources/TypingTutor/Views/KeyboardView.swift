import TypingTutorCore
import SwiftUI

/// On-screen keyboard. Shows the user's own layout, finger colours, the next key to press,
/// a heatmap of miss rates, or how long each key takes.
struct KeyboardView: View {
    enum Mode {
        case guide(next: Character?, flash: (code: UInt16, correct: Bool)?)
        case heatmap([String: KeyStat])
        /// Key time against the typist's usual, by lower-case key (see `KeySpeed.relative`).
        case speed([String: Double])
        case picker(selected: Set<Character>, onToggle: (Character) -> Void)
        case display(highlight: Set<Character>)
    }

    @Environment(\.theme) private var theme
    @Environment(\.keyboardShape) private var shape
    let layout: KeyboardLayoutMap
    var mode: Mode
    var maxWidth: CGFloat = 820
    /// An accent key has been pressed and the second key is due (guide mode).
    var composing = false

    var body: some View {
        // Keys and typed text keep their physical left-to-right order in right-to-left languages.
        content.environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder private var content: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width, maxWidth) / PhysicalKeyboard.unitsPerRow
            VStack(spacing: unit * 0.1) {
                ForEach(Array(shape.rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: unit * 0.1) {
                        ForEach(row) { key in
                            keyView(key, unit: unit)
                        }
                    }
                }
            }
            .frame(width: unit * PhysicalKeyboard.unitsPerRow, alignment: .center)
            .frame(maxWidth: .infinity)
        }
        .aspectRatio(PhysicalKeyboard.unitsPerRow / 4.95, contentMode: .fit)
        .frame(maxWidth: maxWidth)
    }

    // MARK: - Key

    @ViewBuilder
    private func keyView(_ key: PhysicalKey, unit: CGFloat) -> some View {
        let w = unit * key.width - unit * 0.1
        let h = unit * 0.9
        let style = keyStyle(key)
        let shape = RoundedRectangle(cornerRadius: unit * 0.14, style: .continuous)
        let content = ZStack {
            shape.fill(style.fill)
            shape.strokeBorder(style.stroke, lineWidth: style.strokeWidth)
            caption(key, unit: unit, color: style.text)
            if key.hasBump {
                Capsule().fill(style.text.opacity(0.45))
                    .frame(width: unit * 0.22, height: unit * 0.05)
                    .offset(y: unit * 0.3)
            }
        }
        .frame(width: w, height: h)
        .overlay {
            // Highlight by outline and lift as well as colour, so it never relies on hue alone
            // (the accent can match a finger colour).
            if style.emphasized {
                RoundedRectangle(cornerRadius: unit * 0.18, style: .continuous)
                    .strokeBorder(theme.palette.textPrimary, lineWidth: max(2, unit * 0.05))
                    .padding(-unit * 0.06)
            }
        }
        .shadow(color: style.emphasized ? theme.accent.opacity(0.55) : .clear, radius: unit * 0.18)
        .zIndex(style.emphasized ? 1 : 0)
        .scaleEffect(style.pressed ? 0.94 : 1)
        .animation(.easeOut(duration: 0.12), value: style.pressed)

        if case .picker(_, let onToggle) = mode, let c = baseCharacter(key) {
            content.onTapGesture { onToggle(c) }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Key \(String(c))")
        } else {
            content.accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func caption(_ key: PhysicalKey, unit: CGFloat, color: Color) -> some View {
        switch key.role {
        case .character:
            let caps = key.keyCode.flatMap { layout.caps[$0] }
            let base = caps?.base ?? ""
            let shifted = caps?.shifted ?? ""
            if base.count == 1, let b = base.first, b.isLetter, shifted == base.uppercased() {
                Text(base.uppercased()).font(.system(size: unit * 0.36, weight: .medium, design: .rounded))
                    .foregroundStyle(color)
            } else {
                VStack(spacing: 0) {
                    Text(shifted).font(.system(size: unit * 0.24, weight: .regular, design: .rounded))
                    Text(base).font(.system(size: unit * 0.3, weight: .medium, design: .rounded))
                }
                .foregroundStyle(color)
            }
        case .space:
            EmptyView()
        default:
            Text(label(for: key.role)).font(.system(size: unit * 0.2, weight: .medium))
                .foregroundStyle(color.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: key.finger.isLeftHand ? .leading : .trailing)
                .padding(.horizontal, unit * 0.12)
        }
    }

    private func label(for role: KeyRole) -> String {
        switch role {
        // Key cap engravings; translators may keep the English ones, as many Mac keyboards do.
        case .tab: return String(localized: "tab")
        case .capsLock: return String(localized: "caps lock")
        case .returnKey: return String(localized: "return")
        case .delete: return String(localized: "delete")
        case .leftShift, .rightShift: return String(localized: "shift")
        case .label(let s): return s
        default: return ""
        }
    }

    private func baseCharacter(_ key: PhysicalKey) -> Character? {
        guard let code = key.keyCode else { return nil }
        return layout.character(code: code, shifted: false)
    }

    // MARK: - Colours

    private struct KeyStyle {
        var fill: Color
        var stroke: Color
        var text: Color
        var strokeWidth: CGFloat = 1
        var pressed = false
        var emphasized = false

        mutating func highlight(_ accent: Color) {
            fill = accent
            text = .white
            stroke = accent
            strokeWidth = 2
            emphasized = true
        }
    }

    private func restingFill(_ key: PhysicalKey) -> Color {
        let p = theme.palette
        if key.keyCode == nil { return p.key.opacity(0.55) }
        return theme.fingerColors ? theme.fingerFill(key.finger) : p.key
    }

    private func keyStyle(_ key: PhysicalKey) -> KeyStyle {
        let p = theme.palette
        var style = KeyStyle(fill: restingFill(key), stroke: p.keyStroke, text: p.keyText)
        if key.keyCode == nil { style.text = p.keyText.opacity(0.5) }

        switch mode {
        case .guide(let next, let flash):
            if let next, let target = targetKeys(for: next), target.contains(key.keyCode ?? 9999) {
                style.highlight(theme.accent)
            }
            if let flash, flash.code == key.keyCode {
                style.pressed = true
                if !flash.correct {
                    style.fill = p.error
                    style.text = .white
                    style.stroke = p.error
                }
            }
        case .heatmap(let stats):
            style.fill = p.key
            if let c = baseCharacter(key) {
                let stat = mergedStat(for: c, in: stats)
                if stat.attempts >= 5 {
                    style.fill = Heatmap.color(missRate: stat.missRate, dark: p.isDark)
                    style.text = Heatmap.textColor(missRate: stat.missRate, palette: p)
                }
            }
        case .speed(let relative):
            style.fill = p.key
            if let c = baseCharacter(key), let r = relative[String(c).lowercased()] {
                style.fill = SpeedScale.color(relative: r, dark: p.isDark)
                style.text = SpeedScale.textColor(relative: r, palette: p)
            }
        case .picker(let selected, _):
            if let c = baseCharacter(key), selected.contains(c) {
                style.highlight(theme.accent)
            }
        case .display(let highlight):
            // Every key a character needs, so á lights both the accent key and A.
            let strokes = highlight.flatMap { layout.strokes(for: $0) ?? [] }
            var codes = Set(strokes.map(\.code))
            if strokes.contains(where: \.option) {
                codes.formUnion([PhysicalKeyboard.leftOptionCode, PhysicalKeyboard.rightOptionCode])
            }
            if let code = key.keyCode, codes.contains(code) {
                style.highlight(theme.accent)
            }
        }
        return style
    }

    /// Key codes to light up for a character's next key press, with Shift and Option on the other hand.
    private func targetKeys(for character: Character) -> Set<UInt16>? {
        guard let step = GuideStep(character, layout: layout, composing: composing) else { return nil }
        return step.keyCodes
    }

    private func mergedStat(for base: Character, in stats: [String: KeyStat]) -> KeyStat {
        var stat = stats[String(base)] ?? KeyStat()
        let upper = String(base).uppercased()
        if upper != String(base), let s = stats[upper] { stat.merge(s) }
        return stat
    }
}

/// Sequential single-hue (orange) scale for miss rates, light → dark with magnitude.
enum Heatmap {
    static let maxRate = 0.25
    private static let light: [UInt32] = [0xFDE6D6, 0xFBC9A6, 0xF8A877, 0xF47230, 0xD45A1A, 0xA84410, 0x7E320B]
    private static let dark: [UInt32] = [0x3A2417, 0x5C3017, 0x8A4014, 0xC0561A, 0xE76624, 0xF39058, 0xF9BD94]

    static func step(_ rate: Double) -> Int {
        let t = max(0, min(1, rate / maxRate))
        return min(6, Int((t * 6).rounded()))
    }

    static func color(missRate: Double, dark isDark: Bool) -> Color {
        Color(hex: (isDark ? dark : light)[step(missRate)])
    }

    static func textColor(missRate: Double, palette: Palette) -> Color {
        let s = step(missRate)
        return palette.isDark ? (s >= 4 ? Color(hex: 0x1A1A1A) : palette.keyText) : (s >= 3 ? .white : palette.keyText)
    }

    static var legendStops: [Color] { (0...6).map { Color(hex: light[$0]) } }
    static func legendStops(dark isDark: Bool) -> [Color] { (0...6).map { Color(hex: (isDark ? dark : light)[$0]) } }
}

/// Sequential single-hue (blue) scale for key times: pale at or under the typist's usual time, dark at twice it.
enum SpeedScale {
    static let low = 0.8, high = 2.0
    private static let light: [UInt32] = [0xE3EEFA, 0xC2D9F2, 0x97BCE6, 0x6A9AD6, 0x3C70B4, 0x2E5C9D, 0x1F4374]
    private static let dark: [UInt32] = [0x1A2838, 0x1F3A5A, 0x26507F, 0x3168A8, 0x4C87CC, 0x7CA9DD, 0xB0CCEE]

    static func step(_ relative: Double) -> Int {
        let t = max(0, min(1, (relative - low) / (high - low)))
        return min(6, Int((t * 6).rounded()))
    }

    static func color(relative: Double, dark isDark: Bool) -> Color {
        Color(hex: (isDark ? dark : light)[step(relative)])
    }

    static func textColor(relative: Double, palette: Palette) -> Color {
        let s = step(relative)
        return palette.isDark ? (s >= 4 ? Color(hex: 0x1A1A1A) : palette.keyText) : (s >= 4 ? .white : palette.keyText)
    }

    static func legendStops(dark isDark: Bool) -> [Color] { (0...6).map { Color(hex: (isDark ? dark : light)[$0]) } }
}

/// The next key press for a character: the only one, or the accent key and then the second key.
struct GuideStep {
    let stroke: KeyStroke
    /// 0 or 1; `count` is 2 for an accent key followed by a letter.
    let index: Int
    let count: Int

    init?(_ character: Character, layout: KeyboardLayoutMap, composing: Bool) {
        guard let strokes = layout.strokes(for: character) else { return nil }
        index = strokes.count > 1 && composing ? 1 : 0
        count = strokes.count
        stroke = strokes[index]
    }

    var key: PhysicalKey? { PhysicalKeyboard.key(forCode: stroke.code) }
    var isLeftHand: Bool { key?.finger.isLeftHand ?? true }

    /// The key, plus Shift and Option on the other hand when the press needs them.
    var keyCodes: Set<UInt16> {
        var codes: Set<UInt16> = [stroke.code]
        if stroke.shift { codes.insert(isLeftHand ? PhysicalKeyboard.rightShiftCode : PhysicalKeyboard.leftShiftCode) }
        if stroke.option { codes.insert(isLeftHand ? PhysicalKeyboard.rightOptionCode : PhysicalKeyboard.leftOptionCode) }
        return codes
    }
}

/// One finger-colour legend line: which finger types the next key.
struct FingerHint: View {
    @Environment(\.theme) private var theme
    let layout: KeyboardLayoutMap
    let next: Character?
    var composing = false

    var body: some View {
        HStack(spacing: 8) {
            if let next, let step = GuideStep(next, layout: layout, composing: composing), let key = step.key {
                Circle().fill(FingerColors.base(key.finger.kind, dark: theme.palette.isDark)).frame(width: 10, height: 10)
                Text(key.finger.displayName).fontWeight(.medium)
                if step.stroke.shift {
                    Text(step.isLeftHand ? "+ Shift with the right little finger" : "+ Shift with the left little finger")
                        .foregroundStyle(theme.palette.textSecondary)
                }
                if step.stroke.option {
                    Text("+ Option").foregroundStyle(theme.palette.textSecondary)
                }
                if step.count > 1 {
                    (step.index == 0 ? Text("· accent key first, then the letter") : Text("· now the letter"))
                        .foregroundStyle(theme.palette.textSecondary)
                }
            } else {
                Text(" ")
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(theme.palette.textPrimary)
        .frame(height: 18)
    }
}

private struct KeyboardShapeKey: EnvironmentKey {
    static let defaultValue: KeyboardShape = .ansi
}

extension EnvironmentValues {
    /// The physical keyboard shape to draw (ANSI, ISO or JIS).
    var keyboardShape: KeyboardShape {
        get { self[KeyboardShapeKey.self] }
        set { self[KeyboardShapeKey.self] = newValue }
    }
}
