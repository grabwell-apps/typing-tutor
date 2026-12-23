import Foundation

/// A course the user writes, or copies from a built-in course. Saved with the user's data, and shared as a `.json`
/// course file. Each lesson is an ordered list of steps: instructions, key introductions, drills and a lesson check.
public struct CustomCourse: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var title: String
    /// What the course is about, for the learner and the lesson plan.
    public var summary: String
    /// The keyboard layout the course is written for. Nil: any keyboard.
    public var keyboard: CourseLayout?
    /// The language of the words Grabwell Typing Tutor adds (generated checks, words in key drills). Nil: the typing language
    /// chosen in Settings, as courses did before they had a language.
    public var language: TypingLanguage?
    /// How long a lesson is planned to take, unless the lesson sets its own time.
    public var lessonMinutes: Int
    public var lessons: [CustomLesson]
    /// Goals: the speed and accuracy a lesson check needs to pass. Lessons can set their own. Nil: finishing is enough.
    public var targetSpeed: Double?
    public var targetAccuracy: Double?

    public static let defaultLessonMinutes = 10

    public init(title: String, summary: String = "", keyboard: CourseLayout? = nil, language: TypingLanguage? = nil,
                lessonMinutes: Int = CustomCourse.defaultLessonMinutes, lessons: [CustomLesson] = [],
                targetSpeed: Double? = nil, targetAccuracy: Double? = nil) {
        self.title = title
        self.summary = summary
        self.keyboard = keyboard
        self.language = language
        self.lessonMinutes = lessonMinutes
        self.lessons = lessons
        self.targetSpeed = targetSpeed
        self.targetAccuracy = targetAccuracy
    }

    enum CodingKeys: String, CodingKey {
        case id, title, summary, keyboard, language, lessonMinutes, lessons, targetSpeed, targetAccuracy
    }

    /// Every field but the lessons is optional on disk: courses saved before details existed still load.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        summary = (try? c.decodeIfPresent(String.self, forKey: .summary)) ?? ""
        keyboard = try? c.decodeIfPresent(CourseLayout.self, forKey: .keyboard)
        language = try? c.decodeIfPresent(TypingLanguage.self, forKey: .language)
        lessonMinutes = CustomCourse.clampMinutes((try? c.decodeIfPresent(Int.self, forKey: .lessonMinutes)) ?? CustomCourse.defaultLessonMinutes)
        lessons = try c.decodeIfPresent([CustomLesson].self, forKey: .lessons) ?? []
        targetSpeed = try? c.decodeIfPresent(Double.self, forKey: .targetSpeed)
        targetAccuracy = try? c.decodeIfPresent(Double.self, forKey: .targetAccuracy)
    }

    static func clampMinutes(_ minutes: Int) -> Int { min(max(minutes, 1), 240) }

    /// Progress key for a lesson completed before lessons had steps: "custom.<course>.<lesson>".
    public func progressKey(_ lesson: CustomLesson) -> String { "custom.\(id.uuidString).\(lesson.id.uuidString)" }

    /// Progress key for one step: "custom.<course>.<lesson>.<step>".
    public func progressKey(_ step: CustomStep, of lesson: CustomLesson) -> String {
        "custom.\(id.uuidString).\(lesson.id.uuidString).\(step.id.uuidString)"
    }
}

