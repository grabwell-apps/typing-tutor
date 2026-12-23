import Foundation

public enum Rhythm: String, Codable, Sendable {
    case steady, fair, uneven, unknown

    public var label: String {
        switch self {
        case .steady: return String(localized: "Steady")
        case .fair: return String(localized: "Fairly even")
        case .uneven: return String(localized: "Uneven")
        case .unknown: return "—"
        }
    }
}

public enum SpeedUnit: String, Codable, CaseIterable, Sendable {
    case wpm, kpm

    public var label: String { self == .wpm ? String(localized: "WPM") : String(localized: "KPM") }
    public var longLabel: String { self == .wpm ? String(localized: "Words per minute") : String(localized: "Keystrokes per minute") }
    /// Converts a WPM figure (5 keystrokes = 1 word) to this unit.
    public func value(fromWPM wpm: Double) -> Double { self == .wpm ? wpm : wpm * 5 }
}

public struct SessionMetrics: Codable, Hashable, Sendable {
    public var duration: TimeInterval
    /// All non-Backspace keystrokes, 5 per word, per minute.
    public var grossWPM: Double
    /// Characters left correct at the end, 5 per word, per minute.
    public var netWPM: Double
    /// Share of keystrokes that matched the expected character on the first try, 0–100.
    public var accuracy: Double
    public var errors: Int
    public var uncorrectedErrors: Int
    public var backspaces: Int
    public var keystrokes: Int
    public var charactersCompleted: Int
    /// 100 = perfectly even timing between keystrokes.
    public var rhythmScore: Double
    public var rhythm: Rhythm

    /// Too little typing for the numbers to mean anything.
    public var isTooShort: Bool { duration < 4 || keystrokes < 10 }

    public static let empty = SessionMetrics(duration: 0, grossWPM: 0, netWPM: 0, accuracy: 0, errors: 0,
                                             uncorrectedErrors: 0, backspaces: 0, keystrokes: 0,
                                             charactersCompleted: 0, rhythmScore: 0, rhythm: .unknown)
}

public enum MetricsCalculator {
    /// Pauses longer than this are treated as breaks, not rhythm.
    static let pauseCutoff: TimeInterval = 1.5

    public static func compute(correctCharacters: Int, completed: Int, keystrokes: Int, wrongKeystrokes: Int,
                               backspaces: Int, keyTimes: [TimeInterval], duration: TimeInterval) -> SessionMetrics {
        let minutes = max(duration, 0.001) / 60
        let gross = Double(keystrokes) / 5 / minutes
        let net = Double(correctCharacters) / 5 / minutes
        let accuracy = keystrokes == 0 ? 0 : Double(keystrokes - wrongKeystrokes) / Double(keystrokes) * 100
        let (score, rhythm) = self.rhythm(from: keyTimes)
        return SessionMetrics(duration: duration, grossWPM: gross, netWPM: net, accuracy: accuracy,
                              errors: wrongKeystrokes, uncorrectedErrors: completed - correctCharacters,
                              backspaces: backspaces, keystrokes: keystrokes, charactersCompleted: completed,
                              rhythmScore: score, rhythm: rhythm)
    }

    /// Rhythm from the spread of intervals between keystrokes (coefficient of variation).
    public static func rhythm(from times: [TimeInterval]) -> (score: Double, rhythm: Rhythm) {
        guard times.count >= 3 else { return (0, .unknown) }
        var intervals: [Double] = []
        for i in 1..<times.count {
            let d = times[i] - times[i - 1]
            if d > 0, d < pauseCutoff { intervals.append(d) }
        }
        guard intervals.count >= 5 else { return (0, .unknown) }
        let mean = intervals.reduce(0, +) / Double(intervals.count)
        let variance = intervals.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(intervals.count)
        let cv = sqrt(variance) / mean
        let score = max(0, min(100, 100 - cv * 100))
        let rhythm: Rhythm = cv < 0.45 ? .steady : (cv < 0.7 ? .fair : .uneven)
        return (score, rhythm)
    }
}

/// Per-key practice record, keyed by the expected character.
public struct KeyStat: Codable, Hashable, Sendable {
    public var attempts: Int = 0
    public var misses: Int = 0
    /// Seconds from the previous key press, summed over `timedPresses`.
    public var totalLatency: Double = 0
    /// Presses with a previous key to time from (the first key of a run has none).
    public var timedPresses: Int = 0

    public init(attempts: Int = 0, misses: Int = 0, totalLatency: Double = 0, timedPresses: Int? = nil) {
        self.attempts = attempts
        self.misses = misses
        self.totalLatency = totalLatency
        self.timedPresses = timedPresses ?? attempts
    }

    private enum CodingKeys: String, CodingKey { case attempts, misses, totalLatency, timedPresses }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        misses = try c.decodeIfPresent(Int.self, forKey: .misses) ?? 0
        totalLatency = try c.decodeIfPresent(Double.self, forKey: .totalLatency) ?? 0
        // Older files timed every press.
        timedPresses = try c.decodeIfPresent(Int.self, forKey: .timedPresses) ?? attempts
    }

    public var missRate: Double { attempts == 0 ? 0 : Double(misses) / Double(attempts) }
    /// Average seconds to reach this key from the one before.
    public var averageLatency: Double { timedPresses == 0 ? 0 : totalLatency / Double(timedPresses) }

    public mutating func merge(_ other: KeyStat) {
        attempts += other.attempts
        misses += other.misses
        totalLatency += other.totalLatency
        timedPresses += other.timedPresses
    }
}

/// How hard lesson checks are: the accuracy they need, and a factor on each lesson's speed. "No goals" turns the
/// pass rule off: finishing a lesson check completes it.
public enum GoalLevel: String, Codable, CaseIterable, Sendable {
    case none, gentle, relaxed, standard, demanding, expert

    public var label: String {
        switch self {
        case .none: return String(localized: "No goals")
        case .gentle: return String(localized: "Gentle")
        case .relaxed: return String(localized: "Relaxed")
        case .standard: return String(localized: "Standard")
        case .demanding: return String(localized: "Demanding")
        case .expert: return String(localized: "Expert")
        }
    }

    public var hasGoals: Bool { self != .none }

    /// Accuracy target, in percent. "No goals" reports the standard target, used only as a guide.
    public var accuracy: Double {
        switch self {
        case .gentle: return 85
        case .relaxed: return 90
        case .none, .standard: return 94
        case .demanding: return 97
        case .expert: return 98
        }
    }

    /// Multiplies each lesson's speed target.
    public var speedFactor: Double {
        switch self {
        case .gentle: return 0.75
        case .relaxed: return 0.9
        case .none, .standard: return 1
        case .demanding: return 1.15
        case .expert: return 1.3
        }
    }

    /// "Standard: 94% accuracy, lesson speeds as set", for the Settings menu.
    public var summary: String {
        switch self {
        case .none: return String(localized: "No goals: lesson checks always pass")
        case .standard: return String(localized: "\(label): \(Int(accuracy))% accuracy, standard speeds")
        default:
            let percent = Int((speedFactor * 100).rounded())
            return String(localized: "\(label): \(Int(accuracy))% accuracy, speeds at \(percent)%")
        }
    }
}
