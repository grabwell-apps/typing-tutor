import Foundation
import Observation

public enum SessionKind: String, Codable, Sendable {
    case lesson, test, review, game

    public var label: String {
        switch self {
        case .lesson: return String(localized: "Lesson")
        case .test: return String(localized: "Typing test")
        case .review: return String(localized: "Review")
        case .game: return String(localized: "Game")
        }
    }
}

public struct SessionRecord: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var date: Date
    public var kind: SessionKind
    public var title: String
    public var metrics: SessionMetrics
    public var passed: Bool?
    /// The course a lesson belonged to. Missing in records saved before courses were stored.
    public var course: CourseID?
    /// The user's own course a lesson belonged to.
    public var customCourse: UUID?
    /// The keys missed most in this session, worst first (`Feedback.keysToWatch`), so its "Keys to watch" can be
    /// shown again later. Missing in records saved before they were stored.
    public var missedKeys: [String]?
    /// The letter pairs missed most in this session, worst first (`Feedback.pairsToWatch`).
    public var missedPairs: [String]?
    /// For a test stopped before its end: how much of the text had been typed (0–1).
    public var stoppedAt: Double?
    /// A speed test's options and language (`SpeedTestOptions.key(language:)`), which keep their own personal best.
    public var speedTest: String?

    // Synthesised decoding reads optional fields with decodeIfPresent, so records without them still load.

    public init(date: Date, kind: SessionKind, title: String, metrics: SessionMetrics, passed: Bool? = nil,
                course: CourseID? = nil, customCourse: UUID? = nil, missedKeys: [String]? = nil,
                missedPairs: [String]? = nil) {
        self.date = date
        self.kind = kind
        self.title = title
        self.metrics = metrics
        self.passed = passed
        self.course = course
        self.customCourse = customCourse
        self.missedKeys = missedKeys
        self.missedPairs = missedPairs
    }

    /// The stored course, or for older lesson records the course whose lesson title matches.
    public var inferredCourse: CourseID? {
        if let course { return course }
        guard kind == .lesson else { return nil }
        return SessionRecord.courseByLessonTitle[title]
    }

    /// Lesson titles ("Lesson 3: …", "Speed 2: …") in the current language, to place older records.
    static let courseByLessonTitle: [String: CourseID] = {
        var map: [String: CourseID] = [:]
        for id in CourseID.allCases {
            let course = Course.with(id)
            for i in course.lessons.indices where map[course.lessonTitle(i)] == nil { map[course.lessonTitle(i)] = id }
        }
        return map
    }()
}

/// How much of a course or lesson is still ahead, estimated from the exercises not done yet.
public enum StudyTime {
    /// Minutes still ahead when `done` of `total` exercises are finished and `studied` minutes have been spent: the
    /// share of `estimate` for the exercises not done, or the estimate minus the time studied when that's less, so
    /// time spent counts even before an exercise is finished. Zero only when every exercise is done; until then at
    /// least a quarter of the undone share, so a slower learner never sees "0 left" on unfinished work.
    public static func minutesLeft(estimate: Double, done: Int, total: Int, studied: Double = 0) -> Double {
        guard total > 0, estimate > 0 else { return 0 }
        let remaining = min(total, max(0, total - done))
        let share = estimate * Double(remaining) / Double(total)
        guard remaining > 0, studied > 0 else { return share }
        return min(share, max(estimate - studied, share / 4))
    }
}

public struct GameScore: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var date: Date
    public var game: String
    public var score: Int
    public var level: Int

    public init(date: Date, game: String, score: Int, level: Int) {
        self.date = date
        self.game = game
        self.score = score
        self.level = level
    }
}

