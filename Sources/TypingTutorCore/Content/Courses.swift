import Foundation

/// The courses Grabwell Typing Tutor offers.
public enum CourseID: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Learn every key, lesson by lesson.
    case touch
    /// The touch course's keys for ages about 10–13: shorter lessons, easier checks, a game in each lesson.
    case junior
    /// For learners who know the keys: finger-group and common-word drills with higher targets.
    case speed
    /// The ten-key numeric keypad.
    case numpad
    /// The number row and the symbol keys.
    case symbols
    /// Accented letters and other characters typed with an accent key or Option (Spanish and other languages).
    case accents
    /// The most common words, aimed at the learner's difficult keys: a quick course for people who type already.
    case boost
    /// Graded reading passages in levels, and a public-domain book to type page by page.
    case reading

    public var id: String { rawValue }
}

/// A course: its lessons, the exercises each lesson has, its pass rules and how drill text is made.
public struct Course: Identifiable, Sendable {
    public let id: CourseID
    public let title: String
    /// Short name used in exercise titles and statistics, e.g. "Speed 2: Middle fingers".
    public let shortTitle: String
    public let summary: String
    public let symbol: String
    public let lessons: [LessonPlan]
    public let exercises: [ExerciseKind]
    /// True when the course is typed on the numeric keypad.
    public let usesKeypad: Bool

    /// Name on the course tabs, without the word "Course".
    public var tabTitle: String {
        switch id {
        case .touch: return String(localized: "Touch Typing")
        case .junior: return String(localized: "Junior")
        case .speed: return String(localized: "Speed Building")
        case .numpad: return String(localized: "Number Pad")
        case .symbols: return String(localized: "Numbers & Symbols")
        case .accents: return String(localized: "Accents")
        case .boost: return String(localized: "Quick Boost")
        case .reading: return String(localized: "Reading")
        }
    }

    public static let touch = Course(
        id: .touch, title: Curriculum.courseTitle, shortTitle: String(localized: "Lesson"),
        summary: String(localized: "Learn every key without looking, one small group of keys at a time."),
        symbol: "keyboard", lessons: Curriculum.lessons, exercises: Curriculum.exercises, usesKeypad: false)

    public static let junior = Course(
        id: .junior, title: JuniorCourse.title, shortTitle: String(localized: "Junior"),
        summary: String(localized: "For ages 10–13: the same keys in shorter lessons, with words about school, sport and animals, easier checks and a Bubble Pop round in every lesson."),
        symbol: "backpack", lessons: JuniorCourse.lessons, exercises: JuniorCourse.exercises, usesKeypad: false)

    public static let speed = Course(
        id: .speed, title: String(localized: "Speed Building Course"), shortTitle: String(localized: "Speed"),
        summary: String(localized: "For after the touch typing course: drills for each finger pair and the most common words, with higher speed targets."),
        symbol: "hare", lessons: SpeedCourse.lessons, exercises: SpeedCourse.exercises, usesKeypad: false)

    public static let numpad = Course(
        id: .numpad, title: String(localized: "Number Pad Course"), shortTitle: String(localized: "Number pad"),
        summary: String(localized: "Enter figures quickly on the numeric keypad, the way you would in a spreadsheet. Needs a keyboard with a number pad."),
        symbol: "number.square", lessons: NumpadCourse.lessons, exercises: NumpadCourse.exercises, usesKeypad: true)

    public static let symbols = Course(
        id: .symbols, title: SymbolsCourse.title, shortTitle: String(localized: "Symbols"),
        summary: String(localized: "For after the letters: the number row, then every symbol key, then figures and symbols in everyday text."),
        symbol: "textformat.123", lessons: SymbolsCourse.lessons, exercises: SymbolsCourse.exercises, usesKeypad: false)

    public static let accents = Course(
        id: .accents, title: AccentsCourse.title, shortTitle: String(localized: "Accents"),
        summary: String(localized: "For after the letters: accented letters, ñ and ü, and the opening ¿ and ¡, typed with the accent key or Option."),
        symbol: "character.textbox", lessons: AccentsCourse.lessons, exercises: AccentsCourse.exercises, usesKeypad: false)