public struct CustomLesson: Codable, Identifiable, Hashable, Sendable {
    /// The two kinds of lesson before lessons had steps. Still read from older data and files.
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case text, keys
    }

    public var id = UUID()
    public var title: String
    /// The keys this lesson introduces, e.g. "f j". Key introduction steps add theirs too.
    public var keys: String
    /// Planned lesson time in minutes. Nil: the course's lesson time.
    public var minutes: Int?
    /// The lesson's own goals. Nil: the course's goals.
    public var targetSpeed: Double?
    public var targetAccuracy: Double?
    /// Notes for the teacher. Shown in the editor and the lesson plan, never to learners.
    public var notes: String
    public var steps: [CustomStep]

    public init(title: String, keys: String = "", steps: [CustomStep], minutes: Int? = nil,
                targetSpeed: Double? = nil, targetAccuracy: Double? = nil, notes: String = "") {
        self.title = title
        self.keys = keys
        self.steps = steps
        self.minutes = minutes
        self.targetSpeed = targetSpeed
        self.targetAccuracy = targetAccuracy
        self.notes = notes
    }

    /// A lesson in the older shape: a text to type, or keys to drill. It becomes a lesson with one step.
    public init(title: String, kind: Kind = .text, text: String = "", keys: String = "") {
        self.title = title
        self.keys = kind == .keys ? keys : ""
        self.minutes = nil
        self.targetSpeed = nil
        self.targetAccuracy = nil
        self.notes = ""
        var step = CustomLesson.migratedStep(kind: kind, text: text, keys: keys)
        // The step shares the lesson's id, so a lesson completed before steps existed counts as this step done.
        step.id = id
        self.steps = [step]
    }

    enum CodingKeys: String, CodingKey {
        case id, title, keys, minutes, targetSpeed, targetAccuracy, notes, steps
    }

    private enum LegacyKeys: String, CodingKey {
        case kind, text
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        var keys = (try? c.decodeIfPresent(String.self, forKey: .keys)) ?? ""
        minutes = (try? c.decodeIfPresent(Int.self, forKey: .minutes)).map { CustomCourse.clampMinutes($0) }
        targetSpeed = try? c.decodeIfPresent(Double.self, forKey: .targetSpeed)
        targetAccuracy = try? c.decodeIfPresent(Double.self, forKey: .targetAccuracy)
        notes = (try? c.decodeIfPresent(String.self, forKey: .notes)) ?? ""
        if let steps = try c.decodeIfPresent([CustomStep].self, forKey: .steps) {
            self.steps = steps
        } else {
            // Saved before lessons had steps: a text lesson becomes one text drill, a keys lesson one key drill.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            let kind = Kind(rawValue: (try? legacy.decodeIfPresent(String.self, forKey: .kind)) ?? "") ?? .text
            let text = (try? legacy.decodeIfPresent(String.self, forKey: .text)) ?? ""
            var step = CustomLesson.migratedStep(kind: kind, text: text, keys: keys)
            step.id = id
            if kind != .keys { keys = "" }
            steps = [step]
        }
        self.keys = keys
    }

    /// The step an older lesson becomes. A keys lesson keeps its behaviour: groups of its keys, then words made
    /// from every key learned so far.
    static func migratedStep(kind: Kind, text: String, keys: String) -> CustomStep {
        switch kind {
        case .text: return .textDrill(text)
        case .keys: return .keyDrill(keys: keys, groupSize: 4, repeats: 1, mistakeRepeats: 0, addWords: true)
        }
    }

    // MARK: - Older API

    /// The text of the first text drill (older lessons had one text).
    public var text: String { steps.first { $0.kind == .textDrill }?.text ?? "" }

    /// What the older two kinds would call this lesson: keys when it starts with a key drill.
    public var kind: Kind { steps.first { $0.kind != .instructions && $0.kind != .keyIntro }?.kind == .keyDrill ? .keys : .text }

    /// The keys the lesson introduces, without spaces or repeats.
    public var keyCharacters: [Character] { CustomLesson.characters(keys) }

    /// True when some step has something to show or type.
    public var isUsable: Bool { steps.contains { $0.hasContent || ($0.kind == .check && !keyCharacters.isEmpty) } }

    /// The characters of a keys field ("f j", "fj"), without spaces or repeats, in order.
    public static func characters(_ keys: String) -> [Character] {
        var seen = Set<Character>()
        return keys.filter { !$0.isWhitespace && seen.insert($0).inserted }.map { $0 }
    }

    /// Text for typing: straight quotes and dashes, tabs and runs of spaces as single spaces, at most one blank line.
    public static func normalised(_ text: String) -> String {
        var t = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for (from, to) in [("“", "\""), ("”", "\""), ("‘", "'"), ("’", "'"), ("—", "-"), ("–", "-"), ("…", "..."),
                           ("\t", " "), ("\u{00A0}", " ")] {
            t = t.replacingOccurrences(of: from, with: to)
        }
        let lines = t.split(separator: "\n", omittingEmptySubsequences: false).map {
            $0.split(separator: " ").joined(separator: " ")
        }
        var out: [String] = []
        for line in lines where !(line.isEmpty && (out.last?.isEmpty ?? true)) { out.append(line) }
        while out.last?.isEmpty == true { out.removeLast() }
        return out.joined(separator: "\n")
    }
}

