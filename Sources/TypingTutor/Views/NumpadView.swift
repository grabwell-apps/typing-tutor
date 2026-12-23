import TypingTutorCore
import SwiftUI

/// On-screen numeric keypad for the number-pad course, drawn like `KeyboardView`:
/// finger colours, the next key outlined and lifted, and a flash for each press.
struct NumpadView: View {
    enum Mode {
        case guide(next: Character?, flash: (code: UInt16, correct: Bool)?)
        case display(highlight: Set<Character>)
    }

    @Environment(\.theme) private var theme
    let layout: KeyboardLayoutMap
    var mode: Mode
    var maxWidth: CGFloat = 260

    var body: some View {
        // Keys and typed text keep their physical left-to-right order in right-to-left languages.
        content.environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder private var content: some View {
        GeometryReader { geo in
            let unit = min(geo.size.width, maxWidth) / CGFloat(NumericKeypad.columns)
            ZStack(alignment: .topLeading) {
                ForEach(NumericKeypad.keys) { key in
                    keyView(key, unit: unit)
                        .offset(x: CGFloat(key.column) * unit, y: CGFloat(key.row) * unit)
                }
            }
            .frame(width: unit * CGFloat(NumericKeypad.columns), height: unit * CGFloat(NumericKeypad.rows), alignment: .topLeading)
            .frame(maxWidth: .infinity)
        }
        .aspectRatio(CGFloat(NumericKeypad.columns) / CGFloat(NumericKeypad.rows), contentMode: .fit)
        .frame(maxWidth: maxWidth)
        .accessibilityHidden(true)
    }

    private func keyView(_ key: NumericKeypad.Key, unit: CGFloat) -> some View {
        let gap = unit * 0.1
        let w = unit * CGFloat(key.width) - gap
        let h = unit * CGFloat(key.height) - gap
        let style = keyStyle(key)
        let shape = RoundedRectangle(cornerRadius: unit * 0.14, style: .continuous)
        return ZStack {
            shape.fill(style.fill)
            shape.strokeBorder(style.stroke, lineWidth: style.strokeWidth)
            Text(caption(key))
                .font(.system(size: key.label == nil ? unit * 0.34 : unit * 0.2, weight: .medium, design: .rounded))
                .foregroundStyle(style.text)
            if key.hasBump {
                Capsule().fill(style.text.opacity(0.45))
                    .frame(width: unit * 0.22, height: unit * 0.05)
                    .offset(y: unit * 0.3)
            }
        }
        .frame(width: w, height: h)
        .overlay {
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
    }

    private func caption(_ key: NumericKeypad.Key) -> String {
        if let label = key.label { return label }
        return layout.keypadCharacter(code: key.keyCode).map(String.init) ?? ""
    }

    private struct KeyStyle {
        var fill: Color
        var stroke: Color
        var text: Color
        var strokeWidth: CGFloat = 1
        var pressed = false
        var emphasized = false
    }

    private func keyStyle(_ key: NumericKeypad.Key) -> KeyStyle {
        let p = theme.palette
        var style = KeyStyle(fill: theme.fingerColors ? theme.fingerFill(key.finger) : p.key, stroke: p.keyStroke, text: p.keyText)
        func highlight() {
            style.fill = theme.accent
            style.text = .white
            style.stroke = theme.accent
            style.strokeWidth = 2
            style.emphasized = true
        }
        switch mode {
        case .guide(let next, let flash):
            if let next, next == "\n" ? key.keyCode == NumericKeypad.enterCode : layout.keypadCode(of: next) == key.keyCode {
                highlight()
            }
            if let flash, flash.code == key.keyCode {
                style.pressed = true
                if !flash.correct {
                    style.fill = p.error
                    style.text = .white
                    style.stroke = p.error
                }
            }
        case .display(let set):
            if let c = layout.keypadCharacter(code: key.keyCode), set.contains(c) { highlight() }
        }
        return style
    }
}

/// Which finger types the next keypad key.
struct KeypadFingerHint: View {
    @Environment(\.theme) private var theme
    let layout: KeyboardLayoutMap
    let next: Character?

    var body: some View {
        HStack(spacing: 8) {
            if let finger {
                Circle().fill(FingerColors.base(finger.kind, dark: theme.palette.isDark)).frame(width: 10, height: 10)
                (finger == .thumb ? Text("Right thumb") : Text(finger.displayName)).fontWeight(.medium)
            } else {
                Text(" ")
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(theme.palette.textPrimary)
        .frame(height: 18)
    }

    private var finger: Finger? {
        guard let next else { return nil }
        let code = next == "\n" ? NumericKeypad.enterCode : layout.keypadCode(of: next)
        return code.flatMap(NumericKeypad.key(forCode:))?.finger
    }
}