    public static let boost = Course(
        id: .boost, title: BoostCourse.title, shortTitle: String(localized: "Boost"),
        summary: String(localized: "Two lessons for people who already type: the 200 most common words, with extra work on your difficult keys."),
        symbol: "bolt", lessons: BoostCourse.lessons, exercises: BoostCourse.exercises, usesKeypad: false)

    public static let reading = Course(
        id: .reading, title: ReadingCourse.title, shortTitle: String(localized: "Level"),
        summary: String(localized: "Reading passages in six levels, from short and simple to fluent prose, and a classic book to type page by page."),
        symbol: "book", lessons: ReadingCourse.lessons, exercises: ReadingCourse.exercises, usesKeypad: false)

    /// Every course in English. See `available(for:)` for other typing languages.
    public static let all: [Course] = [touch, junior, boost, speed, reading, symbols, numpad]

    public static func with(_ id: CourseID) -> Course {
        switch id {
        case .touch: return touch
        case .junior: return junior
        case .speed: return speed
        case .numpad: return numpad
        case .symbols: return symbols
        case .accents: return accents
        case .boost: return boost
        case .reading: return reading
        }
    }

    /// The courses offered when typing in `language`: the Accents course only where the language has accents.
    public static func available(for language: TypingLanguage) -> [Course] {
        language.extraLetters.isEmpty ? all : [touch, junior, accents, boost, speed, reading, symbols, numpad]
    }

    /// "Lesson 3: Index fingers reach up" in the touch course, "Speed 3: Ring fingers" elsewhere.
    public func lessonTitle(_ index: Int) -> String {
        String(localized: "\(shortTitle) \(index + 1): \(lessons[index].title)")
    }

    public func title(for kind: ExerciseKind) -> String {
        switch (id, kind) {
        case (.speed, .keyDrill): return String(localized: "Finger warm-up")
        case (.boost, .keyDrill): return String(localized: "Difficult-key warm-up")
        case (.reading, .sentenceDrill): return String(localized: "Passage 1")
        case (.reading, .paragraphDrill): return String(localized: "Passage 2")
        case (.reading, .exam): return String(localized: "Passage 3: level check")
        case (.boost, .wordDrill): return String(localized: "Common words")
        case (.speed, .wordDrill): return String(localized: "Word sprint")
        case (.speed, .exam): return String(localized: "Speed check")
        case (.numpad, .wordDrill): return String(localized: "Number drill")
        case (.symbols, .wordDrill): return String(localized: "Figures and symbols")
        default: return kind.title
        }
    }

    public func objective(for kind: ExerciseKind) -> String {
        switch (id, kind) {
        case (.speed, .keyDrill): return String(localized: "Loosen up the fingers this lesson works on.")
        case (.boost, .keyDrill): return String(localized: "Each of your difficult keys, then common words that use it.")
        case (.reading, .sentenceDrill), (.reading, .paragraphDrill): return String(localized: "Read a short passage and type it at a steady, comfortable pace.")
        case (.reading, .exam): return String(localized: "The level's last passage, at its speed and accuracy.")
        case (.boost, .wordDrill): return String(localized: "The lesson's words, more often those with your difficult keys.")
        case (.boost, .sentenceDrill): return String(localized: "Everyday sentences built mostly from common words.")
        case (.boost, .exam): return String(localized: "Common-word sentences at this lesson's speed.")
        case (.speed, .wordDrill): return String(localized: "Type each word as one quick movement, not letter by letter.")
        case (.speed, .sentenceDrill): return String(localized: "Hold your speed from the start of a line to its end.")
        case (.speed, .paragraphDrill): return String(localized: "Keep an even rhythm through longer text.")
        case (.speed, .exam): return String(localized: "Reach this lesson's speed with good accuracy.")
        case (.numpad, .keyIntro): return String(localized: "Find each new keypad key by feel, starting from 4 5 6.")
        case (.numpad, .keyDrill): return String(localized: "Short groups of the new keys, each ended with Enter.")
        case (.numpad, .wordDrill): return String(localized: "Enter figures one per line, as in a spreadsheet column.")
        case (.numpad, .exam): return String(localized: "Show you can enter these figures accurately.")
        case (.symbols, .wordDrill): return String(localized: "Short figures and words with the new keys.")
        case (.symbols, .sentenceDrill): return String(localized: "The new keys inside everyday sentences.")
        default: return kind.objective
        }
    }

