import Foundation

/// A short course for people who can already type: the 200 most common words in two lessons, with the
/// drills leaning on the learner's difficult keys (from their key statistics) when they have any.
public enum BoostCourse {
    public static let title = String(localized: "Quick Typing Boost")

    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "The top 100 words"),
                   summary: String(localized: "A hundred words make up about half of everyday text. Type them without thinking, with extra work on your difficult keys."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "The next 100 words"),
                   summary: String(localized: "The next hundred most common words, in words and sentences, again leaning on your difficult keys."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
    ]

    public static let exercises: [ExerciseKind] = [.keyDrill, .wordDrill, .sentenceDrill, .exam]

    static let requiredSpeed: [Double] = [22, 24]

    /// Words per lesson.
    static let wordsPerLesson = 100

    /// The lesson's slice of the language's most common words.
    public static func words(lesson index: Int, language: TypingLanguage) -> [String] {
        let all = language.commonWords
        let start = min(all.count, index * wordsPerLesson)
        return Array(all[start..<min(all.count, start + wordsPerLesson)])
    }

    /// The difficult keys a drill can use: lower-case letters the layout types.
    public static func focus(_ weakKeys: [Character], layout: KeyboardLayoutMap) -> [Character] {
        var seen = Set<Character>()
        return weakKeys.compactMap { key -> Character? in
            let c = Character(key.lowercased())
            guard c.isLetter, layout.canType(c), seen.insert(c).inserted else { return nil }
            return c
        }
    }

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double,
                     language: TypingLanguage, weakKeys: [Character]) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let known = Curriculum.knownCharacters(through: Curriculum.lessons.count - 1, layout: layout)
            .union(language.extraLetters.filter(layout.canTypeKeys))
            .union(language.composedCharacters(on: layout))
        let list = words(lesson: index, language: language).filter { $0.typingUnits.allSatisfy(known.contains) }
        guard !list.isEmpty else { return "" }
        let focus = focus(weakKeys, layout: layout)
        switch kind {
        case .keyDrill:
            return warmUp(list: list, focus: focus, lines: scaled(5, minimum: 3), rng: &rng)
        case .wordDrill:
            let rich = list.filter { $0.contains(where: focus.contains) }
            let words = (0..<scaled(42, minimum: 18)).map { _ -> String in
                let pool = !rich.isEmpty && rng.double() < 0.6 ? rich : list
                return pool[rng.int(pool.count)]
            }
            return Curriculum.lines(of: words, perLine: 7)
        case .sentenceDrill:
            return sentences(lesson: index, focus: focus, known: known, count: scaled(5, minimum: 3), language: language,
                             rng: &rng).joined(separator: "\n")
        case .exam:
            return sentences(lesson: index, focus: [], known: known, count: 6, language: language, rng: &rng)
                .joined(separator: " ")
        case .keyIntro, .paragraphDrill, .game:
            return ""
        }
    }

    /// One line per difficult key: the key on its own, then common words that use it ("g g good right big").
    /// With no difficult keys yet, the lesson's words in order of frequency.
    static func warmUp(list: [String], focus: [Character], lines lineCount: Int, rng: inout SeededRandom) -> String {
        let usable = focus.filter { key in list.contains { $0.contains(key) } }
        guard !usable.isEmpty else {
            let ordered = Array(list.prefix(lineCount * 7))
            return Curriculum.lines(of: ordered, perLine: 7)
        }
        return (0..<lineCount).map { line -> String in
            let key = usable[line % usable.count]
            let withKey = list.filter { $0.contains(key) }
            let picks = (0..<5).map { _ in withKey[rng.int(withKey.count)] }
            return ([String(key), String(key)] + picks).joined(separator: " ")
        }.joined(separator: "\n")
    }

    /// Sentences made mostly of common words, preferring those with the difficult keys.
    static func sentences(lesson index: Int, focus: [Character], known: Set<Character>, count: Int,
                          language: TypingLanguage, rng: inout SeededRandom) -> [String] {
        let common = Set(language.commonWords.prefix((index + 1) * wordsPerLesson).map { $0.lowercased() })
        let fits = language.sentences.filter { $0.typingUnits.allSatisfy(known.contains) }
        guard !fits.isEmpty else { return [] }
        func score(_ sentence: String) -> Double {
            let words = sentence.split(separator: " ").map { String($0.filter(\.isLetter)).lowercased() }
            guard !words.isEmpty else { return 0 }
            let share = Double(words.filter(common.contains).count) / Double(words.count)
            let focusHits = focus.isEmpty ? 0 : Double(sentence.lowercased().filter(focus.contains).count) / Double(sentence.count)
            return share + focusHits
        }
        let scored: [(text: String, score: Double)] = fits.map { ($0, score($0)) }
        let ranked: [String] = scored.sorted { a, b in a.score != b.score ? a.score > b.score : a.text < b.text }
            .map { $0.text }
        return rng.sample(Array(ranked.prefix(max(count * 4, 20))), count: count)
    }
}
