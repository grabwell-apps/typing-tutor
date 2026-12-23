import Foundation

/// Accented letters and other characters that take an accent key (´ then a = á) or Option, for typing
/// languages that use them. Offered after the letters; the lessons follow the characters the language needs.
public enum AccentsCourse {
    public static let title = String(localized: "Accents Course")

    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Accented vowels"),
                   summary: String(localized: "The most common accented vowels: press the accent key, or hold Option, let go, then the vowel."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "More accents and letters"),
                   summary: String(localized: "The language's other accents and special letters."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 2, title: String(localized: "Accented capitals"),
                   summary: String(localized: "Capitals with an accent, such as É, and any letters still to learn."),
                   newKeyCodes: [], addsCapitals: true, addsShiftedSymbols: false),
        LessonPlan(id: 3, title: String(localized: "Special characters"),
                   summary: String(localized: "The language's own punctuation, and any special letters still to learn."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: true),
        LessonPlan(id: 4, title: String(localized: "Everything together"),
                   summary: String(localized: "Everyday text with every accent, at a steady pace."),
                   newKeyCodes: [], addsCapitals: true, addsShiftedSymbols: true),
    ]

    public static let exercises: [ExerciseKind] = [.keyIntro, .keyDrill, .wordDrill, .sentenceDrill, .exam]

    static let requiredSpeed: [Double] = [12, 12, 13, 14, 16]

    /// Characters each lesson teaches, for each language; only those the layout can type are used.
    static func plan(_ language: TypingLanguage) -> [[Character]] {
        language.content.accentLessons
    }

    public static func newCharacters(lesson index: Int, layout: KeyboardLayoutMap, language: TypingLanguage) -> [Character] {
        let lessonPlan = plan(language)
        guard lessonPlan.indices.contains(index) else { return [] }
        return lessonPlan[index].filter(layout.canTypeKeys)
    }

    /// All letters and marks (the touch course's), plus this course's characters up to `index`.
    static func knownCharacters(through index: Int, layout: KeyboardLayoutMap, language: TypingLanguage) -> Set<Character> {
        var known = Curriculum.knownCharacters(through: Curriculum.lessons.count - 1, layout: layout)
        for i in 0...index { known.formUnion(newCharacters(lesson: i, layout: layout, language: language)) }
        return known
    }

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double,
                     language: TypingLanguage) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let plan = lessons[index]
        let known = knownCharacters(through: index, layout: layout, language: language)
        var focus = newCharacters(lesson: index, layout: layout, language: language)
        if focus.isEmpty { focus = (0..<index).flatMap { newCharacters(lesson: $0, layout: layout, language: language) } }
        switch kind {
        case .keyIntro:
            return Curriculum.keyIntro(newChars: focus, layout: layout, rng: &rng)
        case .keyDrill:
            return keyDrill(focus: focus, layout: layout, lines: scaled(5, minimum: 3), rng: &rng)
        case .wordDrill:
            return Curriculum.lines(of: words(focus: focus, known: known, plan: plan, count: scaled(30, minimum: 12),
                                              language: language, rng: &rng), perLine: 6)
        case .sentenceDrill:
            return sentences(focus: focus, known: known, count: scaled(4, minimum: 3), language: language, rng: &rng)
                .joined(separator: "\n")
        case .paragraphDrill:
            return sentences(focus: focus, known: known, count: scaled(6, minimum: 4), language: language, rng: &rng)
                .joined(separator: " ")
        case .exam:
            return sentences(focus: focus, known: known, count: 5, language: language, rng: &rng).joined(separator: " ")
        case .game:
            return ""
        }
    }

    /// Each accented letter beside its plain letter, so the hand learns the extra key press: "a á a á éé".
    static func keyDrill(focus: [Character], layout: KeyboardLayoutMap, lines lineCount: Int, rng: inout SeededRandom) -> String {
        guard !focus.isEmpty else { return "" }
        return (0..<lineCount).map { _ in
            (0..<7).map { _ -> String in
                let c = focus[rng.int(focus.count)]
                let plain = Character(String(c).folding(options: .diacriticInsensitive, locale: nil))
                switch rng.int(3) {
                case 0: return plain.isLetter && plain != c && layout.canType(plain) ? "\(plain)\(c)" : "\(c)\(c)"
                case 1: return "\(c)\(c)"
                default: return String(c)
                }
            }.joined(separator: " ")
        }.joined(separator: "\n")
    }

    /// Words with the focus characters. Capital focus letters start capitalised words ("Árbol", "École");
    /// ¿ and ¡ wrap short questions and exclamations ("¿hoy?", "¡vamos!"), and « » quote words ("« oui »").
    static func words(focus: [Character], known: Set<Character>, plan: LessonPlan, count: Int,
                      language: TypingLanguage, rng: inout SeededRandom) -> [String] {
        let typeable = language.words.filter { $0.typingUnits.allSatisfy(known.contains) }
        guard !typeable.isEmpty else { return focus.map { String($0) } }
        let lowerFocus = Set(focus.filter { $0.isLetter }.map { Character($0.lowercased()) })
        let rich = typeable.filter { $0.contains(where: lowerFocus.contains) }
        let pool = rich.count >= 6 ? rich : typeable
        let capitals = focus.filter(\.isUppercase)
        let marks = focus.filter { !$0.isLetter }
        return (0..<count).map { i in
            var w = pool[rng.int(pool.count)]
            if !capitals.isEmpty, i % 2 == 0 {
                // A word starting with the lower-case form of an accented capital, written with the capital.
                let starts = typeable.filter { word in capitals.contains { Character($0.lowercased()) == word.first } }
                if !starts.isEmpty { w = starts[rng.int(starts.count)] }
                w = w.prefix(1).uppercased() + w.dropFirst()
            }
            if !marks.isEmpty {
                let open = marks[rng.int(marks.count)]
                switch open {
                case "¿" where known.contains("?"): w = "¿\(w)?"
                case "¡" where known.contains("!"): w = "¡\(w)!"
                // French guillemets take a space inside: « mot ».
                case "«", "»": if known.contains("«") && known.contains("»") { w = "« \(w) »" }
                default: break
                }
            }
            return w
        }
    }

    /// The language's sentences that fit, richest in the focus characters first.
    static func sentences(focus: [Character], known: Set<Character>, count: Int, language: TypingLanguage,
                          rng: inout SeededRandom) -> [String] {
        let fits = language.sentences.filter { $0.typingUnits.allSatisfy(known.contains) }
        guard !fits.isEmpty else { return [] }
        let focusSet = Set(focus)
        let scored: [(text: String, hits: Int)] = fits.map { s in (s, s.filter { focusSet.contains($0) }.count) }
        let ranked: [String] = scored.filter { $0.hits > 0 }
            .sorted { a, b in a.hits != b.hits ? a.hits > b.hits : a.text < b.text }
            .map { $0.text }
        let source = ranked.count >= count ? Array(ranked.prefix(max(count * 4, 16))) : fits
        return rng.sample(source, count: count)
    }
}