/// A typing-test text the user added.
public struct CustomText: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var title: String
    public var body: String
    public var added: Date
    /// Who wrote the text, when given. Missing in texts saved before authors were kept.
    public var author: String?
    /// The test's own settings (time, pass mark and so on), when the text has them.
    public var settings: CustomTestSettings?

    public init(title: String, body: String, added: Date = Date(), author: String? = nil,
                settings: CustomTestSettings? = nil) {
        self.title = title
        self.body = body
        self.added = added
        self.author = author
        self.settings = settings
    }

    enum CodingKeys: String, CodingKey { case id, title, body, added, author, settings }

    /// Author and settings are optional on disk, so older files still load; settings that can't be read
    /// are dropped rather than losing the whole progress file.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        body = try c.decode(String.self, forKey: .body)
        added = try c.decodeIfPresent(Date.self, forKey: .added) ?? Date()
        author = try? c.decodeIfPresent(String.self, forKey: .author)
        settings = try? c.decodeIfPresent(CustomTestSettings.self, forKey: .settings)
    }

    /// Tidies pasted or imported text for typing: straight quotes, single spaces, no tabs or blank runs.
    /// Paragraph breaks become spaces, because test texts wrap to the window.
    public static func clean(_ raw: String, maxLength: Int = 6000) -> String {
        var s = raw
        let replacements: [(String, String)] = [
            ("\u{2018}", "'"), ("\u{2019}", "'"), ("\u{201C}", "\""), ("\u{201D}", "\""),
            ("\u{2013}", "-"), ("\u{2014}", "-"), ("\u{2026}", "..."), ("\u{00A0}", " "), ("\u{FEFF}", ""),
        ]
        for (from, to) in replacements { s = s.replacingOccurrences(of: from, with: to) }
        let words = s.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        var out = words.joined(separator: " ")
        if out.count > maxLength {
            out = String(out.prefix(maxLength))
            if let lastSpace = out.lastIndex(of: " ") { out = String(out[..<lastSpace]) }
        }
        return out
    }
}

/// The keyboard layout a course was started on.
public struct CourseLayout: Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

public struct UserData: Codable, Sendable {
    public var sessions: [SessionRecord] = []
    public var keyStats: [String: KeyStat] = [:]
    public var bigramStats: [String: KeyStat] = [:]
    public var completedExercises: Set<String> = []
    public var gameScores: [GameScore] = []
    public var practiceSeconds: Double = 0
    public var customTexts: [CustomText] = []
    public var courseLayout: CourseLayout?
    /// Book pages typed to the end, as "book:chapter:page".
    public var bookPages: Set<String> = []
    /// Courses the user wrote or imported.
    public var customCourses: [CustomCourse] = []
    /// The welcome has been seen (finished or skipped).
    public var welcomed = false
    /// The training profile picked in the welcome, if any.
    public var trainingProfile: TrainingProfile?
    /// The session taken as the starting test, to measure progress against.
    public var startingTest: UUID?
    /// Tests stopped before their end, newest last. Kept only for the completed tests list: their results are
    /// based on incomplete material, so they stay out of statistics, goals and progress.
    public var interruptedTests: [SessionRecord] = []

    public init() {}

    enum CodingKeys: String, CodingKey {
        case sessions, keyStats, bigramStats, completedExercises, gameScores, practiceSeconds, customTexts, courseLayout
        case bookPages, customCourses, welcomed, trainingProfile, startingTest, interruptedTests
    }

    /// Every field is optional on disk, so files from older versions still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessions = try c.decodeIfPresent([SessionRecord].self, forKey: .sessions) ?? []
        keyStats = try c.decodeIfPresent([String: KeyStat].self, forKey: .keyStats) ?? [:]
        bigramStats = try c.decodeIfPresent([String: KeyStat].self, forKey: .bigramStats) ?? [:]
        completedExercises = try c.decodeIfPresent(Set<String>.self, forKey: .completedExercises) ?? []
        gameScores = try c.decodeIfPresent([GameScore].self, forKey: .gameScores) ?? []
        interruptedTests = (try? c.decodeIfPresent([SessionRecord].self, forKey: .interruptedTests)) ?? []
        practiceSeconds = try c.decodeIfPresent(Double.self, forKey: .practiceSeconds) ?? 0
        customTexts = try c.decodeIfPresent([CustomText].self, forKey: .customTexts) ?? []
        courseLayout = try c.decodeIfPresent(CourseLayout.self, forKey: .courseLayout)
        bookPages = try c.decodeIfPresent(Set<String>.self, forKey: .bookPages) ?? []
        customCourses = try c.decodeIfPresent([CustomCourse].self, forKey: .customCourses) ?? []
        welcomed = try c.decodeIfPresent(Bool.self, forKey: .welcomed) ?? false
        trainingProfile = try? c.decodeIfPresent(TrainingProfile.self, forKey: .trainingProfile)
        startingTest = try c.decodeIfPresent(UUID.self, forKey: .startingTest)
    }
}

/// Local, per-Mac-user storage in Application Support.
@Observable
public final class DataStore {
    public private(set) var data: UserData
    @ObservationIgnored public private(set) var fileURL: URL?

    public init(fileURL: URL?) {
        self.fileURL = fileURL
        data = Self.load(fileURL)
    }