/// One step of a lesson. Fields that a kind doesn't use are kept, so switching kind back loses nothing.
public struct CustomStep: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Identifiable, Sendable {
        /// A page to read, with an optional picture, and a Continue button.
        case instructions
        /// The learner presses each key in turn on the on-screen keyboard.
        case keyIntro
        /// Groups of keys, each line typed a set number of times.
        case keyDrill
        /// A text typed as written.
        case textDrill
        /// A text scored against the lesson's goals.
        case check

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .instructions: return String(localized: "Instructions")
            case .keyIntro: return String(localized: "Key introduction")
            case .keyDrill: return String(localized: "Key drill")
            case .textDrill: return String(localized: "Text drill")
            case .check: return String(localized: "Lesson check")
            }
        }

        public var symbol: String {
            switch self {
            case .instructions: return "doc.richtext"
            case .keyIntro: return "hand.point.up.left"
            case .keyDrill: return "square.grid.3x1.below.line.grid.1x2"
            case .textDrill: return "text.alignleft"
            case .check: return "checkmark.seal"
            }
        }

        /// Steps the learner types (and that can be scored).
        public var isTyped: Bool { self == .keyDrill || self == .textDrill || self == .check }
    }

    public var id = UUID()
    public var kind: Kind
    /// Optional name; the kind's name when empty.
    public var title: String
    /// Instructions: the page text. Key introduction: the text read before pressing Space. Drills and checks: the
    /// text to type (a check with no text is made from the lesson's keys).
    public var text: String
    /// Key introduction and key drill: the keys, e.g. "f j".
    public var keys: String
    /// Instructions: a PNG picture, at most about 1200 pixels and 1 MB.
    public var picture: Data?
    /// Key introduction: show `text` first and wait for Space.
    public var spaceFirst: Bool
    /// Key drill: keys per group (one group per line), 1–4.
    public var groupSize: Int
    /// Key drill: how many times each group's line is typed, 1–5.
    public var repeats: Int
    /// Key drill: how many more times a group is typed after a mistake in it, 0–5.
    public var mistakeRepeats: Int
    /// Key drill: add words made only of keys learned so far.
    public var addWords: Bool

    public init(kind: Kind, title: String = "", text: String = "", keys: String = "", picture: Data? = nil,
                spaceFirst: Bool = false, groupSize: Int = 4, repeats: Int = 2, mistakeRepeats: Int = 1, addWords: Bool = false) {
        self.kind = kind
        self.title = title
        self.text = text
        self.keys = keys
        self.picture = picture
        self.spaceFirst = spaceFirst
        self.groupSize = CustomStep.clamp(groupSize, 1...4)
        self.repeats = CustomStep.clamp(repeats, 1...5)
        self.mistakeRepeats = CustomStep.clamp(mistakeRepeats, 0...5)
        self.addWords = addWords
    }

    public static func instructions(title: String = "", text: String = "", picture: Data? = nil) -> CustomStep {
        CustomStep(kind: .instructions, title: title, text: text, picture: picture)
    }

    public static func keyIntro(keys: String, text: String = "", spaceFirst: Bool = false) -> CustomStep {
        CustomStep(kind: .keyIntro, text: text, keys: keys, spaceFirst: spaceFirst)
    }

    public static func keyDrill(keys: String, groupSize: Int = 4, repeats: Int = 2, mistakeRepeats: Int = 1,
                                addWords: Bool = false) -> CustomStep {
        CustomStep(kind: .keyDrill, keys: keys, groupSize: groupSize, repeats: repeats, mistakeRepeats: mistakeRepeats,
                   addWords: addWords)
    }

    public static func textDrill(_ text: String, title: String = "") -> CustomStep {
        CustomStep(kind: .textDrill, title: title, text: text)
    }

    public static func check(_ text: String = "", title: String = "") -> CustomStep {
        CustomStep(kind: .check, title: title, text: text)
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, title, text, keys, picture, spaceFirst, groupSize, repeats, mistakeRepeats, addWords
    }

    /// Lenient: an unknown kind (from a newer version) reads as a text drill instead of failing the whole file.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = Kind(rawValue: (try? c.decodeIfPresent(String.self, forKey: .kind)) ?? "") ?? .textDrill
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        text = (try? c.decodeIfPresent(String.self, forKey: .text)) ?? ""
        keys = (try? c.decodeIfPresent(String.self, forKey: .keys)) ?? ""
        picture = try? c.decodeIfPresent(Data.self, forKey: .picture)
        spaceFirst = (try? c.decodeIfPresent(Bool.self, forKey: .spaceFirst)) ?? false
        groupSize = CustomStep.clamp((try? c.decodeIfPresent(Int.self, forKey: .groupSize)) ?? 4, 1...4)
        repeats = CustomStep.clamp((try? c.decodeIfPresent(Int.self, forKey: .repeats)) ?? 2, 1...5)
        mistakeRepeats = CustomStep.clamp((try? c.decodeIfPresent(Int.self, forKey: .mistakeRepeats)) ?? 1, 0...5)
        addWords = (try? c.decodeIfPresent(Bool.self, forKey: .addWords)) ?? false
    }

    static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int { min(max(value, range.lowerBound), range.upperBound) }

    /// The step's name, or its kind's.
    public var displayTitle: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? kind.title : t
    }

    public var keyCharacters: [Character] { CustomLesson.characters(keys) }

    /// A copy with a new id, for "Duplicate".
    public func duplicated() -> CustomStep {
        var copy = self
        copy.id = UUID()
        return copy
    }

    /// True when the step itself has something to show or type. A check with no text also needs the lesson's keys.
    public var hasContent: Bool {
        switch kind {
        case .instructions:
            return picture != nil || !(title + text).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .keyIntro, .keyDrill: return !keyCharacters.isEmpty
        case .textDrill, .check: return !CustomLesson.normalised(text).isEmpty
        }
    }
}

