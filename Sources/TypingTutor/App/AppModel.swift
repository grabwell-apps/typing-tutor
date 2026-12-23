import TypingTutorCore
import Observation
import SwiftUI

enum Route: String, CaseIterable, Identifiable {
    case speed, lessons, review, test, games, statistics, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .speed: return String(localized: "Speed Test")
        case .lessons: return String(localized: "Lessons")
        case .review: return String(localized: "Custom Review")
        case .test: return String(localized: "Typing Test")
        case .games: return String(localized: "Games")
        case .statistics: return String(localized: "Statistics")
        case .settings: return String(localized: "Settings")
        }
    }

    var symbol: String {
        switch self {
        case .speed: return "speedometer"
        case .lessons: return "book.closed"
        case .review: return "scope"
        case .test: return "stopwatch"
        case .games: return "gamecontroller"
        case .statistics: return "chart.bar.xaxis"
        case .settings: return "gearshape"
        }
    }
}

/// An exercise, test or review in progress.
@Observable
final class RunContext: Identifiable {
    let id = UUID()
    let kind: SessionKind
    let title: String
    let subtitle: String
    let session: TypingSession
    let course: CourseID?
    let lesson: Int?
    let exercise: ExerciseKind?
    /// Exams must reach these to pass.
    let requiredAccuracy: Double?
    let requiredSpeed: Double?
    /// Lesson checks only: an uneven rhythm fails the check.
    var requiresEvenRhythm = false
    /// Lesson checks only: the rules the last attempt missed.
    var checkResult: LessonCheckResult?
    var record: SessionRecord?
    /// True when the learner took the adaptive-length offer to finish early.
    var finishedEarly = false
    /// New-key introduction shown before a "New keys" drill: each key is shown, then pressed once.
    var introKeys: [Character] = []
    var introStep = 0
    /// The last wrong key pressed during the introduction.
    var introMiss: Character?
    var introActive: Bool { introStep < introKeys.count }
    /// Number-pad course only: set when a digit came from the number row instead of the keypad.
    var usedNumberRow = false
    /// Game steps (junior course): the characters the Bubble Pop round uses. Game steps have no typing text.
    var gameCharacters: [Character] = []
    /// How long a game round lasts.
    var gameSeconds: Double = JuniorCourse.gameSeconds
    var isGame: Bool { exercise == .game }
    /// A book page being typed (Reading course): which book and page, so finishing it marks it read.
    var bookID: String?
    var bookPage: BookPage?
    /// A lesson from the user's own courses.
    var customCourseID: UUID?
    var customLessonIndex: Int?
    /// A step of a lesson in the user's own courses (AppModel+Courses.swift): which step, and the page it shows.
    var customStep: CustomStepRun?
    /// Run from the course editor's Preview: results are shown but nothing is recorded or marked done.
    var isPreview = false
    /// Set when a test was stopped before its end: how much of the text had been typed (0–1).
    var interruptedAt: Double?
    /// Typing tests: "Don't show results". The result is saved to Statistics but not shown.
    var hidesResults = false
    /// Typing tests: the pass mark measures gross speed instead of net.
    var passMarkUsesGrossSpeed = false
    /// True when this run finished the last remaining step of its lesson (results show "Lesson complete").
    var completedLesson = false
    /// The test taken at the end of the welcome, to measure progress against.
    var isStartingTest = false

    init(kind: SessionKind, title: String, subtitle: String, session: TypingSession, course: CourseID? = nil,
         lesson: Int? = nil, exercise: ExerciseKind? = nil, requiredAccuracy: Double? = nil, requiredSpeed: Double? = nil) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.session = session
        self.course = course
        self.lesson = lesson
        self.exercise = exercise
        self.requiredAccuracy = requiredAccuracy
        self.requiredSpeed = requiredSpeed
    }

    /// A lesson check, with or without pass rules ("No goals" has none).
    var isExam: Bool { exercise == .exam || requiredAccuracy != nil }
    /// True for the number-pad course: guides point at the keypad, not the main keyboard.
    var usesKeypad: Bool { course.map { Course.with($0).usesKeypad } ?? false }
}

