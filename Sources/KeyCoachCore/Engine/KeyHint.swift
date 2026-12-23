import Foundation

/// How long the on-screen keyboard waits before highlighting the next key. Waiting lets the learner
/// try to find the key from memory first; the hint still comes if they hesitate.
public enum KeyHintDelay: String, CaseIterable, Identifiable, Sendable {
    case immediate, short, medium, long

    public var id: String { rawValue }

    public var seconds: Double {
        switch self {
        case .immediate: return 0
        case .short: return 0.75
        case .medium: return 1.5
        case .long: return 3
        }
    }

    public var title: String {
        switch self {
        case .immediate: return String(localized: "Straight away")
        case .short: return String(localized: "After a short pause (0.75 s)")
        case .medium: return String(localized: "After a pause (1.5 s)")
        case .long: return String(localized: "After a long pause (3 s)")
        }
    }

    /// Whether the next key should be highlighted now. Right after a mistake the hint shows at once,
    /// so a learner who is lost gets help instead of a wait.
    public func showsHint(secondsSinceLastKey: Double, lastKeyWasWrong: Bool) -> Bool {
        self == .immediate || lastKeyWasWrong || secondsSinceLastKey >= seconds
    }
}
