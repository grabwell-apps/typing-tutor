import Foundation

/// A starting point for a new learner: which course to open, how strict the lesson checks are, whether lessons
/// unlock in order, and whether to begin with a short typing test to measure progress against.
public enum TrainingProfile: String, Codable, CaseIterable, Identifiable, Sendable {
    case beginner, junior, faster, weakKeys, numbers

    public var id: String { rawValue }

    public var course: CourseID {
        switch self {
        case .beginner: return .touch
        case .junior: return .junior
        case .faster: return .speed
        case .weakKeys: return .boost
        case .numbers: return .numpad
        }
    }

    public var goal: GoalLevel {
        switch self {
        case .beginner, .faster, .numbers: return .standard
        case .junior: return .gentle
        case .weakKeys: return .relaxed
        }
    }

    /// Lessons open one at a time, after the previous lesson check is passed.
    public var lessonsInOrder: Bool { self == .beginner || self == .junior }

    /// Whether the welcome suggests a starting test. Complete beginners would only measure hunting for keys.
    public var suggestsStartingTest: Bool { self == .faster || self == .weakKeys || self == .numbers }

    public var title: String {
        switch self {
        case .beginner: return String(localized: "New to touch typing")
        case .junior: return String(localized: "Young learner (10–13)")
        case .faster: return String(localized: "I touch type and want to be faster")
        case .weakKeys: return String(localized: "Short on time: fix my weak keys")
        case .numbers: return String(localized: "Numbers and data entry")
        }
    }

    public var summary: String {
        switch self {
        case .beginner: return String(localized: "Learn every key from the home row up, one lesson at a time.")
        case .junior: return String(localized: "The same keys in shorter lessons, with easier checks and a game after each lesson.")
        case .faster: return String(localized: "Speed drills on common words and sentences, with progress measured from a starting test.")
        case .weakKeys: return String(localized: "Two quick lessons built around the 200 most common words and the keys you miss.")
        case .numbers: return String(localized: "The numeric keypad: digits, operators and columns of figures.")
        }
    }

    public var symbol: String {
        switch self {
        case .beginner: return "keyboard"
        case .junior: return "backpack"
        case .faster: return "speedometer"
        case .weakKeys: return "bolt"
        case .numbers: return "number.square"
        }
    }

    /// Shown on the last welcome page.
    public var welcomeMessage: String {
        switch self {
        case .beginner:
            return String(localized: "Touch typing takes a little patience at first. Keep your eyes on the screen, let each finger find its own keys, and go for accuracy before speed. About 15 minutes a day is enough to see real progress within a few weeks.")
        case .junior:
            return String(localized: "Each lesson is short and ends with a game. Sit up straight, rest your fingers on the home row, and try not to look at your hands. Small steps every day work best.")
        case .faster:
            return String(localized: "Speed comes from rhythm and accuracy, not from rushing. Take the starting test so you have a number to beat, then practise a little every day and watch your trend in Statistics.")
        case .weakKeys:
            return String(localized: "The Quick Typing Boost puts the keys you miss most into the words you type most. Take the starting test so it knows where to begin; it keeps adjusting as you practise.")
        case .numbers:
            return String(localized: "Keep your right hand on the keypad with your middle finger on 5. Look at the figures you copy, not at the keys, and press Enter with your little finger.")
        }
    }

    /// A short, plain text for the starting test, in the typing language.
    public static func startingTestText(for language: TypingLanguage, numbers: Bool = false) -> TestText? {
        let texts = language.testTexts
        let numberTexts = NumberTests.texts(for: language)
        if numbers, let text = numberTexts.first(where: { $0.level == .beginner }) { return text }
        let prose = texts.filter { text in !numberTexts.contains { $0.id == text.id } }
        return prose.first { $0.level == .beginner } ?? prose.first
    }
}
