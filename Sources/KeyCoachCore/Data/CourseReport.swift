import Foundation

/// What one activity adds up to: a course with its progress, or typing tests, review and games.
public struct ActivityReport: Hashable, Sendable, Identifiable {
    public enum Activity: Hashable, Sendable {
        case course(CourseID)
        case custom(UUID)
        case kind(SessionKind)
    }

    public let activity: Activity
    public let title: String
    /// Lessons with every exercise done, and the lesson count. Nil for tests, review and games.
    public let lessonsDone: Int?
    public let lessonCount: Int?
    /// Share of the course's exercises done, 0…1. Nil for tests, review and games.
    public let progress: Double?
    /// Sessions, time and speed in the chosen period.
    public let sessions: Int
    public let seconds: TimeInterval
    public let averageNetWPM: Double?
    public let bestNetWPM: Double?
    public let averageAccuracy: Double?
    /// Most recent session ever, not only in the period.
    public let lastStudied: Date?

    public var id: Activity { activity }
}

extension DataStore {
    /// One row per course the user has started (built-in and own), then typing tests, review and games
    /// when there are any. Usage counts sessions since `since` (nil for all time); progress is all time.
    public func activityReports(since: Date? = nil, language: TypingLanguage = .english) -> [ActivityReport] {
        let all = data.sessions
        let inPeriod = all.filter { since == nil || $0.date >= since! }
        var rows: [ActivityReport] = []

        for course in Course.available(for: language) {
            let id = course.id
            let lessonsDone = course.lessons.filter { completedCount(course: id, lesson: $0.id) == course.exercises.count }.count
            let progress = progress(of: id)
            let sessions = inPeriod.filter { $0.inferredCourse == id }
            let last = all.last { $0.inferredCourse == id }?.date
            guard progress > 0 || last != nil else { continue }
            rows.append(Self.report(.course(id), title: course.title, lessonsDone: lessonsDone, lessonCount: course.lessons.count,
                                    progress: progress, sessions: sessions, last: last))
        }

        for course in data.customCourses {
            let done = course.lessons.filter { isComplete($0, of: course) }.count
            let last = all.last { $0.customCourse == course.id }?.date
            guard done > 0 || last != nil else { continue }
            rows.append(Self.report(.custom(course.id), title: course.title, lessonsDone: done, lessonCount: course.lessons.count,
                                    progress: Double(done) / Double(max(1, course.lessons.count)),
                                    sessions: inPeriod.filter { $0.customCourse == course.id }, last: last))
        }

        for kind in [SessionKind.test, .review, .game] {
            let belongs = { (r: SessionRecord) in r.kind == kind && r.inferredCourse == nil && r.customCourse == nil }
            let sessions = inPeriod.filter(belongs)
            let last = all.last(where: belongs)?.date
            guard last != nil else { continue }
            rows.append(Self.report(.kind(kind), title: kind.reportTitle, lessonsDone: nil, lessonCount: nil, progress: nil,
                                    sessions: sessions, last: last))
        }
        return rows
    }

    private static func report(_ activity: ActivityReport.Activity, title: String, lessonsDone: Int?, lessonCount: Int?,
                               progress: Double?, sessions: [SessionRecord], last: Date?) -> ActivityReport {
        let scored = sessions.filter { !$0.metrics.isTooShort }
        let count = Double(scored.count)
        return ActivityReport(
            activity: activity, title: title, lessonsDone: lessonsDone, lessonCount: lessonCount, progress: progress,
            sessions: sessions.count,
            seconds: sessions.reduce(0) { $0 + $1.metrics.duration },
            averageNetWPM: scored.isEmpty ? nil : scored.reduce(0) { $0 + $1.metrics.netWPM } / count,
            bestNetWPM: scored.map(\.metrics.netWPM).max(),
            averageAccuracy: scored.isEmpty ? nil : scored.reduce(0) { $0 + $1.metrics.accuracy } / count,
            lastStudied: last)
    }
}

extension SessionKind {
    /// Row title in usage reports.
    public var reportTitle: String {
        switch self {
        case .lesson: return String(localized: "Lessons")
        case .test: return String(localized: "Typing tests")
        case .review: return String(localized: "Review")
        case .game: return String(localized: "Games")
        }
    }
}