    /// Net speed needed to pass a lesson check.
    public func requiredSpeed(lesson index: Int) -> Double {
        switch id {
        case .touch: return Curriculum.requiredSpeed(lesson: index)
        case .junior: return JuniorCourse.requiredSpeed(lesson: index)
        case .speed: return SpeedCourse.requiredSpeed[min(index, SpeedCourse.requiredSpeed.count - 1)]
        case .numpad: return NumpadCourse.requiredSpeed[min(index, NumpadCourse.requiredSpeed.count - 1)]
        case .symbols: return SymbolsCourse.requiredSpeed[min(index, SymbolsCourse.requiredSpeed.count - 1)]
        case .accents: return AccentsCourse.requiredSpeed[min(index, AccentsCourse.requiredSpeed.count - 1)]
        case .boost: return BoostCourse.requiredSpeed[min(index, BoostCourse.requiredSpeed.count - 1)]
        case .reading: return ReadingCourse.requiredSpeed[min(index, ReadingCourse.requiredSpeed.count - 1)]
        }
    }

    /// Accuracy a lesson check needs, given the goal chosen in Settings. The junior course caps it.
    public func requiredAccuracy(goal: Double) -> Double {
        id == .junior ? min(goal, JuniorCourse.maxRequiredAccuracy) : goal
    }

    /// A lesson check's rules for a goal level; nil with "No goals". Speeds are rounded to whole words per minute.
    public func checkRules(lesson index: Int, goal: GoalLevel) -> (accuracy: Double, speed: Double)? {
        guard goal.hasGoals else { return nil }
        return (requiredAccuracy(goal: goal.accuracy), (requiredSpeed(lesson: index) * goal.speedFactor).rounded())
    }

    /// Characters for a lesson's game round (junior course); empty for courses without games.
    public func gameCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        id == .junior ? JuniorCourse.gameCharacters(lesson: index, layout: layout) : []
    }

    /// The characters a lesson introduces (touch and number pad) or focuses on (speed).
    public func newCharacters(lesson index: Int, layout: KeyboardLayoutMap, language: TypingLanguage = .english) -> [Character] {
        switch id {
        case .accents: return AccentsCourse.newCharacters(lesson: index, layout: layout, language: language)
        case .boost, .reading: return []
        case .touch, .junior: return Curriculum.newCharacters(lesson: index, layout: layout)
        case .speed: return SpeedCourse.focusCharacters(lesson: index, layout: layout)
        case .numpad: return NumpadCourse.newCharacters(lesson: index, layout: layout)
        case .symbols: return SymbolsCourse.newCharacters(lesson: index, layout: layout)
        }
    }

    /// Drill text. `length` scales drills (1 = standard); lesson checks are never scaled.
    public func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap,
                     seed: UInt64 = UInt64.random(in: 0...UInt64.max), length: Double = 1,
                     language: TypingLanguage = .english, weakKeys: [Character] = []) -> String {
        switch id {
        case .touch: return Curriculum.text(for: kind, lesson: index, layout: layout, seed: seed, length: length, language: language)
        case .junior: return JuniorCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length, language: language)
        case .speed: return SpeedCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length, language: language)
        case .numpad: return NumpadCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length)
        case .symbols: return SymbolsCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length, language: language)
        case .accents: return AccentsCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length, language: language)
        case .reading: return ReadingCourse.text(for: kind, lesson: index, language: language)
        case .boost: return BoostCourse.text(for: kind, lesson: index, layout: layout, seed: seed, length: length,
                                             language: language, weakKeys: weakKeys)
        }
    }

    /// Where an exercise comes next: the following exercise, or the first of the next lesson.
    public func exercise(after kind: ExerciseKind, lesson: Int) -> (lesson: Int, kind: ExerciseKind)? {
        guard let i = exercises.firstIndex(of: kind) else { return nil }
        if i + 1 < exercises.count { return (lesson, exercises[i + 1]) }
        if lesson + 1 < lessons.count { return (lesson + 1, exercises[0]) }
        return nil
    }
}