    /// Switches to another progress file, e.g. when the user picks a different profile.
    public func open(fileURL: URL?) {
        self.fileURL = fileURL
        data = Self.load(fileURL)
    }

    static func load(_ fileURL: URL?) -> UserData {
        guard let fileURL, let raw = try? Data(contentsOf: fileURL) else { return UserData() }
        if let decoded = try? decoder.decode(UserData.self, from: raw) { return decoded }
        // Unreadable file: keep a copy instead of overwriting it on the next save.
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
        try? FileManager.default.copyItem(at: fileURL, to: backup)
        NSLog("Grabwell Typing Tutor: could not read \(fileURL.lastPathComponent); kept a copy as \(backup.lastPathComponent)")
        return UserData()
    }

    public static func defaultURL(appName: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent(appName, isDirectory: true).appendingPathComponent("progress.json")
    }

    /// How many interrupted tests are kept.
    public static let interruptedTestLimit = 100

    /// Keeps a test that was stopped before its end, for the completed tests list only.
    public func keepInterruptedTest(_ record: SessionRecord) {
        data.interruptedTests.append(record)
        if data.interruptedTests.count > Self.interruptedTestLimit {
            data.interruptedTests.removeFirst(data.interruptedTests.count - Self.interruptedTestLimit)
        }
        save()
    }

    public func record(_ record: SessionRecord, keyStats: [String: KeyStat], bigramStats: [String: KeyStat] = [:]) {
        data.sessions.append(record)
        data.practiceSeconds += record.metrics.duration
        for (key, stat) in keyStats { data.keyStats[key, default: KeyStat()].merge(stat) }
        for (pair, stat) in bigramStats { data.bigramStats[pair, default: KeyStat()].merge(stat) }
        save()
    }

    /// Time spent typing in a course's lessons (and, for the Reading course, its book).
    // MARK: - Speed tests

    /// The fastest scored speed test (net speed) with this key (`SpeedTestOptions.key(language:)`), if any.
    public func speedTestBest(_ key: String, excluding id: UUID? = nil) -> SessionRecord? {
        data.sessions
            .filter { $0.speedTest == key && $0.id != id }
            .max { $0.metrics.netWPM < $1.metrics.netWPM }
    }

    /// Speed tests taken, newest first.
    public var speedTests: [SessionRecord] {
        data.sessions.filter { $0.speedTest != nil }.reversed()
    }

    // MARK: - Welcome

    /// A user who hasn't seen the welcome and hasn't practised yet. Users from before the welcome existed skip it.
    public var needsWelcome: Bool {
        !data.welcomed && data.sessions.isEmpty && data.completedExercises.isEmpty
    }

    public func finishWelcome(profile: TrainingProfile?) {
        data.welcomed = true
        if let profile { data.trainingProfile = profile }
        save()
    }

    public func markStartingTest(_ record: SessionRecord) {
        data.startingTest = record.id
        save()
    }

    /// The starting test, when it was taken and scored.
    public var startingTestRecord: SessionRecord? {
        guard let id = data.startingTest else { return nil }
        return data.sessions.first { $0.id == id && !$0.metrics.isTooShort }
    }

    /// The starting test and the average net speed and accuracy of the latest sessions since, when there are any.
    public func progressSinceStartingTest(recent: Int = 5) -> (start: SessionRecord, netWPM: Double, accuracy: Double, sessions: Int)? {
        guard let start = startingTestRecord else { return nil }
        let later = data.sessions.filter { $0.date > start.date && $0.kind != .game && !$0.metrics.isTooShort }.suffix(recent)
        guard !later.isEmpty else { return nil }
        let n = Double(later.count)
        return (start, later.reduce(0) { $0 + $1.metrics.netWPM } / n, later.reduce(0) { $0 + $1.metrics.accuracy } / n, later.count)
    }

    public func timeStudied(course: CourseID) -> TimeInterval {
        data.sessions.filter { $0.inferredCourse == course }.reduce(0) { $0 + $1.metrics.duration }
    }

    /// Time spent on one lesson of a built-in course. Lesson runs are recorded under the lesson's title
    /// (`Course.lessonTitle`), so they are matched by it. Book pages and other kinds of practice don't count.
    public func timeStudied(course: CourseID, lesson: Int) -> TimeInterval {
        let plan = Course.with(course)
        guard plan.lessons.indices.contains(lesson) else { return 0 }
        let title = plan.lessonTitle(lesson)
        return data.sessions.filter { $0.inferredCourse == course && $0.title == title }.reduce(0) { $0 + $1.metrics.duration }
    }