@Observable
final class AppModel {
    /// Opens on Lessons, or on the Speed Test when Settings says so (set at launch);
    /// `--args -startPage settings` (a launch argument, never saved) opens another page.
    var route: Route = AppModel.launchPage ?? .lessons
    static var launchPage: Route? {
        Route(rawValue: UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["startPage"] as? String ?? "")
    }
    /// Set by the user menu's "Add or manage users…" so Settings opens scrolled to the Users section.
    var showUsersInSettings = false
    var run: RunContext?
    var selectedLesson: Int = 0
    /// The Review page's choices, kept between runs.
    let reviewOptions = ReviewOptions()
    var layout: KeyboardLayoutMap = .current()
    /// How the typing language is typed; not direct for Korean, Vietnamese, Japanese and Chinese, whose keys
    /// Grabwell Typing Tutor reads itself instead of the input method's output.
    private(set) var typingConverter = TypingConverter.direct
    /// Re-generates text for "Try again" with a fresh seed.
    @ObservationIgnored private var lastStart: (() -> RunContext)?

    /// The shape macOS reports for the attached keyboard; Settings can override it.
    var detectedShape: KeyboardShape = .detected()

    func refreshLayout() {
        layout = typingConverter.layout(for: .current())
        detectedShape = .detected()
    }

    /// Follows the typing language: its typing scheme for all text, and the keyboard it is typed on.
    func use(_ language: TypingLanguage) {
        typingConverter = language.content.converter
        TypingConverter.current = typingConverter
        refreshLayout()
    }

    // MARK: - Starting

    /// `store` supplies the learner's difficult keys, which the Quick Typing Boost drills aim at.
    func startLesson(_ courseID: CourseID, _ lesson: Int, _ kind: ExerciseKind, settings: AppSettings, store: DataStore) {
        let weakKeys = courseID == .boost ? store.difficultKeys().compactMap { $0.key.count == 1 ? $0.key.first : nil } : []
        let factory = { [unowned self] () -> RunContext in
            let course = Course.with(courseID)
            let text = course.text(for: kind, lesson: lesson, layout: layout, length: settings.lessonLength.factor,
                                   language: settings.typingLanguage, weakKeys: weakKeys)
            let isExam = kind == .exam
            let rules = isExam ? course.checkRules(lesson: lesson, goal: settings.goal) : nil
            let context = RunContext(kind: .lesson, title: course.lessonTitle(lesson),
                              subtitle: "\(course.title(for: kind)) · \(course.objective(for: kind))",
                              session: TypingSession(text: text, wrapWidth: isExam ? 48 : 60),
                              course: courseID, lesson: lesson, exercise: kind,
                              requiredAccuracy: rules?.accuracy, requiredSpeed: rules?.speed)
            if kind == .game {
                context.gameCharacters = course.gameCharacters(lesson: lesson, layout: self.layout)
            }
            context.requiresEvenRhythm = rules != nil && settings.rhythmInChecks
            if kind == .keyIntro {
                let layout = self.layout
                context.introKeys = Array(course.newCharacters(lesson: lesson, layout: layout, language: settings.typingLanguage)
                    .filter { course.usesKeypad ? layout.keypadCode(of: $0) != nil : layout.canType($0) }
                    .prefix(8))
            }
            return context
        }
        begin(factory)
    }

    /// A lesson from one of the user's own courses, with the course's lesson check when it has one.
    /// Types one page of a book. Typing it to the end marks the page read.
    func startBookPage(_ book: Book, _ page: BookPage) {
        guard let text = book.text(of: page) else { return }
        let chapter = book.chapters[page.chapter]
        begin {
            let context = RunContext(kind: .lesson, title: book.title,
                                     subtitle: String(localized: "Chapter \(page.chapter + 1): \(chapter.title) · page \(page.page + 1) of \(chapter.pages.count)"),
                                     session: TypingSession(text: text, wrapWidth: 60))
            context.bookID = book.id
            context.bookPage = page
            return context
        }
    }

    /// A typing test. `passMark` makes it pass or fail; `hideResults` saves the result without showing it.
    func startTest(_ text: TestText, minutes: Int, preventBackspace: Bool, hideResults: Bool = false,
                   passMark: (speed: Double, accuracy: Double)? = nil, startingTest: Bool = false) {
        startTest(text, settings: CustomTestSettings(minutes: minutes, hideResults: hideResults, preventBackspace: preventBackspace,
                                                     passMark: passMark.map { .init(speed: $0.speed, accuracy: $0.accuracy) }),
                  startingTest: startingTest)
    }

