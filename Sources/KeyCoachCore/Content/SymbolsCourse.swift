import Foundation

/// A short course for the number row and the symbol keys, for learners who already type letters,
/// capitals and basic punctuation. Every lesson follows the active layout: on layouts where the digits
/// need Shift (French AZERTY, for example) the digits are taught shifted and the symbols unshifted.
public enum SymbolsCourse {
    public static let title = String(localized: "Numbers & Symbols Course")

    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Numbers 1 to 5"), summary: String(localized: "Reach up two rows from the left-hand home keys to the first five numbers."),
                   newKeyCodes: leftNumberCodes, addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "Numbers 6 to 0"), summary: String(localized: "The right hand takes over the rest of the number row."),
                   newKeyCodes: rightNumberCodes, addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 2, title: String(localized: "Times, dates and amounts"), summary: String(localized: "Figures inside real text, with the colon, slash and hyphen."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 3, title: String(localized: "Symbols, left hand"), summary: String(localized: "The other characters on the left half of the number row."),
                   newKeyCodes: leftNumberCodes, addsCapitals: false, addsShiftedSymbols: true),
        LessonPlan(id: 4, title: String(localized: "Symbols, right hand"), summary: String(localized: "The other characters on the right half of the number row."),
                   newKeyCodes: rightNumberCodes + [27, 24], addsCapitals: false, addsShiftedSymbols: true),
        LessonPlan(id: 5, title: String(localized: "Brackets and marks"), summary: String(localized: "The keys at the right edge of the letter rows, and the key beside 1."),
                   newKeyCodes: edgeCodes, addsCapitals: false, addsShiftedSymbols: true),
        LessonPlan(id: 6, title: String(localized: "Symbols in everyday text"), summary: String(localized: "Prices, percentages, addresses and notes: everything together."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: false),
    ]

    public static let exercises: [ExerciseKind] = [.keyIntro, .keyDrill, .wordDrill, .sentenceDrill, .exam]

    static let requiredSpeed: [Double] = [10, 10, 12, 8, 8, 8, 10]

    static let leftNumberCodes: [UInt16] = [18, 19, 20, 21, 23]
    static let rightNumberCodes: [UInt16] = [22, 26, 28, 25, 29]
    /// `[ ] \ ; ' , . /` and the key left of 1. The ISO key beside left Shift is left out: layouts give it
    /// characters (§ ± on U.S.) even on keyboards that don't have the key.
    static let edgeCodes: [UInt16] = [33, 30, 42, 41, 39, 43, 47, 44, 50]

    /// Lesson 2's marks, where the layout has them.
    static let textMarks: [Character] = [":", "/", "-"]

    // MARK: - Characters

    static func isDigit(_ c: Character) -> Bool { Curriculum.isDigit(c) }

    /// The digit each key types, shifted or not.
    static func digits(on codes: [UInt16], layout: KeyboardLayoutMap) -> [Character] {
        codes.compactMap { code in
            [false, true].lazy.compactMap { layout.character(code: code, shifted: $0) }.first(where: isDigit)
        }
    }

    /// The non-digit, non-letter characters on these keys, in both Shift states.
    static func symbols(on codes: [UInt16], layout: KeyboardLayoutMap) -> [Character] {
        codes.flatMap { code in
            [false, true].compactMap { layout.character(code: code, shifted: $0) }
        }.filter { !$0.isLetter && !isDigit($0) && !$0.isWhitespace && !Curriculum.isMark($0) }
    }

    /// Letters, capitals, space, full stop and comma: what the course assumes.
    static func baseCharacters(_ layout: KeyboardLayoutMap) -> Set<Character> {
        Curriculum.knownCharacters(through: 9, layout: layout).union([" ", "\n"])
    }

    public static func newCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        var seen = Set<Character>(baseCharacters(layout))
        var result: [Character] = []
        for i in 0...index {
            let plan = lessons[i]
            let chars: [Character]
            switch i {
            case 0, 1: chars = digits(on: plan.newKeyCodes, layout: layout)
            case 2: chars = textMarks.filter { layout.location(of: $0) != nil }
            default: chars = plan.addsShiftedSymbols ? symbols(on: plan.newKeyCodes, layout: layout) : []
            }
            let fresh = chars.filter { seen.insert($0).inserted }
            if i == index { result = fresh }
        }
        return result
    }

    public static func knownCharacters(through index: Int, layout: KeyboardLayoutMap) -> Set<Character> {
        var known = baseCharacters(layout)
        for i in 0...index { known.formUnion(newCharacters(lesson: i, layout: layout)) }
        return known
    }

    // MARK: - Text

    static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap, seed: UInt64, length: Double,
                     language: TypingLanguage = .english) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        // The course comes after the letters, so a language's accented letters count as known.
        let known = knownCharacters(through: index, layout: layout)
            .union(language.extraLetters.filter(layout.canTypeKeys)).union(language.composedCharacters(on: layout))
        var focus = newCharacters(lesson: index, layout: layout)
        // The review lessons practise everything the course has taught so far.
        if focus.isEmpty { focus = (0..<index).flatMap { newCharacters(lesson: $0, layout: layout) } }
        switch kind {
        case .keyIntro:
            let shown = focus.count > 8 ? rng.sample(focus, count: 8) : focus
            return Curriculum.keyIntro(newChars: shown, layout: layout, rng: &rng)
        case .keyDrill:
            return Curriculum.keyDrill(newChars: focus, known: known.filter { !$0.isLetter || "fjdk".contains($0) },
                                       rng: &rng, lines: scaled(5, minimum: 3))
        case .wordDrill:
            let tokens = (0..<scaled(30, minimum: 12)).map { _ in token(focus: focus, known: known, rng: &rng, language: language) }
            return Curriculum.lines(of: tokens, perLine: 6)
        case .sentenceDrill:
            return sentences(focus: focus, known: known, count: scaled(4, minimum: 3), rng: &rng, language: language)
                .joined(separator: "\n")
        case .paragraphDrill:
            return sentences(focus: focus, known: known, count: scaled(6, minimum: 4), rng: &rng, language: language)
                .joined(separator: " ")
        case .exam:
            return sentences(focus: focus, known: known, count: 5, rng: &rng, language: language).joined(separator: " ")
        case .game:
            return ""
        }
    }

    /// A number made only of known digits, `length` digits long, not starting with 0. Single digits
    /// avoid 0 and 1 when they can, so "1 games" doesn't happen.
    static func number(digits: [Character], length: Int, rng: inout SeededRandom) -> String {
        guard !digits.isEmpty else { return "" }
        let plural = digits.filter { ($0.wholeNumberValue ?? 0) > 1 }
        if length == 1, !plural.isEmpty { return String(plural[rng.int(plural.count)]) }
        let nonZero = digits.filter { $0.wholeNumberValue != 0 }
        var s = String(nonZero.isEmpty ? digits[rng.int(digits.count)] : nonZero[rng.int(nonZero.count)])
        while s.count < length { s.append(digits[rng.int(digits.count)]) }
        return s
    }

    /// A clock time such as "7:45".
    static func time(_ rng: inout SeededRandom) -> String {
        let minutes = ["00", "05", "10", "15", "20", "25", "30", "40", "45", "50"]
        return "\(1 + rng.int(12)):\(minutes[rng.int(minutes.count)])"
    }

    /// A date such as "14/6/2027" (day, month, year).
    static func date(_ rng: inout SeededRandom) -> String {
        "\(1 + rng.int(28))/\(1 + rng.int(12))/\(2024 + rng.int(6))"
    }

    /// True when all ten digits of one script are known.
    static func knowsAllDigits(_ known: Set<Character>) -> Bool {
        Set(known.filter(isDigit).compactMap(\.wholeNumberValue)).count == 10
    }

    /// Writes a time or date in the digits the layout types (٧:٤٥ on Arabic, 7:45 elsewhere).
    static func inLayoutDigits(_ text: String, known: Set<Character>) -> String {
        var byValue: [Int: Character] = [:]
        for c in known where isDigit(c) {
            if let v = c.wholeNumberValue, byValue[v] == nil || c.isASCII { byValue[v] = c }
        }
        return String(text.map { c in c.isASCII ? (c.wholeNumberValue.flatMap { byValue[$0] } ?? c) : c })
    }

    static let shortWords = ["box", "car", "page", "room", "item", "line", "step", "seat", "file", "bus", "day", "cup",
                             "note", "plan", "tag", "test", "unit", "game", "key", "list"]

    /// One word-drill item: a figure, or a word with a focus symbol around or inside it.
    static func token(focus: [Character], known: Set<Character>, rng: inout SeededRandom,
                      language: TypingLanguage = .english) -> String {
        let digits = known.filter(isDigit).sorted()
        let words = language.content.symbolWords.isEmpty ? shortWords : language.content.symbolWords
        let word = words[rng.int(words.count)]
        guard let c = focus.randomElement(using: &rng) else { return word }
        if isDigit(c) { return number(digits: focus.filter(isDigit), length: 1 + rng.int(4), rng: &rng) }
        let allKnown = knowsAllDigits(known)
        if c == ":", allKnown { return inLayoutDigits(time(&rng), known: known) }
        if c == "/", allKnown, rng.double() < 0.5 { return inLayoutDigits(date(&rng), known: known) }
        let n = digits.isEmpty ? "" : number(digits: digits, length: 1 + rng.int(3), rng: &rng)
        let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}", "<": ">", "\"": "\"", "'": "'", "«": "»"]
        if let template = language.content.symbolTokens[c],
           let token = languageToken(template, word: word, number: n, known: known) { return token }
        if let close = pairs[c], known.contains(close) { return "\(c)\(word)\(close)" }
        if let open = pairs.first(where: { $0.value == c && $0.key != c })?.key, known.contains(open) { return "\(open)\(word)\(c)" }
        switch c {
        case "$", "£", "€", "#", "@", "~", "§": return n.isEmpty ? "\(c)\(word)" : "\(c)\(n)"
        case "%": return n.isEmpty ? "\(word)\(c)" : "\(n)\(c)"
        case ":", "-", "/", "+", "=", "*", "&", "|", "_", "^", "\\":
            return n.isEmpty ? "\(word)\(c)\(word)" : "\(n)\(c)\(number(digits: digits, length: 1 + rng.int(2), rng: &rng))"
        default: return "\(word)\(c)"
        }
    }

    /// The language's own way of writing a mark ("{n} €", "« {w} »", "R$ {n}"), when every character in the
    /// template is already known and a number is at hand if one is needed.
    static func languageToken(_ template: String, word: String, number n: String, known: Set<Character>) -> String? {
        if template.contains("{n}") && n.isEmpty { return nil }
        let literal = template.replacingOccurrences(of: "{w}", with: "").replacingOccurrences(of: "{n}", with: "")
        guard literal.typingUnits.allSatisfy({ $0 == " " || known.contains($0) }) else { return nil }
        return template.replacingOccurrences(of: "{w}", with: word).replacingOccurrences(of: "{n}", with: n)
    }

    // MARK: - Sentences

    /// Original sentence templates. `¤` is replaced by a number of known digits (`¤¤` by a longer one),
    /// `†` by a clock time and `‡` by a date; those two need every digit.
    static let templates: [String] = [
        // Numbers only.
        "The bus leaves in ¤ minutes from stop ¤.", "Our team scored ¤ goals in ¤ games.",
        "There are ¤¤ pages in the book and ¤ pictures.", "Room ¤ is on floor ¤.",
        "We planted ¤ trees and ¤¤ flowers.", "The recipe needs ¤ eggs and ¤¤ grams of flour.",
        "She ran ¤ laps of the track in ¤¤ seconds.", "The shop sold ¤¤ tickets on the first day.",
        "Read pages ¤ to ¤¤ before the class.", "Set the oven to ¤¤¤ and bake for ¤¤ minutes.",
        // With marks.
        "The film starts at † on Friday.", "We met on ‡ at the station.",
        "Call extension ¤¤¤ before † today.", "The road from Ashby to Bale is ¤¤ miles long, a ¤-hour walk.",
        "Order ¤¤ sets of item ¤¤¤-¤¤ by ‡.", "The meeting runs from † to † in room ¤.",
        // With symbols.
        "Tickets cost $¤¤ each, or $¤¤ for a family.", "Prices went up by ¤% this year.",
        "Send the photos to team@example.com today.", "Smith & Jones open at ¤ every morning.",
        "Press ¤ and then ¤ to listen again.", "The total (with tax) comes to ¤¤ pounds.",
        "Use the tag #summer for your pictures.", "Note: the shop is closed on Sundays.",
        "Add the score * ¤ to get the result.", "Divide the cake into ¤¤ equal parts / pieces.",
        "Check the list [page ¤] before you start.", "Is the answer ¤¤ or ¤¤?", "What a great goal!",
        "Her password hint was \"blue sky\".", "Set width = ¤¤ and height = ¤¤.", "The ratio was ¤:¤, almost even.",
        "Look up the word {table} in the index.", "Write <name> where the form asks for it.",
        "File the notes under work_plan_¤.", "It costs about ~¤¤ pounds a month.", "Choose yes | no | maybe.",
    ]




    /// Sentences that use the focus characters and only known characters, with numbers filled in.
    static func sentences(focus: [Character], known: Set<Character>, count: Int, rng: inout SeededRandom,
                          language: TypingLanguage = .english) -> [String] {
        let templates = language.content.symbolTemplates.isEmpty ? Self.templates : language.content.symbolTemplates
        let digits = known.filter(isDigit).sorted()
        let focusSet = Set(focus)
        func fill(_ template: String) -> String {
            var out = ""
            var run = 0
            func flush() {
                if run > 0 { out += number(digits: digits, length: run, rng: &rng); run = 0 }
            }
            for c in template {
                switch c {
                case "¤": run += 1
                case "†": flush(); out += inLayoutDigits(time(&rng), known: known)
                case "‡": flush(); out += inLayoutDigits(date(&rng), known: known)
                default: flush(); out.append(c)
                }
            }
            flush()
            return out
        }
        let allKnown = knowsAllDigits(known)
        let usable = templates.filter { t in
            (digits.isEmpty ? !t.contains("¤") : true)
                && (allKnown || (!t.contains("†") && !t.contains("‡")))
                && (!t.contains("†") || known.contains(":"))
                && (!t.contains("‡") || known.contains("/"))
                && t.typingUnits.allSatisfy { "¤†‡".contains($0) || known.contains($0) }
                && (t.contains(where: { focusSet.contains($0) })
                    || (focusSet.contains(where: isDigit) && t.contains("¤"))
                    || (focusSet.contains(":") && t.contains("†"))
                    || (focusSet.contains("/") && t.contains("‡")))
        }
        if usable.isEmpty {
            // No template fits this layout: build phrases from drill tokens.
            return (0..<count).map { _ in
                let words = (0..<6).map { _ in token(focus: focus, known: known, rng: &rng, language: language) }
                return words.joined(separator: " ")
            }
        }
        var pool = usable
        var out: [String] = []
        while out.count < count {
            if pool.isEmpty { pool = usable }
            out.append(fill(pool.remove(at: rng.int(pool.count))))
        }
        return out
    }
}
