import TypingTutorCore
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Every colour the UI uses, by role. Views never use raw colours.
struct Palette {
    var isDark: Bool
    var background: Color
    var sidebar: Color
    var sidebarText: Color
    var panel: Color
    var panelStroke: Color
    var raised: Color // cards inside panels
    var key: Color
    var keyStroke: Color
    var keyText: Color
    var textPrimary: Color
    var textSecondary: Color
    var untyped: Color
    var correct: Color
    var error: Color
    var errorBackground: Color
    var success: Color
    var warning: Color
    var grid: Color
    /// Tint mixed into finger-colour key fills: 0 = pure key colour, 1 = pure finger colour.
    var fingerTintStrength: Double
}

enum ThemeID: String, CaseIterable, Identifiable {
    case automatic, classic, fresh, midnight, paper, contrast
    var id: String { rawValue }

    var name: String {
        switch self {
        case .automatic: return String(localized: "Automatic")
        case .classic: return String(localized: "Classic")
        case .fresh: return String(localized: "Fresh")
        case .midnight: return String(localized: "Midnight")
        case .paper: return String(localized: "Paper")
        case .contrast: return String(localized: "High Contrast")
        }
    }

    var blurb: String {
        switch self {
        case .automatic: return String(localized: "Classic by day, Midnight at night")
        case .classic: return String(localized: "Soft periwinkle keys and airy panels")
        case .fresh: return String(localized: "Clean white, minimal and modern")
        case .midnight: return String(localized: "Deep navy for low light")
        case .paper: return String(localized: "Warm, calm and easy on the eyes")
        case .contrast: return String(localized: "Maximum legibility")
        }
    }

    func palette(for scheme: ColorScheme) -> Palette {
        switch self {
        case .automatic: return scheme == .dark ? Self.midnightPalette : Self.classicPalette
        case .classic: return Self.classicPalette
        case .fresh: return Self.freshPalette
        case .midnight: return Self.midnightPalette
        case .paper: return Self.paperPalette
        case .contrast: return Self.contrastPalette
        }
    }

    var forcedScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .midnight, .contrast: return .dark
        default: return .light
        }
    }

    static let classicPalette = Palette(
        isDark: false,
        background: Color(hex: 0xEEF2FB), sidebar: Color(hex: 0xE2E8F7), sidebarText: Color(hex: 0x24304D),
        panel: Color(hex: 0xFFFFFF), panelStroke: Color(hex: 0xD3DBF1), raised: Color(hex: 0xF5F7FD),
        key: Color(hex: 0xE4E9FA), keyStroke: Color(hex: 0xB7C2E8), keyText: Color(hex: 0x27335A),
        textPrimary: Color(hex: 0x1E2A44), textSecondary: Color(hex: 0x5B6785), untyped: Color(hex: 0x8A94AD),
        correct: Color(hex: 0x1E2A44), error: Color(hex: 0xC8322F), errorBackground: Color(hex: 0xFBE0DF),
        success: Color(hex: 0x0E8A2A), warning: Color(hex: 0xB86E00), grid: Color(hex: 0xDDE3F2),
        fingerTintStrength: 0.42)

    static let freshPalette = Palette(
        isDark: false,
        background: Color(hex: 0xF7F8FA), sidebar: Color(hex: 0xFFFFFF), sidebarText: Color(hex: 0x16181D),
        panel: Color(hex: 0xFFFFFF), panelStroke: Color(hex: 0xE3E6EB), raised: Color(hex: 0xF7F8FA),
        key: Color(hex: 0xFFFFFF), keyStroke: Color(hex: 0xD4D8DF), keyText: Color(hex: 0x2A2E36),
        textPrimary: Color(hex: 0x16181D), textSecondary: Color(hex: 0x60656F), untyped: Color(hex: 0x9AA0AA),
        correct: Color(hex: 0x16181D), error: Color(hex: 0xD03A3A), errorBackground: Color(hex: 0xFDE4E4),
        success: Color(hex: 0x0E8A2A), warning: Color(hex: 0xB86E00), grid: Color(hex: 0xEBEDF0),
        fingerTintStrength: 0.38)

    static let midnightPalette = Palette(
        isDark: true,
        background: Color(hex: 0x10141D), sidebar: Color(hex: 0x161B27), sidebarText: Color(hex: 0xDDE3EE),
        panel: Color(hex: 0x1A2030), panelStroke: Color(hex: 0x2A3348), raised: Color(hex: 0x212839),
        key: Color(hex: 0x262E42), keyStroke: Color(hex: 0x3A4560), keyText: Color(hex: 0xDCE2EE),
        textPrimary: Color(hex: 0xE8ECF4), textSecondary: Color(hex: 0x9AA4BA), untyped: Color(hex: 0x6E7890),
        correct: Color(hex: 0xE8ECF4), error: Color(hex: 0xFF6B66), errorBackground: Color(hex: 0x4A2326),
        success: Color(hex: 0x2FBF4F), warning: Color(hex: 0xF0A93B), grid: Color(hex: 0x2A3246),
        fingerTintStrength: 0.38)

    static let paperPalette = Palette(
        isDark: false,
        background: Color(hex: 0xF4EEE2), sidebar: Color(hex: 0xECE3D2), sidebarText: Color(hex: 0x3A2F22),
        panel: Color(hex: 0xFFFBF3), panelStroke: Color(hex: 0xE2D6BF), raised: Color(hex: 0xF7F0E3),
        key: Color(hex: 0xF0E7D6), keyStroke: Color(hex: 0xCDBD9E), keyText: Color(hex: 0x3A2F22),
        textPrimary: Color(hex: 0x33291D), textSecondary: Color(hex: 0x76684F), untyped: Color(hex: 0xA39577),
        correct: Color(hex: 0x33291D), error: Color(hex: 0xB8382B), errorBackground: Color(hex: 0xF6DCD2),
        success: Color(hex: 0x2F7D32), warning: Color(hex: 0xA86400), grid: Color(hex: 0xE6DCC8),
        fingerTintStrength: 0.36)

    static let contrastPalette = Palette(
        isDark: true,
        background: Color(hex: 0x000000), sidebar: Color(hex: 0x0B0B0B), sidebarText: Color(hex: 0xFFFFFF),
        panel: Color(hex: 0x0B0B0B), panelStroke: Color(hex: 0xFFFFFF, opacity: 0.75), raised: Color(hex: 0x161616),
        key: Color(hex: 0x141414), keyStroke: Color(hex: 0xFFFFFF, opacity: 0.85), keyText: Color(hex: 0xFFFFFF),
        textPrimary: Color(hex: 0xFFFFFF), textSecondary: Color(hex: 0xD6D6D6), untyped: Color(hex: 0xB0B0B0),
        correct: Color(hex: 0xFFFFFF), error: Color(hex: 0xFF5A5A), errorBackground: Color(hex: 0x5A0000),
        success: Color(hex: 0x4CE06A), warning: Color(hex: 0xFFC233), grid: Color(hex: 0x3A3A3A),
        fingerTintStrength: 0.5)
}