    func startReview(keys: [Character], wordsToo: Bool, pairs: [String] = [], length: ReviewLength = .normal,
                     theme: WordTheme = .everyday, crazy: Bool = false, exercise: ReviewExercise = .drill,
                     wordLetters: Set<Character>? = nil, language: TypingLanguage = .english) {
        let factory = { [unowned self] () -> RunContext in
            var focus: [String] = []
            if !keys.isEmpty { focus.append(String(localized: "keys \(keys.map(String.init).joined(separator: " "))")) }
            if exercise == .drill, !pairs.isEmpty { focus.append(String(localized: "pairs \(pairs.joined(separator: " "))")) }
            if exercise == .game {
                let context = RunContext(kind: .review, title: String(localized: "Custom Review: Bubble Pop"),
                                         subtitle: String(localized: "Focus: \(focus.joined(separator: " · "))"),
                                         session: TypingSession(text: "", wrapWidth: 60), exercise: .game)
                context.gameCharacters = ReviewGame.characters(focus: keys, layout: layout)
                context.gameSeconds = length.gameSeconds
                return context
            }
            let text = Curriculum.reviewText(focus: keys, layout: layout, wordsToo: wordsToo, pairs: pairs,
                                             length: length, theme: theme, crazy: crazy, wordLetters: wordLetters,
                                             language: language)
            return RunContext(kind: .review, title: String(localized: "Custom Review"),
                              subtitle: String(localized: "Focus: \(focus.joined(separator: " · "))"),
                              session: TypingSession(text: text, wrapWidth: 60))
        }
        begin(factory)
    }

    func begin(_ factory: @escaping () -> RunContext) {
        lastStart = factory
        run = factory()
    }

    func retry() {
        guard let lastStart else { return }
        run = lastStart()
    }

    func endRun() {
        run = nil
        lastStart = nil
        followPendingRoute()
    }

    // MARK: - Leaving from the sidebar

    /// A sidebar page picked while an exercise that asks before leaving is open. The exercise asks, then goes
    /// there (`followPendingRoute`) or stays (`pendingRoute = nil`).
    var pendingRoute: Route?
    /// The course open in My Courses (nil: the first). Here rather than in the page, so the sidebar can show it.
    var customCourseSelection: UUID?
    /// How many open exercises ask before leaving (registered with `asksBeforeLeaving`).
    @ObservationIgnored var leaveGuards = 0

    /// The sidebar's pages: straight there, unless an open exercise wants to ask first.
    func navigate(to route: Route) {
        if leaveGuards > 0 {
            pendingRoute = route
        } else {
            endRun()
            self.route = route
        }
    }

    func followPendingRoute() {
        guard let pending = pendingRoute else { return }
        pendingRoute = nil
        route = pending
    }

    // MARK: - Profiles

    /// The "Who's practising?" screen: at launch when the current user has a password, or while switching to a
    /// user who has one. `cancellable` is false at launch (there's nobody to go back to).
    struct UserGate: Equatable {
        var target: String
        var cancellable: Bool
    }

    var gate: UserGate?

    /// Switches user, asking for the password first if the user has one.
    func switchProfile(to id: String, profiles: ProfileDirectory, store: DataStore) {
        guard id != profiles.currentID else { return }
        if profiles.profiles.first(where: { $0.id == id })?.hasPassword == true {
            endRun()
            gate = UserGate(target: id, cancellable: true)
            return
        }
        openProfile(id, profiles: profiles, store: store)
    }

    /// Switches without asking (the gate has checked the password).
    func openProfile(_ id: String, profiles: ProfileDirectory, store: DataStore) {
        gate = nil
        guard id != profiles.currentID else { return }
        endRun()
        profiles.select(id)
        store.open(fileURL: profiles.currentProgressURL)
        selectedLesson = 0
    }

    /// Next exercise in the lesson, or the first of the next lesson.
    func nextExercise(after run: RunContext) -> (lesson: Int, kind: ExerciseKind)? {
        guard let course = run.course, let lesson = run.lesson, let kind = run.exercise else { return nil }
        return Course.with(course).exercise(after: kind, lesson: lesson)
    }

    // MARK: - Lesson order

    /// With "lessons in order" on, a lesson opens once the previous lesson check is passed.
    func isUnlocked(course: CourseID, lesson: Int, store: DataStore, settings: AppSettings) -> Bool {
        guard settings.lessonsInOrder, lesson > 0 else { return true }
        return store.isComplete(ExerciseRef(course: course, lesson: lesson - 1, kind: .exam))
    }

    // MARK: - Finishing

    /// Ends a drill early (adaptive length): scores what was typed so far.
    /// A typing test stopped before its end: its results show, marked "Interrupted", and it is kept in the completed
    /// tests list only. Results from incomplete material stay out of statistics, goals and progress.
    func interruptTest(_ run: RunContext, store: DataStore, settings: AppSettings) {
        guard run.record == nil, run.kind == .test, run.session.isStarted, !run.session.isFinished else { return }
        run.interruptedAt = run.session.progress
        run.session.finish()
        let metrics = run.session.metrics()
        var record = SessionRecord(date: Date(), kind: run.kind, title: run.title, metrics: metrics,
                                   missedKeys: Feedback.keysToWatch(run.session.keyStats),
                                   missedPairs: Feedback.pairsToWatch(run.session.bigramStats))
        record.stoppedAt = run.interruptedAt
        run.record = record
        if !run.isPreview, metrics.keystrokes > 0 { store.keepInterruptedTest(record) }
        Sounds.done(enabled: settings.sounds)
    }