    /// Exercises of a built-in course done so far, and how many it has in all.
    public func exercisesDone(course: CourseID) -> (done: Int, total: Int) {
        let c = Course.with(course)
        let done = c.lessons.reduce(0) { $0 + completedCount(course: course, lesson: $1.id) }
        return (done, c.lessons.count * c.exercises.count)
    }

    /// Letter pairs with enough attempts and a noticeable miss rate, worst first.
    public func difficultBigrams(minAttempts: Int = 8, minMissRate: Double = 0.08, limit: Int = 10) -> [(pair: String, stat: KeyStat)] {
        data.bigramStats
            .filter { $0.value.attempts >= minAttempts && $0.value.missRate >= minMissRate }
            .sorted { ($0.value.missRate, $0.value.misses) > ($1.value.missRate, $1.value.misses) }
            .prefix(limit)
            .map { (pair: $0.key, stat: $0.value) }
    }

    // MARK: - Custom test texts

    public func addCustomText(_ text: CustomText) {
        data.customTexts.append(text)
        save()
    }

    public func removeCustomText(id: UUID) {
        data.customTexts.removeAll { $0.id == id }
        save()
    }

    /// Replaces the text with the same id (after an edit). Does nothing if that text is gone.
    public func updateCustomText(_ text: CustomText) {
        guard let i = data.customTexts.firstIndex(where: { $0.id == text.id }) else { return }
        data.customTexts[i] = text
        save()
    }

    // MARK: - Course layout

    /// Remembers which keyboard layout the course is being learned on.
    public func setCourseLayout(_ layout: CourseLayout?) {
        data.courseLayout = layout
        save()
    }

    public func markComplete(_ ref: ExerciseRef) {
        data.completedExercises.insert(ref.key)
        save()
    }

    public func isComplete(_ ref: ExerciseRef) -> Bool { data.completedExercises.contains(ref.key) }

    // MARK: - Custom courses

    /// Adds the course, or replaces the one with the same id.
    public func saveCustomCourse(_ course: CustomCourse) {
        if let i = data.customCourses.firstIndex(where: { $0.id == course.id }) {
            data.customCourses[i] = course
        } else {
            data.customCourses.append(course)
        }
        save()
    }

    public func removeCustomCourse(id: UUID) {
        guard let course = data.customCourses.first(where: { $0.id == id }) else { return }
        data.customCourses.removeAll { $0.id == id }
        let prefix = "custom.\(course.id.uuidString)."
        data.completedExercises = data.completedExercises.filter { !$0.hasPrefix(prefix) }
        save()
    }

    /// Marks every step of the lesson done.
    public func markComplete(_ lesson: CustomLesson, of course: CustomCourse) {
        for step in lesson.steps { data.completedExercises.insert(course.progressKey(step, of: lesson)) }
        if lesson.steps.isEmpty { data.completedExercises.insert(course.progressKey(lesson)) }
        save()
    }

    /// A lesson is complete when all its steps are (a lesson check only counts once passed). Empty steps, which
    /// can't be run, don't count.
    public func isComplete(_ lesson: CustomLesson, of course: CustomCourse) -> Bool {
        let steps = lesson.steps.filter { $0.hasContent || $0.kind == .check }
        guard !steps.isEmpty else { return data.completedExercises.contains(course.progressKey(lesson)) }
        return steps.allSatisfy { isComplete($0, in: lesson, of: course) }
    }

    public func markComplete(_ step: CustomStep, in lesson: CustomLesson, of course: CustomCourse) {
        data.completedExercises.insert(course.progressKey(step, of: lesson))
        save()
    }

    /// A step's own progress, or for the one step an older lesson became (it shares the lesson's id), the lesson's.
    public func isComplete(_ step: CustomStep, in lesson: CustomLesson, of course: CustomCourse) -> Bool {
        data.completedExercises.contains(course.progressKey(step, of: lesson))
            || (step.id == lesson.id && data.completedExercises.contains(course.progressKey(lesson)))
    }

    public func completedSteps(in lesson: CustomLesson, of course: CustomCourse) -> Int {
        lesson.steps.filter { isComplete($0, in: lesson, of: course) }.count
    }

    /// Share of a course's usable steps that are done, 0…1 (0 when it has none).
    public func progress(of course: CustomCourse) -> Double {
        var total = 0, done = 0
        for (i, lesson) in course.lessons.enumerated() {
            for (j, step) in lesson.steps.enumerated() where course.isUsable(lesson: i, step: j) {
                total += 1
                if isComplete(step, in: lesson, of: course) { done += 1 }
            }
        }
        return total == 0 ? 0 : Double(done) / Double(total)
    }

