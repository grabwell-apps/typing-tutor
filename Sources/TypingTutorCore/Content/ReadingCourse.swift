import Foundation

/// Graded reading passages in six levels, three passages each: the passages grow longer and the writing richer from
/// level to level. The course also offers a public-domain book to type page by page (`Book`).
public enum ReadingCourse {
    public static let title = String(localized: "Reading Course")

    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Short and simple"),
                   summary: String(localized: "Short sentences with everyday words, about 50 words a passage."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "Everyday scenes"),
                   summary: String(localized: "Simple sentences and questions, about 70 words a passage."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 2, title: String(localized: "Longer sentences"),
                   summary: String(localized: "Sentences joined with commas, about 100 words a passage."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 3, title: String(localized: "Speech and numbers"),
                   summary: String(localized: "Quotation marks for speech and a few figures, about 130 words a passage."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 4, title: String(localized: "Richer writing"),
                   summary: String(localized: "A wider vocabulary with semicolons, colons and brackets, about 160 words a passage."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 5, title: String(localized: "Fluent reading"),
                   summary: String(localized: "Descriptive and essay-like passages of about 200 words."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
    ]

    /// Passage 1, passage 2, and the third passage as the level check.
    public static let exercises: [ExerciseKind] = [.sentenceDrill, .paragraphDrill, .exam]

    static let requiredSpeed: [Double] = [18, 20, 22, 24, 26, 28]

    /// The level's three passages in the typing language.
    public static func passages(level index: Int, language: TypingLanguage) -> [ReadingPassage] {
        let levels = language.content.reading
        return levels.indices.contains(index) ? levels[index] : []
    }

    /// Which passage an exercise types.
    public static func passageIndex(for kind: ExerciseKind) -> Int? {
        switch kind {
        case .sentenceDrill: return 0
        case .paragraphDrill: return 1
        case .exam: return 2
        default: return nil
        }
    }

    public static func passage(level index: Int, kind: ExerciseKind, language: TypingLanguage) -> ReadingPassage? {
        let all = passages(level: index, language: language)
        guard let i = passageIndex(for: kind), all.indices.contains(i) else { return nil }
        return all[i]
    }

    /// Passages are fixed texts: the drill length setting doesn't shorten them.
    static func text(for kind: ExerciseKind, lesson index: Int, language: TypingLanguage) -> String {
        passage(level: index, kind: kind, language: language)?.body ?? ""
    }
}