// MARK: - Speed Building

/// Drills that build speed once every key is known. Each of the first four lessons concentrates on
/// one pair of fingers by choosing words rich in their keys; then come the most common words and
/// flowing text with capitals and punctuation.
public enum SpeedCourse {
    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Index fingers"), summary: String(localized: "Words packed with index-finger keys, the busiest keys on the keyboard."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false, focusFingers: [.index]),
        LessonPlan(id: 1, title: String(localized: "Middle fingers"), summary: String(localized: "Words that lean on the middle fingers, up and down their columns."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false, focusFingers: [.middle]),
        LessonPlan(id: 2, title: String(localized: "Ring fingers"), summary: String(localized: "Ring fingers are often the weakest. These words give them extra work."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false, focusFingers: [.ring]),
        LessonPlan(id: 3, title: String(localized: "Little fingers"), summary: String(localized: "The far edges of the keyboard, with the little fingers."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false, focusFingers: [.pinky]),
        LessonPlan(id: 4, title: String(localized: "The most common words"), summary: String(localized: "A hundred words make up about half of everyday writing. Make them automatic."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 5, title: String(localized: "Flowing text"), summary: String(localized: "Capitals and punctuation at full speed, without breaking your rhythm."),
                   newKeyCodes: [], addsCapitals: true, addsShiftedSymbols: false),
    ]

    public static let exercises: [ExerciseKind] = [.keyDrill, .wordDrill, .sentenceDrill, .paragraphDrill, .exam]

    static let requiredSpeed: [Double] = [20, 20, 22, 22, 26, 24]

    /// The last touch-course lesson a speed learner is expected to know: letters, capitals, punctuation.
    static let assumedTouchLesson = 9

    /// Letters typed by the lesson's focus fingers; capitals and punctuation for "Flowing text".
    static func focusCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        let plan = lessons[index]
        if plan.addsCapitals {
            let caps = letters(layout).map { $0.uppercased() }.filter { $0.count == 1 }.compactMap(\.first).filter(\.isUppercase)
            let marks: [Character] = [",", "."].filter { layout.location(of: $0) != nil }
            return caps + marks
        }
        guard !plan.focusFingers.isEmpty else { return [] }
        let kinds = Set(plan.focusFingers)
        return PhysicalKeyboard.ansiRows.flatMap { $0 }.compactMap { key -> Character? in
            guard key.role == .character, kinds.contains(key.finger.kind), let code = key.keyCode,
                  let c = layout.character(code: code, shifted: false), c.isLetter else { return nil }
            return c
        }
    }

    /// Lower-case letters the layout types without Shift.
    static func letters(_ layout: KeyboardLayoutMap) -> [Character] {
        Curriculum.knownCharacters(through: 8, layout: layout).filter { $0.isLetter && !$0.isUppercase }.sorted()
    }

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double,
                     language: TypingLanguage = .english) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let plan = lessons[index]
        let focus = focusCharacters(lesson: index, layout: layout)
        // Speed learners know every key, so accented letters the layout can type count as letters.
        let extra = language.extraLetters.filter(layout.canTypeKeys)
        let letterSet = Set(letters(layout)).union(extra.filter { !$0.isUppercase })
        let known = Curriculum.knownCharacters(through: assumedTouchLesson, layout: layout).union(extra)
            .union(language.composedCharacters(on: layout))
        switch kind {
        case .keyIntro:
            return ""
        case .keyDrill:
            let lineCount = scaled(5, minimum: 3)
            if plan.addsCapitals { return capitalsWarmUp(letters: letterSet, lines: lineCount, rng: &rng, language: language) }
            if focus.isEmpty { return commonWordWarmUp(letters: letterSet, lines: lineCount, rng: &rng, language: language) }
            return fingerWarmUp(focus: focus, layout: layout, lines: lineCount, rng: &rng)
        case .wordDrill:
            var words = sprintWords(plan: plan, focus: focus, letters: letterSet, count: scaled(36, minimum: 18), rng: &rng,
                                    language: language)
            if plan.addsCapitals { words = punctuate(words, rng: &rng) }
            return Curriculum.lines(of: words, perLine: 6)
        case .sentenceDrill:
            return sentences(focus: focus, known: known, count: scaled(5, minimum: 3), rng: &rng, language: language)
                .joined(separator: "\n")
        case .paragraphDrill:
            return sentences(focus: focus, known: known, count: scaled(7, minimum: 4), rng: &rng, language: language)
                .joined(separator: " ")
        case .exam:
            return sentences(focus: focus, known: known, count: 6, rng: &rng, language: language).joined(separator: " ")
        case .game:
            return ""
        }
    }