// MARK: - Goals, keys and text

extension CustomCourse {
    /// The lesson's own goals, or else the course's. Nil when neither sets them.
    public func goals(lesson index: Int) -> (speed: Double, accuracy: Double)? {
        guard lessons.indices.contains(index) else { return nil }
        let lesson = lessons[index]
        if let speed = lesson.targetSpeed, let accuracy = lesson.targetAccuracy { return (speed, accuracy) }
        if let speed = targetSpeed, let accuracy = targetAccuracy { return (speed, accuracy) }
        return nil
    }

    /// Whether a step is scored against the goals: the lesson check, or every drill in a lesson that has no check
    /// (as lessons were scored before they had steps).
    public func isScored(lesson index: Int, step: Int) -> Bool {
        guard goals(lesson: index) != nil, lessons[index].steps.indices.contains(step) else { return false }
        let steps = lessons[index].steps
        if steps.contains(where: { $0.kind == .check }) { return steps[step].kind == .check }
        return steps[step].kind == .keyDrill || steps[step].kind == .textDrill
    }

    /// Planned time of a lesson in minutes: its own, or the course's.
    public func minutes(lesson index: Int) -> Int {
        guard lessons.indices.contains(index) else { return lessonMinutes }
        return lessons[index].minutes ?? lessonMinutes
    }

    /// Keys one lesson introduces: its keys field and its key introduction steps.
    public func lessonKeys(_ index: Int) -> [Character] {
        guard lessons.indices.contains(index) else { return [] }
        let lesson = lessons[index]
        let all = lesson.keys + " " + lesson.steps.filter { $0.kind == .keyIntro }.map(\.keys).joined(separator: " ")
        return CustomLesson.characters(all)
    }

    /// Keys introduced in lessons up to and including `index`, in order.
    public func introducedKeys(through index: Int) -> [Character] {
        guard !lessons.isEmpty, index >= 0 else { return [] }
        var seen = Set<Character>()
        var out: [Character] = []
        for i in 0...min(index, lessons.count - 1) {
            for c in lessonKeys(i) where seen.insert(c).inserted { out.append(c) }
        }
        return out
    }

    /// True when the step has something to show or type; a check with no text needs letters introduced so far.
    public func isUsable(lesson index: Int, step: Int) -> Bool {
        guard lessons.indices.contains(index), lessons[index].steps.indices.contains(step) else { return false }
        let s = lessons[index].steps[step]
        if s.kind == .check, !s.hasContent { return introducedKeys(through: index).contains(where: \.isLetter) }
        return s.hasContent
    }

