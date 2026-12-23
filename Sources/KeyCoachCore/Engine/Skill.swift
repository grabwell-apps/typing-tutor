import Foundation

// MARK: - Lesson checks

/// Whether a lesson check passed, and which rules it missed.
public struct LessonCheckResult: Equatable, Sendable {
    public enum Rule: Equatable, Sendable { case accuracy, speed, rhythm, tooShort }
    public var missed: [Rule]
    public var passed: Bool { missed.isEmpty }
}

public enum LessonCheck {
    /// Speed and accuracy always count. With `evenRhythm`, an uneven rhythm fails too; a run too short to
    /// measure rhythm isn't failed for it. The speed is net unless `grossSpeed` (a custom test's pass mark can
    /// ask for gross speed).
    public static func evaluate(_ m: SessionMetrics, accuracy: Double, speed: Double, evenRhythm: Bool,
                                grossSpeed: Bool = false) -> LessonCheckResult {
        if m.isTooShort { return LessonCheckResult(missed: [.tooShort]) }
        var missed: [LessonCheckResult.Rule] = []
        if m.accuracy < accuracy { missed.append(.accuracy) }
        if (grossSpeed ? m.grossWPM : m.netWPM) < speed { missed.append(.speed) }
        if evenRhythm && m.rhythm == .uneven { missed.append(.rhythm) }
        return LessonCheckResult(missed: missed)
    }
}

// MARK: - Efficiency and score

extension SessionMetrics {
    /// Share of all keys pressed (Backspace included) that ended up as correct text, 0–100.
    public var efficiency: Double {
        let pressed = keystrokes + backspaces
        guard pressed > 0 else { return 0 }
        let correct = max(0, charactersCompleted - uncorrectedErrors)
        return min(100, Double(correct) / Double(pressed) * 100)
    }

    /// One number for a run: net speed weighted by accuracy and efficiency, times ten.
    /// 40 WPM at 95% accuracy and 92% efficiency scores 350.
    public var score: Int {
        Int((netWPM * accuracy / 100 * efficiency / 100 * 10).rounded())
    }
}

// MARK: - Skill rating

/// An overall typing level. Each level needs both a net speed and an accuracy.
public enum SkillLevel: Int, CaseIterable, Comparable, Sendable {
    case beginner, novice, intermediate, advanced, excellent

    public var title: String {
        switch self {
        case .beginner: return String(localized: "Beginner")
        case .novice: return String(localized: "Novice")
        case .intermediate: return String(localized: "Intermediate")
        case .advanced: return String(localized: "Advanced")
        case .excellent: return String(localized: "Excellent")
        }
    }

    /// Net WPM and accuracy (%) needed for this level.
    public var requirement: (wpm: Double, accuracy: Double) {
        switch self {
        case .beginner: return (0, 0)
        case .novice: return (18, 88)
        case .intermediate: return (30, 92)
        case .advanced: return (45, 94)
        case .excellent: return (60, 96)
        }
    }

    public var next: SkillLevel? { SkillLevel(rawValue: rawValue + 1) }

    public static func level(netWPM: Double, accuracy: Double) -> SkillLevel {
        allCases.last { netWPM >= $0.requirement.wpm && accuracy >= $0.requirement.accuracy } ?? .beginner
    }

    public static func < (a: SkillLevel, b: SkillLevel) -> Bool { a.rawValue < b.rawValue }
}

public struct SkillRating: Equatable, Sendable {
    public var level: SkillLevel
    /// Median net speed and mean accuracy of the sessions rated.
    public var netWPM: Double
    public var accuracy: Double
    public var efficiency: Double
    /// Mean score of the sessions rated.
    public var score: Int
    public var sessionsRated: Int

    public static let minimumSessions = 3
    public static let sessionsUsed = 10

    /// Rates the most recent scored sessions (games and too-short runs don't count). Nil until there are
    /// at least `minimumSessions`.
    public static func rate(_ records: [SessionRecord]) -> SkillRating? {
        let recent = records.filter { $0.kind != .game && !$0.metrics.isTooShort }
            .sorted { $0.date < $1.date }.suffix(sessionsUsed).map(\.metrics)
        guard recent.count >= minimumSessions else { return nil }
        let speeds = recent.map(\.netWPM).sorted()
        let mid = speeds.count / 2
        let median = speeds.count % 2 == 1 ? speeds[mid] : (speeds[mid - 1] + speeds[mid]) / 2
        let accuracy = recent.map(\.accuracy).reduce(0, +) / Double(recent.count)
        let efficiency = recent.map(\.efficiency).reduce(0, +) / Double(recent.count)
        let score = Int((Double(recent.map(\.score).reduce(0, +)) / Double(recent.count)).rounded())
        return SkillRating(level: .level(netWPM: median, accuracy: accuracy), netWPM: median, accuracy: accuracy,
                           efficiency: efficiency, score: score, sessionsRated: recent.count)
    }
}