    /// Words from the word bank (or the common-word list), favouring those dense in focus letters.
    static func sprintWords(plan: LessonPlan, focus: [Character], letters: Set<Character>, count: Int,
                            rng: inout SeededRandom, language: TypingLanguage = .english) -> [String] {
        let typeable: (String) -> Bool = { $0.count >= 2 && $0.typingUnits.allSatisfy { letters.contains($0) } }
        var pool: [String]
        if plan.focusFingers.isEmpty {
            pool = language.commonWords.filter { $0.typingUnits.allSatisfy { letters.contains($0) } }
        } else {
            let focusSet = Set(focus)
            let scored = language.words.filter(typeable).map { word -> (String, Double) in
                (word, Double(word.filter { focusSet.contains($0) }.count) / Double(word.count))
            }
            pool = scored.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
                .prefix(max(40, scored.count / 4)).map(\.0)
        }
        if pool.isEmpty { pool = language.words.filter(typeable) }
        guard !pool.isEmpty else { return [] }
        return (0..<count).map { _ in pool[rng.int(pool.count)] }
    }

    /// Capitalises some words and ends some with a comma or full stop.
    static func punctuate(_ words: [String], rng: inout SeededRandom) -> [String] {
        var capitalNext = true
        return words.map { word in
            var w = capitalNext ? word.prefix(1).uppercased() + word.dropFirst() : word
            capitalNext = false
            let r = rng.double()
            if r < 0.14 { w += "."; capitalNext = true } else if r < 0.28 { w += "," }
            return w
        }
    }

    /// Short groups of the focus letters, anchored by home-row letters: "frf jyj ftgf".
    static func fingerWarmUp(focus: [Character], layout: KeyboardLayoutMap, lines lineCount: Int,
                             rng: inout SeededRandom) -> String {
        let home = Curriculum.lessons[0].newKeyCodes.compactMap { layout.character(code: $0, shifted: false) }.filter(\.isLetter)
        return (0..<lineCount).map { _ in
            (0..<7).map { _ -> String in
                let length = 3 + rng.int(3)
                return String((0..<length).map { _ in
                    rng.double() < 0.8 || home.isEmpty ? focus[rng.int(focus.count)] : home[rng.int(home.count)]
                })
            }.joined(separator: " ")
        }.joined(separator: "\n")
    }

    /// Capitalised common words, some ending in a comma or full stop: "The, And. When".
    static func capitalsWarmUp(letters: Set<Character>, lines lineCount: Int, rng: inout SeededRandom,
                               language: TypingLanguage = .english) -> String {
        let words = language.commonWords.filter { $0.count >= 2 && $0.typingUnits.allSatisfy { letters.contains($0) } }
        guard !words.isEmpty else { return "" }
        return (0..<lineCount).map { _ in
            (0..<7).map { _ -> String in
                let w = words[rng.int(min(words.count, 80))]
                let r = rng.double()
                return w.prefix(1).uppercased() + w.dropFirst() + (r < 0.3 ? "," : r < 0.6 ? "." : "")
            }.joined(separator: " ")
        }.joined(separator: "\n")
    }