enum AccentChoice: String, CaseIterable, Identifiable {
    case blue, sky, teal, green, purple, pink, orange, red, graphite
    var id: String { rawValue }

    var name: String {
        switch self {
        case .blue: return String(localized: "Blue")
        case .sky: return String(localized: "Sky")
        case .teal: return String(localized: "Teal")
        case .green: return String(localized: "Green")
        case .purple: return String(localized: "Purple")
        case .pink: return String(localized: "Pink")
        case .orange: return String(localized: "Orange")
        case .red: return String(localized: "Red")
        case .graphite: return String(localized: "Graphite")
        }
    }

    /// Accent tuned for each surface so white text and marks stay legible.
    func color(dark: Bool) -> Color {
        switch self {
        case .blue: return Color(hex: dark ? 0x4A8FF0 : 0x2563D9)
        case .sky: return Color(hex: dark ? 0x3BB0EA : 0x0E7FC0)
        case .teal: return Color(hex: dark ? 0x2EC4B6 : 0x0F8A80)
        case .green: return Color(hex: dark ? 0x3CC064 : 0x1E8A3E)
        case .purple: return Color(hex: dark ? 0x9C82F2 : 0x6A45D6)
        case .pink: return Color(hex: dark ? 0xF06AA0 : 0xC7336F)
        case .orange: return Color(hex: dark ? 0xF39A3D : 0xC2610C)
        case .red: return Color(hex: dark ? 0xF26464 : 0xC93434)
        case .graphite: return Color(hex: dark ? 0xA3ACBD : 0x4E5666)
        }
    }
}

/// Finger identity colours: tints of the reference categorical palette, in its validated
/// colour-blind-safe adjacent order (index, middle, ring, little, thumb).
enum FingerColors {
    static func base(_ kind: FingerKind, dark: Bool) -> Color {
        switch kind {
        case .index: return Color(hex: dark ? 0x338CED : 0x257DE0)
        case .middle: return Color(hex: dark ? 0xE76624 : 0xF47230)
        case .ring: return Color(hex: dark ? 0x00A888 : 0x00B894)
        case .pinky: return Color(hex: dark ? 0xD28E05 : 0xF2A600)
        case .thumb: return Color(hex: dark ? 0xE24D8B : 0xEE7FAC)
        }
    }
}

struct Theme {
    var id: ThemeID
    var palette: Palette
    var accent: Color
    var fingerColors: Bool

    func fingerFill(_ finger: Finger) -> Color {
        let base = FingerColors.base(finger.kind, dark: palette.isDark)
        return palette.key.blended(with: base, amount: palette.fingerTintStrength)
    }
}

extension Color {
    /// Linear sRGB blend (works on macOS 14, unlike `Color.mix`).
    func blended(with other: Color, amount: Double) -> Color {
        let a = NSColor(self).usingColorSpace(.sRGB) ?? .gray
        let b = NSColor(other).usingColorSpace(.sRGB) ?? .gray
        let t = max(0, min(1, amount))
        return Color(.sRGB,
                     red: a.redComponent + (b.redComponent - a.redComponent) * t,
                     green: a.greenComponent + (b.greenComponent - a.greenComponent) * t,
                     blue: a.blueComponent + (b.blueComponent - a.blueComponent) * t,
                     opacity: a.alphaComponent + (b.alphaComponent - a.alphaComponent) * t)
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme(id: .classic, palette: ThemeID.classicPalette,
                                    accent: AccentChoice.blue.color(dark: false), fingerColors: true)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

// MARK: - Shared styling

struct PanelBackground: ViewModifier {
    @Environment(\.theme) private var theme
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
    }
}

extension View {
    func panel(padding: CGFloat = 20) -> some View { modifier(PanelBackground(padding: padding)) }
}

struct AccentButtonStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    var prominent = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .foregroundStyle(prominent ? Color.white : theme.accent)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(prominent ? theme.accent : theme.accent.opacity(0.12))
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(Rectangle())
    }
}
