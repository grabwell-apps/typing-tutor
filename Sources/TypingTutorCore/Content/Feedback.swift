import Foundation

/// Coaching comment after an exercise, chosen from accuracy against the goal and net speed, and from what a lesson
/// check (or a test's pass mark) missed.
public enum Feedback {
    public enum AccuracyBand: Int, CaseIterable, Sendable { case wellBelow, below, reached, exceeded }
    public enum SpeedBand: Int, CaseIterable, Sendable { case slow, steady, good, quick, fast }

    public static func accuracyBand(_ accuracy: Double, goal: Double) -> AccuracyBand {
        if accuracy < goal - 5 { return .wellBelow }
        if accuracy < goal { return .below }
        if accuracy < min(goal + 3, 99.5) { return .reached }
        return .exceeded
    }

    public static func speedBand(netWPM: Double) -> SpeedBand {
        switch netWPM {
        case ..<15: return .slow
        case ..<25: return .steady
        case ..<35: return .good
        case ..<50: return .quick
        default: return .fast
        }
    }

    public static func speedRating(netWPM: Double) -> String {
        switch speedBand(netWPM: netWPM) {
        case .slow: return String(localized: "Building up")
        case .steady: return String(localized: "Steady")
        case .good: return String(localized: "Good")
        case .quick: return String(localized: "Quick")
        case .fast: return String(localized: "Fast")
        }
    }

    /// The note for a test stopped before its end. `progress` is the share of the text typed (0–1); under a quarter,
    /// or a run too short to score, the results can't be trusted.
    public static func interruptedComment(accuracy: Double, goal: Double, progress: Double, tooShort: Bool) -> String {
        if tooShort || progress < 0.25 {
            return String(localized: "This test was stopped early. With so little typed, these results may not be accurate.")
        }
        if accuracy >= goal {
            return String(localized: "Your accuracy reached the goal, but the test wasn't finished.")
        }
        return String(localized: "The test wasn't finished, and the accuracy was below the goal.")
    }

    /// The coach's note. A failed `check` is addressed first: the note says what to work on and never suggests a
    /// higher goal. `canRaiseGoal` is false when there is no higher goal level, or the run missed its pass mark.
    public static func comment(accuracy: Double, goal: Double, netWPM: Double, check: LessonCheckResult? = nil,
                               canRaiseGoal: Bool = true) -> String {
        if let check, !check.passed { return checkComment(check.missed) }
        let a = accuracyBand(accuracy, goal: goal)
        let s = speedBand(netWPM: netWPM)
        switch (a, s) {
        case (.wellBelow, .slow), (.wellBelow, .steady):
            return String(localized: "Plenty of misses this time. Slow right down and say each key in your head as you press it.")
        case (.wellBelow, _):
            return String(localized: "Your speed is ahead of your accuracy. Ease off the pace until the errors settle, then build back up.")
        case (.below, .slow):
            return String(localized: "Almost at your accuracy goal. A calm, even pace will get you there.")
        case (.below, .steady), (.below, .good):
            return String(localized: "Close to the goal. Watch the keys listed below; they caused most of the misses.")
        case (.below, _):
            return String(localized: "Fast hands! Trade a little speed for accuracy and you'll clear the goal comfortably.")
        case (.reached, .slow):
            return String(localized: "Goal reached. Accuracy is solid, so you can start letting your speed rise naturally.")
        case (.reached, .steady), (.reached, .good):
            return String(localized: "Goal reached at a good pace. Keep this rhythm going.")
        case (.reached, _):
            return String(localized: "Accurate and quick. That's exactly the combination to aim for.")
        case (.exceeded, .slow), (.exceeded, .steady):
            return String(localized: "Excellent accuracy. You're ready to push the pace a little.")
        case (.exceeded, .good):
            return canRaiseGoal
                ? String(localized: "Excellent accuracy at a good pace. Consider raising your goal level in Settings.")
                : String(localized: "Excellent accuracy at a good pace. Keep it up.")
        case (.exceeded, _):
            return canRaiseGoal
                ? String(localized: "Outstanding: precise and fast. Consider raising your goal level in Settings.")
                : String(localized: "Outstanding: precise and fast. Keep it up.")
        }
    }