    func finishEarly(_ run: RunContext, store: DataStore, settings: AppSettings) {
        guard run.record == nil, !run.session.isFinished else { return }
        run.session.finish()
        run.finishedEarly = true
        complete(run, store: store, settings: settings)
    }

    /// A lesson's game round ran to the end: the step counts as done, whatever the score.
    func completeGame(_ run: RunContext, store: DataStore, settings: AppSettings) {
        guard run.isGame, let course = run.course, let lesson = run.lesson else { return }
        store.markComplete(ExerciseRef(course: course, lesson: lesson, kind: .game))
        Sounds.done(enabled: settings.sounds)
    }

    func complete(_ run: RunContext, store: DataStore, settings: AppSettings) {
        guard run.record == nil else { return }
        let metrics = run.session.metrics()
        var passed: Bool?
        if let acc = run.requiredAccuracy, let speed = run.requiredSpeed {
            let check = LessonCheck.evaluate(metrics, accuracy: acc, speed: speed, evenRhythm: run.requiresEvenRhythm,
                                             grossSpeed: run.passMarkUsesGrossSpeed)
            run.checkResult = check
            passed = check.passed
        }
        let record = SessionRecord(date: Date(), kind: run.kind, title: run.title, metrics: metrics, passed: passed,
                                   course: run.course ?? (run.bookID != nil ? .reading : nil), customCourse: run.customCourseID,
                                   missedKeys: Feedback.keysToWatch(run.session.keyStats),
                                   missedPairs: Feedback.pairsToWatch(run.session.bigramStats))
        run.record = record
        // Previews from the course editor show results but record nothing and mark nothing done.
        if run.isPreview { Sounds.done(enabled: settings.sounds); return }
        // A run too short to score would put meaningless speeds (thousands of WPM) into history and charts.
        guard metrics.keystrokes > 0, !metrics.isTooShort else { return }
        store.record(record, keyStats: run.session.keyStats, bigramStats: run.session.bigramStats)
        if run.isStartingTest { store.markStartingTest(record) }
        if let id = run.bookID, let page = run.bookPage, let book = Book.with(id: id), !run.finishedEarly {
            store.markRead(page, of: book)
        }
        completeCustomStep(run, passed: passed, store: store)
        if run.course == .touch, store.data.courseLayout == nil, !layout.id.isEmpty {
            store.setCourseLayout(CourseLayout(id: layout.id, name: layout.name))
        }
        if let course = run.course, let lesson = run.lesson, let kind = run.exercise, !metrics.isTooShort {
            // Drills count once finished; the lesson check must be passed (with "No goals" it has no rules).
            if kind != .exam || passed != false {
                run.completedLesson = markStepComplete(ExerciseRef(course: course, lesson: lesson, kind: kind), store: store)
            }
        }
        Sounds.done(enabled: settings.sounds)
    }
}

/// Test session titles: "Typing Test: <text>", stored with each session in the language used at the time.
enum TestTitle {
    static func make(_ textTitle: String) -> String { String(localized: "Typing Test: \(textTitle)") }

    /// The text's own title, from a stored session title in English or the current language.
    static func textTitle(from stored: String) -> String {
        let localizedPrefix = make("\u{1}").components(separatedBy: "\u{1}").first ?? ""
        for prefix in ["Typing Test: ", localizedPrefix] where !prefix.isEmpty && stored.hasPrefix(prefix) {
            return String(stored.dropFirst(prefix.count))
        }
        return stored
    }
}

/// Durations in the interface language ("1 hr, 5 min").
enum DurationText {
    static func minutes(_ minutes: Double, wide: Bool = false) -> String {
        let total = max(0, Int(minutes.rounded()))
        return Duration.seconds(total * 60).formatted(.units(allowed: [.hours, .minutes], width: wide ? .wide : .abbreviated))
    }

    static func seconds(_ seconds: Double, wide: Bool = false) -> String {
        let total = max(0, Int(seconds.rounded()))
        return Duration.seconds(total).formatted(.units(allowed: [.minutes, .seconds], width: wide ? .wide : .abbreviated))
    }
}