    /// The first usable step at or after `step`, in the lesson.
    public func firstUsableStep(lesson index: Int, from step: Int = 0) -> Int? {
        guard lessons.indices.contains(index) else { return nil }
        return lessons[index].steps.indices.first { $0 >= step && isUsable(lesson: index, step: $0) }
    }

    /// What a step asks the learner to type. Empty for instructions.
    public func text(lesson index: Int, step stepIndex: Int, layout: KeyboardLayoutMap, language: TypingLanguage = .english,
                     seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> String {
        guard lessons.indices.contains(index), lessons[index].steps.indices.contains(stepIndex) else { return "" }
        let step = lessons[index].steps[stepIndex]
        var rng = SeededRandom(seed: seed)
        switch step.kind {
        case .instructions:
            return ""
        case .keyIntro:
            return CustomDrill.introPractice(keys: step.keyCharacters.filter(layout.canTypeKeys))
        case .keyDrill:
            let focus = step.keyCharacters.filter(layout.canTypeKeys)
            guard !focus.isEmpty else { return "" }
            var text = CustomDrill.keyDrill(keys: focus, groupSize: step.groupSize, repeats: step.repeats)
            if step.addWords {
                let known = Set(introducedKeys(through: index).filter(layout.canTypeKeys)).union(focus)
                let words = Curriculum.drillWords(newChars: focus, known: known, plan: CustomDrill.plainPlan, count: 21,
                                                  rng: &rng, language: language)
                text += "\n" + Curriculum.lines(of: words, perLine: 7)
            }
            return text
        case .textDrill:
            return CustomLesson.normalised(step.text)
        case .check:
            let written = CustomLesson.normalised(step.text)
            if !written.isEmpty { return written }
            return generatedCheck(lesson: index, layout: layout, language: language, rng: &rng)
        }
    }

    /// A lesson check made from the keys learned so far, aimed at this lesson's keys.
    func generatedCheck(lesson index: Int, layout: KeyboardLayoutMap, language: TypingLanguage,
                        rng: inout SeededRandom) -> String {
        let known = Set(introducedKeys(through: index).filter(layout.canTypeKeys))
        guard known.contains(where: \.isLetter) else { return "" }
        let own = lessonKeys(index).filter(layout.canTypeKeys)
        let focus = own.isEmpty ? Array(known).sorted() : own
        return Curriculum.sentences(newChars: focus, known: known.union([" "]), plan: CustomDrill.plainPlan, count: 4,
                                    rng: &rng, language: language).joined(separator: " ")
    }

    /// What a lesson asks the learner to type first (older API: lessons used to have one text).
    public func text(for lessonIndex: Int, layout: KeyboardLayoutMap, language: TypingLanguage = .english,
                     seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> String {
        guard lessons.indices.contains(lessonIndex),
              let step = lessons[lessonIndex].steps.firstIndex(where: { $0.kind.isTyped }) else { return "" }
        return text(lesson: lessonIndex, step: step, layout: layout, language: language, seed: seed)
    }

    // MARK: Time estimates

    /// About how long a step takes, in minutes, for a typist at 30 WPM.
    public func estimatedMinutes(lesson index: Int, step stepIndex: Int) -> Double {
        guard lessons.indices.contains(index), lessons[index].steps.indices.contains(stepIndex) else { return 0 }
        let step = lessons[index].steps[stepIndex]
        switch step.kind {
        case .instructions:
            let words = step.text.split(whereSeparator: \.isWhitespace).count
            return max(0.5, Double(words) / TypingTime.readingWPM)
        case .keyIntro:
            let keys = step.keyCharacters
            let reading = step.spaceFirst ? max(0.25, Double(step.text.split(whereSeparator: \.isWhitespace).count) / TypingTime.readingWPM) : 0
            return reading + Double(keys.count) * 0.1 + TypingTime.minutes(characters: CustomDrill.introPractice(keys: keys).count)
        case .keyDrill:
            let drill = CustomDrill.keyDrill(keys: step.keyCharacters, groupSize: step.groupSize, repeats: step.repeats)
            return TypingTime.minutes(characters: drill.count + (step.addWords ? 21 * 6 : 0))
        case .textDrill:
            return TypingTime.minutes(text: step.text)
        case .check:
            let written = CustomLesson.normalised(step.text)
            return TypingTime.minutes(characters: written.isEmpty ? 240 : written.count)
        }
    }

    /// About how long a lesson's steps take, in minutes.
    public func estimatedMinutes(lesson index: Int) -> Double {
        guard lessons.indices.contains(index) else { return 0 }
        return lessons[index].steps.indices.reduce(0) { $0 + estimatedMinutes(lesson: index, step: $1) }
    }
}

// MARK: - Course files

/// The course file format: `{"format": "keycoach-course", "version": 2, "course": {...}}`.
/// Version 1 lessons were a text or keys; version 2 lessons have steps, and the course has details. Both are read.
public enum CustomCourseFile {
    // The tag keeps the app's old name (KeyCoach), so files made before the rename still open.
    public static let format = "keycoach-course"
    public static let version = 2
    /// Larger files are refused. Pictures are at most about 1 MB each, so this leaves room for a picture per lesson.
    public static let maximumBytes = 40_000_000
    /// Pictures larger than this in an imported file are dropped.
    public static let maximumPictureBytes = 2_000_000

    struct Envelope: Codable {
        var format: String
        var version: Int
        var course: CustomCourse
    }

    struct Header: Decodable {
        var format: String
        var version: Int
    }

    public enum ImportError: Error, Equatable {
        case tooLarge, notACourse, newerVersion, empty
    }

    public static func export(_ course: CustomCourse) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(format: format, version: version, course: course))
    }