    /// True once any step of the course is done.
    public func hasStarted(_ course: CustomCourse) -> Bool {
        course.lessons.contains { lesson in lesson.steps.contains { isComplete($0, in: lesson, of: course) } }
    }

    /// Where to carry on in one of the user's courses: the first usable step not yet done.
    public func nextStep(in course: CustomCourse) -> (lesson: Int, step: Int)? {
        for (i, lesson) in course.lessons.enumerated() {
            for (j, step) in lesson.steps.enumerated()
                where course.isUsable(lesson: i, step: j) && !isComplete(step, in: lesson, of: course) {
                return (i, j)
            }
        }
        return nil
    }

    /// Forgets which lessons and steps of the course are done. Sessions stay in Statistics.
    public func resetProgress(of course: CustomCourse) {
        let prefix = "custom.\(course.id.uuidString)."
        data.completedExercises = data.completedExercises.filter { !$0.hasPrefix(prefix) }
        save()
    }

    // MARK: - Books

    public func markRead(_ page: BookPage, of book: Book) {
        data.bookPages.insert(page.key(book: book.id))
        save()
    }

    public func isRead(_ page: BookPage, of book: Book) -> Bool { data.bookPages.contains(page.key(book: book.id)) }

    /// Pages of a chapter typed to the end.
    public func pagesRead(chapter: Int, of book: Book) -> Int {
        guard book.chapters.indices.contains(chapter) else { return 0 }
        return book.chapters[chapter].pages.indices.filter { isRead(BookPage(chapter: chapter, page: $0), of: book) }.count
    }

    public func pagesRead(of book: Book) -> Int { book.chapters.indices.reduce(0) { $0 + pagesRead(chapter: $1, of: book) } }

    /// Where to carry on: the first page not yet typed, in reading order. Nil when the whole book is done.
    public func nextPage(of book: Book) -> BookPage? {
        for (c, chapter) in book.chapters.enumerated() {
            for p in chapter.pages.indices where !isRead(BookPage(chapter: c, page: p), of: book) {
                return BookPage(chapter: c, page: p)
            }
        }
        return nil
    }

    public func completedCount(course: CourseID = .touch, lesson: Int) -> Int {
        Course.with(course).exercises.filter { isComplete(ExerciseRef(course: course, lesson: lesson, kind: $0)) }.count
    }

    /// Share of a course's exercises completed, 0…1.
    public func progress(of course: CourseID) -> Double {
        let c = Course.with(course)
        let done = c.lessons.reduce(0) { $0 + completedCount(course: course, lesson: $1.id) }
        return Double(done) / Double(max(1, c.lessons.count * c.exercises.count))
    }

    /// Progress through the touch typing course.
    public var courseProgress: Double { progress(of: .touch) }

    /// The first exercise of a course not yet completed.
    public func nextExercise(in course: CourseID) -> (lesson: Int, kind: ExerciseKind)? {
        let c = Course.with(course)
        for lesson in c.lessons {
            for kind in c.exercises where !isComplete(ExerciseRef(course: course, lesson: lesson.id, kind: kind)) {
                return (lesson.id, kind)
            }
        }
        return nil
    }

    public func addGameScore(_ score: GameScore) {
        data.gameScores.append(score)
        save()
    }

    /// One game's best scores, best first (fastest first for races scored by time).
    public func topScores(game: String, order: ScoreBoard.Order = .highestFirst, limit: Int = 10) -> [GameScore] {
        ScoreBoard.top(game: game, in: data.gameScores, order: order, limit: limit)
    }

    /// Keys with enough attempts and a noticeable miss rate, worst first.
    public func difficultKeys(minAttempts: Int = 12, minMissRate: Double = 0.06, limit: Int = 8) -> [(key: String, stat: KeyStat)] {
        data.keyStats
            .filter { $0.value.attempts >= minAttempts && $0.value.missRate >= minMissRate }
            .sorted { $0.value.missRate > $1.value.missRate }
            .prefix(limit)
            .map { (key: $0.key, stat: $0.value) }
    }

    public func resetAll() {
        data = UserData()
        save()
    }

    public func save() {
        guard let fileURL else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Self.encoder.encode(data).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Grabwell Typing Tutor: could not save progress: \(error)")
        }
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}
