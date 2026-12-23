import TypingTutorCore
import SwiftUI

/// Shown before a "New keys" drill: presents each new key large, says which finger types it,
/// and waits for the learner to press it once. The keyboard below highlights the same key.
struct KeyIntroCard: View {
    @Environment(\.theme) private var theme
    let run: RunContext
    let layout: KeyboardLayoutMap
    var onSkip: () -> Void

    @Local private var pulse = false

    var body: some View {
        // The card can still be drawn for a moment after the last key, during its exit animation.
        if run.introStep < run.introKeys.count {
            card(key: run.introKeys[run.introStep])
        }
    }

    private func card(key: Character) -> some View {
        VStack(spacing: 14) {
            HStack {
                Text("Meet the new keys · \(run.introStep + 1) of \(run.introKeys.count)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
                Spacer()
                Button("Skip introduction", action: onSkip)
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.accent)
            }

            HStack(spacing: 28) {
                Text(String(key))
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.palette.textPrimary)
                    .frame(width: 120, height: 120)
                    .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(theme.accent, lineWidth: 3)
                            .scaleEffect(pulse ? 1.08 : 1)
                            .opacity(pulse ? 0.25 : 1)
                    )
                    .id(run.introStep)
                    .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity),
                                            removal: .opacity))

                VStack(alignment: .leading, spacing: 8) {
                    Text(instruction(for: key))
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(theme.palette.textPrimary)
                    Text(fingerText(for: key))
                        .font(.system(size: 15))
                        .foregroundStyle(theme.palette.textSecondary)
                    if let miss = run.introMiss {
                        Label("That was “\(String(miss))”. Find the highlighted key and try again.",
                              systemImage: "exclamationmark.circle")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.palette.error)
                    } else {
                        Text("Look at the highlighted key below, then press it without looking down.")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.palette.textSecondary)
                    }
                }
                .frame(maxWidth: 420, alignment: .leading)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 6) {
                ForEach(0..<run.introKeys.count, id: \.self) { i in
                    Circle()
                        .fill(i < run.introStep ? theme.accent : (i == run.introStep ? theme.accent.opacity(0.5) : theme.palette.grid))
                        .frame(width: 8, height: 8)
                }
            }
            .accessibilityHidden(true)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .combine)
    }

    private func instruction(for key: Character) -> String {
        let k = String(key)
        if run.usesKeypad { return String(localized: "Press \(k) on the number pad") }
        if let strokes = layout.strokes(for: key), strokes.count > 1 || strokes[0].option {
            // Accent keys and Option: name each press in order, as the keys are labelled.
            if strokes.count > 1 {
                return String(localized: "Press \(layout.label(for: strokes[0])), then \(layout.label(for: strokes[1]))")
            }
            let letter = (layout.caps[strokes[0].code]?.base ?? "").uppercased()
            return strokes[0].shift
                ? String(localized: "Hold Option and Shift, then press \(letter)")
                : String(localized: "Hold Option, then press \(letter)")
        }
        guard let loc = layout.location(of: key) else { return String(localized: "Press \(k)") }
        if loc.shift, let shiftCode = layout.shiftKeyCode(for: key) {
            return shiftCode == PhysicalKeyboard.leftShiftCode
                ? String(localized: "Hold the left Shift and press \(k)")
                : String(localized: "Hold the right Shift and press \(k)")
        }
        return String(localized: "Press \(k)")
    }

    private func fingerText(for key: Character) -> String {
        if run.usesKeypad {
            guard let code = layout.keypadCode(of: key), let k = NumericKeypad.key(forCode: code) else { return "" }
            return k.finger.useSentence
        }
        guard let strokes = layout.strokes(for: key) else { return "" }
        // The finger for the letter itself, the last press.
        guard let physical = PhysicalKeyboard.key(forCode: strokes[strokes.count - 1].code) else { return "" }
        return physical.finger.useSentence
    }
}