    /// Short common words repeated in threes: "the the the and and and".
    static func commonWordWarmUp(letters: Set<Character>, lines lineCount: Int, rng: inout SeededRandom,
                                 language: TypingLanguage = .english) -> String {
        let short = language.commonWords.filter { $0.count <= 4 && $0.typingUnits.allSatisfy { letters.contains($0) } }
        guard !short.isEmpty else { return "" }
        return (0..<lineCount).map { _ in
            (0..<3).map { _ -> String in
                let w = short[rng.int(min(short.count, 40))]
                return [w, w, w].joined(separator: " ")
            }.joined(separator: " ")
        }.joined(separator: "\n")
    }

    /// Sentences typeable with `known`, preferring those richest in the focus letters.
    static func sentences(focus: [Character], known: Set<Character>, count: Int, rng: inout SeededRandom,
                          language: TypingLanguage = .english) -> [String] {
        let fits = language.sentences.filter { $0.typingUnits.allSatisfy { known.contains($0) } }
        guard !fits.isEmpty else { return [] }
        guard !focus.isEmpty else { return rng.sample(fits, count: count) }
        let focusSet = Set(focus)
        let ranked = fits.sorted { a, b in
            let da = Double(a.filter { focusSet.contains($0) }.count) / Double(a.count)
            let db = Double(b.filter { focusSet.contains($0) }.count) / Double(b.count)
            return da != db ? da > db : a < b
        }
        return rng.sample(Array(ranked.prefix(max(count * 3, 12))), count: count)
    }
}

// MARK: - Number pad