    /// What to work on after a failed check, by the rules it missed. Accuracy comes first, then speed, then rhythm.
    static func checkComment(_ missed: [LessonCheckResult.Rule]) -> String {
        let accuracy = missed.contains(.accuracy), speed = missed.contains(.speed), rhythm = missed.contains(.rhythm)
        if missed.contains(.tooShort) {
            return String(localized: "That was too short to judge. Type the whole text to get a fair result.")
        }
        if accuracy && speed {
            return String(localized: "Speed and accuracy both fell short this time. Get the accuracy right first at a relaxed pace; the speed will follow with practice.")
        }
        if accuracy && rhythm {
            return String(localized: "Accuracy and rhythm both need work. Pick a pace you can keep even, and aim for clean keystrokes.")
        }
        if accuracy {
            return String(localized: "Accuracy is what held you back. Slow down a little and aim for clean keystrokes; you have the speed already.")
        }
        if speed && rhythm {
            return String(localized: "The speed fell short and the rhythm was uneven. Keep an even beat first; the speed builds from there.")
        }
        if speed {
            return String(localized: "Your accuracy is good; only the speed fell short. Repeat the drills to make the keys familiar, and the speed will come.")
        }
        return String(localized: "Work on rhythm: give every key the same time, even if that means typing a little slower. An even pace passes the check, and the speed comes later.")
    }

    // MARK: - Goal level

    /// Recent lessons needed before a lower goal is suggested.
    public static let lowerGoalLessons = 3

    /// The goal level one step lower, or nil at the lowest level and with "No goals".
    public static func lowerGoal(than goal: GoalLevel) -> GoalLevel? {
        guard goal.hasGoals, let i = GoalLevel.allCases.firstIndex(of: goal), i > 0 else { return nil }
        let lower = GoalLevel.allCases[i - 1]
        return lower.hasGoals ? lower : nil
    }

    /// True when each of the last `lowerGoalLessons` scored lessons was well below the accuracy goal
    /// (`accuracies` in time order, the latest last).
    public static func suggestsLowerGoal(recentAccuracies accuracies: [Double], goal: GoalLevel) -> Bool {
        guard lowerGoal(than: goal) != nil, accuracies.count >= lowerGoalLessons else { return false }
        return accuracies.suffix(lowerGoalLessons).allSatisfy { accuracyBand($0, goal: goal.accuracy) == .wellBelow }
    }

    /// A kind tip to lower the goal level, when the learner keeps missing the accuracy goal.
    public static func lowerGoalTip(recentAccuracies accuracies: [Double], goal: GoalLevel) -> String? {
        guard suggestsLowerGoal(recentAccuracies: accuracies, goal: goal), let lower = lowerGoal(than: goal) else { return nil }
        return String(localized: "Accuracy has been well below your goal in your last few lessons. That's normal while keys are new. A lower goal level, such as \(lower.label), can make practice calmer: see Settings › Lesson goals.")
    }

    /// Accuracy of the latest scored lessons, oldest first, for `lowerGoalTip`.
    public static func recentLessonAccuracies(_ sessions: [SessionRecord]) -> [Double] {
        sessions.filter { $0.kind == .lesson && !$0.metrics.isTooShort }
            .sorted { $0.date < $1.date }.suffix(lowerGoalLessons).map(\.metrics.accuracy)
    }

    // MARK: - Keys to watch

    /// Keys missed in a session, worst first: at least one miss in ten presses.
    public static func keysToWatch(_ keyStats: [String: KeyStat], limit: Int = 6) -> [String] {
        keyStats
            .filter { $0.value.misses > 0 && $0.value.missRate >= 0.1 }
            .sorted { ($0.value.missRate, $0.value.misses, $1.key) > ($1.value.missRate, $1.value.misses, $0.key) }
            .prefix(limit)
            .map(\.key)
    }

    /// Letter pairs missed in a session, worst first: at least one miss in five.
    public static func pairsToWatch(_ bigramStats: [String: KeyStat], limit: Int = 5) -> [String] {
        bigramStats
            .filter { $0.value.misses > 0 && $0.value.missRate >= 0.2 }
            .sorted { ($0.value.missRate, $0.value.misses, $1.key) > ($1.value.missRate, $1.value.misses, $0.key) }
            .prefix(limit)
            .map(\.key)
    }

    /// Keys to watch as characters a review can drill (single characters, without space).
    public static func reviewKeys(_ keys: [String]) -> [Character] {
        keys.compactMap { $0.count == 1 ? $0.first : nil }.filter { !$0.isWhitespace }
    }
}