    /// Reads a course file (any version up to this one), or a plain text file as one text lesson per block (blocks
    /// separated by blank lines; a block's first line becomes its title when it is short). Imported courses get
    /// fresh ids.
    public static func importCourse(_ data: Data, fileName: String) throws -> CustomCourse {
        guard data.count <= maximumBytes else { throw ImportError.tooLarge }
        if let header = try? JSONDecoder().decode(Header.self, from: data) {
            guard header.format == format else { throw ImportError.notACourse }
            guard header.version <= version else { throw ImportError.newerVersion }
            guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else { throw ImportError.notACourse }
            let course = tidied(envelope.course)
            guard course.lessons.indices.contains(where: { i in
                course.lessons[i].steps.indices.contains { course.isUsable(lesson: i, step: $0) }
            }) else { throw ImportError.empty }
            return course
        }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) else {
            throw ImportError.notACourse
        }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") { throw ImportError.notACourse }
        let blocks = CustomLesson.normalised(text).components(separatedBy: "\n\n").filter { !$0.isEmpty }
        guard !blocks.isEmpty else { throw ImportError.empty }
        let lessons = blocks.enumerated().map { i, block -> CustomLesson in
            let lines = block.split(separator: "\n", maxSplits: 1).map(String.init)
            if lines.count == 2, lines[0].count <= 40, !".!?".contains(lines[0].last ?? ".") {
                return CustomLesson(title: lines[0], text: lines[1])
            }
            return CustomLesson(title: String(localized: "Lesson \(i + 1)"), text: block)
        }
        let title = (fileName as NSString).deletingPathExtension
        return CustomCourse(title: title.isEmpty ? String(localized: "Imported course") : title, lessons: lessons)
    }

    /// Fresh ids, tidy texts, goals and settings in range, oversized pictures dropped.
    static func tidied(_ imported: CustomCourse) -> CustomCourse {
        var course = imported
        course.id = UUID()
        course.lessonMinutes = CustomCourse.clampMinutes(course.lessonMinutes)
        course.targetAccuracy = course.targetAccuracy.map { min(max($0, 0), 100) }
        course.targetSpeed = course.targetSpeed.map { min(max($0, 0), 300) }
        course.lessons = course.lessons.map { lesson in
            var l = lesson
            l.id = UUID()
            l.targetAccuracy = l.targetAccuracy.map { min(max($0, 0), 100) }
            l.targetSpeed = l.targetSpeed.map { min(max($0, 0), 300) }
            l.steps = l.steps.map { step in
                var s = step.duplicated()
                if s.kind == .textDrill || s.kind == .check { s.text = CustomLesson.normalised(s.text) }
                if let picture = s.picture, picture.count > maximumPictureBytes { s.picture = nil }
                return s
            }
            return l
        }
        return course
    }
}