/// The ten-key keypad course. Every item ends with Enter, as when entering a column of figures,
/// so the hand never leaves the keypad for the space bar.
public enum NumpadCourse {
    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Home keys: 4 5 6"), summary: String(localized: "Index, middle and ring fingers rest on 4, 5 and 6; feel the bump on 5. The little finger presses Enter."),
                   newKeyCodes: [86, 87, 88], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "Zero and the decimal key"), summary: String(localized: "The thumb presses 0; the ring finger drops to the decimal key."),
                   newKeyCodes: [82, 65], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 2, title: String(localized: "Top row: 7 8 9"), summary: String(localized: "Reach up one row from the home keys and come straight back."),
                   newKeyCodes: [89, 91, 92], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 3, title: String(localized: "Bottom row: 1 2 3"), summary: String(localized: "Reach down one row. Now every digit is under your fingers."),
                   newKeyCodes: [83, 84, 85], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 4, title: String(localized: "Operators"), summary: String(localized: "Divide, multiply, minus and plus, for quick sums and formulas."),
                   newKeyCodes: [75, 67, 78, 69], addsCapitals: false, addsShiftedSymbols: false),
    ]

    public static let exercises: [ExerciseKind] = [.keyIntro, .keyDrill, .wordDrill, .exam]

    static let requiredSpeed: [Double] = [10, 10, 12, 12, 12]

    static func newCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        lessons[index].newKeyCodes.compactMap { layout.keypadCharacter(code: $0) }
    }

    static func known(through index: Int, layout: KeyboardLayoutMap) -> [Character] {
        (0...index).flatMap { newCharacters(lesson: $0, layout: layout) }
    }

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let new = newCharacters(lesson: index, layout: layout)
        let known = known(through: index, layout: layout)
        let digits = known.filter(\.isNumber)
        let decimal = layout.keypadCharacter(code: 65).flatMap { known.contains($0) ? $0 : nil }
        let operators = known.filter { !$0.isNumber && $0 != decimal }
        var items: [String]
        switch kind {
        case .keyIntro:
            items = []
            for c in new {
                let anchor = homeAnchor(for: c, layout: layout)
                let s = String(c)
                if c.isNumber {
                    items += [s, s + s, s + s + s]
                    if let anchor, anchor != c { items += [String(anchor) + s, s + String(anchor), String(anchor) + s + String(anchor)] }
                } else {
                    // The decimal point and operators sit between digits, as they do in real figures.
                    let a = String(anchor.flatMap { $0.isNumber ? $0 : nil } ?? digits[digits.count / 2])
                    items += [a + s + a, a + a + s + a, a + s + a + a]
                }
            }
        case .keyDrill:
            items = (0..<scaled(24, minimum: 12)).map { _ in
                let length = 2 + rng.int(3)
                var item: [Character] = []
                for i in 0..<length {
                    var c = rng.double() < 0.6 ? new[rng.int(new.count)] : digits[rng.int(digits.count)]
                    // At most one operator or decimal point per item, and only between digits.
                    if !c.isNumber && (i == 0 || i == length - 1 || item.contains { !$0.isNumber }) {
                        let newDigits = new.filter(\.isNumber)
                        c = newDigits.isEmpty ? digits[rng.int(digits.count)] : newDigits[rng.int(newDigits.count)]
                    }
                    item.append(c)
                }
                return String(item)
            }
        case .wordDrill:
            items = (0..<scaled(20, minimum: 10)).map { _ in figure(digits: digits, decimal: decimal, operators: operators, focus: new, rng: &rng) }
        case .exam:
            items = (0..<16).map { _ in figure(digits: digits, decimal: decimal, operators: operators, focus: new, rng: &rng) }
        case .sentenceDrill, .paragraphDrill:
            items = (0..<scaled(20, minimum: 10)).map { _ in figure(digits: digits, decimal: decimal, operators: operators, focus: new, rng: &rng) }
        case .game:
            items = []
        }
        return items.joined(separator: "\n")
    }

    /// A realistic entry: a whole number, an amount with two decimals, or a short sum.
    static func figure(digits: [Character], decimal: Character?, operators: [Character], focus: [Character],
                       rng: inout SeededRandom) -> String {
        let focusDigits = focus.filter(\.isNumber)
        func number(_ length: Int) -> String {
            String((0..<length).map { i -> Character in
                let pool = !focusDigits.isEmpty && rng.double() < 0.5 ? focusDigits : digits
                var c = pool[rng.int(pool.count)]
                // Avoid leading zeros in whole numbers, when there is another digit to use.
                if i == 0 && c == "0", let other = digits.first(where: { $0 != "0" }) { c = other }
                return c
            })
        }
        let r = rng.double()
        if !operators.isEmpty && r < 0.35 {
            let op = (focus.filter { operators.contains($0) }.isEmpty ? operators : focus.filter { operators.contains($0) })
            return number(1 + rng.int(3)) + String(op[rng.int(op.count)]) + number(1 + rng.int(3))
        }
        if let decimal, r < 0.7 {
            return number(1 + rng.int(3)) + String(decimal) + number(2)
        }
        return number(2 + rng.int(4))
    }

    /// The home key (4, 5 or 6) of the finger that types `character`, used as an anchor in intros.
    static func homeAnchor(for character: Character, layout: KeyboardLayoutMap) -> Character? {
        guard let code = layout.keypadCode(of: character), let key = NumericKeypad.key(forCode: code),
              let home = NumericKeypad.keys.first(where: { $0.isHome && $0.finger == key.finger }) else { return nil }
        return layout.keypadCharacter(code: home.keyCode)
    }
}

// MARK: - Common words

/// Very frequent English words, most frequent first (a general-knowledge list, not from any product).
public enum CommonWords {
    public static let english: [String] = """
    the of and to a in is it you that he was for on are with as his they be at one have this from or had by \
    not word but what some we can out other were all there when up use your how said an each she which do \
    their time if will way about many then them write would like so these her long make thing see him two \
    has look more day could go come did number sound no most people my over know water than call first who \
    may down side been now find any new work part take get place made live where after back little only \
    round man year came show every good me give our under name very through just form sentence great think \
    say help low line differ turn cause much mean before move right boy old too same tell does set three \
    want air well also play small end put home read hand port large spell add even land here must big high \
    such follow act why ask men change went light kind off need house picture try us again animal point \
    mother world near build self earth father head stand own page should country found answer school grow \
    study still learn plant cover food sun four between state keep eye never last let thought city tree \
    cross farm hard start might story saw far sea draw left late run while press close night real life few
    """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
}
