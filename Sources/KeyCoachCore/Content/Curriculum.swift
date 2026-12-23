import Foundation

public enum ExerciseKind: String, Codable, CaseIterable, Sendable {
    case keyIntro, keyDrill, wordDrill, sentenceDrill, paragraphDrill, exam
    /// A short Bubble Pop round with the lesson's keys (junior course).
    case game

    public var title: String {
        switch self {
        case .keyIntro: return String(localized: "New keys")
        case .keyDrill: return String(localized: "Key drill")
        case .wordDrill: return String(localized: "Word drill")
        case .sentenceDrill: return String(localized: "Sentence drill")
        case .paragraphDrill: return String(localized: "Paragraph drill")
        case .exam: return String(localized: "Lesson check")
        case .game: return String(localized: "Bubble Pop")
        }
    }

    public var objective: String {
        switch self {
        case .keyIntro: return String(localized: "Find each new key without looking down.")
        case .keyDrill: return String(localized: "Build finger memory for the new keys.")
        case .wordDrill: return String(localized: "Use the new keys inside real words.")
        case .sentenceDrill: return String(localized: "Keep a smooth pace across whole lines.")
        case .paragraphDrill: return String(localized: "Keep going through flowing text, line after line.")
        case .exam: return String(localized: "Show you can use this lesson's keys accurately.")
        case .game: return String(localized: "A one-minute round with this lesson's keys.")
        }
    }

    public var symbol: String {
        switch self {
        case .keyIntro: return "hand.point.up.left"
        case .keyDrill: return "square.grid.3x1.below.line.grid.1x2"
        case .wordDrill: return "textformat.abc"
        case .sentenceDrill: return "text.alignleft"
        case .paragraphDrill: return "text.justify.left"
        case .exam: return "checkmark.seal"
        case .game: return "circle.hexagongrid.fill"
        }
    }
}

public struct LessonPlan: Identifiable, Hashable, Sendable {
    public let id: Int
    public let title: String
    public let summary: String
    /// Physical keys introduced in this lesson (macOS key codes).
    public let newKeyCodes: [UInt16]
    public let addsCapitals: Bool
    public let addsShiftedSymbols: Bool
    /// Speed lessons: the fingers whose keys the drills concentrate on. Empty means no finger focus.
    public var focusFingers: [FingerKind] = []
}

/// Identifies one exercise for progress tracking, e.g. "L3.wordDrill" in the touch typing course
/// or "speed.L3.wordDrill" in another course. The touch course keeps its original keys, so older
/// progress files still count.
public struct ExerciseRef: Hashable, Sendable {
    public let course: CourseID
    public let lesson: Int
    public let kind: ExerciseKind
    public init(course: CourseID = .touch, lesson: Int, kind: ExerciseKind) {
        self.course = course
        self.lesson = lesson
        self.kind = kind
    }
    public var key: String {
        let base = "L\(lesson).\(kind.rawValue)"
        return course == .touch ? base : "\(course.rawValue).\(base)"
    }
}

/// The touch-typing course. Lessons are defined by physical key positions, so the same course
/// works on any keyboard layout: drill text is generated from the characters those keys produce.
public enum Curriculum {
    public static let courseTitle = String(localized: "Touch Typing Course")

    public static let lessons: [LessonPlan] = [
        LessonPlan(id: 0, title: String(localized: "Home row"), summary: String(localized: "Rest your fingers on the home row: the anchor for everything else."),
                   newKeyCodes: [0, 1, 2, 3, 38, 40, 37, 41], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 1, title: String(localized: "Middle fingers reach up"), summary: String(localized: "Middle fingers reach one row up and come straight back."),
                   newKeyCodes: [14, 34], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 2, title: String(localized: "Index fingers reach up"), summary: String(localized: "Index fingers take the next two keys above the home row."),
                   newKeyCodes: [15, 32], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 3, title: String(localized: "Index fingers stretch"), summary: String(localized: "Index fingers stretch sideways and up toward the centre."),
                   newKeyCodes: [5, 4, 17, 16], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 4, title: String(localized: "Ring fingers reach up"), summary: String(localized: "Ring fingers reach up while the others stay home."),
                   newKeyCodes: [31, 13], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 5, title: String(localized: "Bottom row: middle and index"), summary: String(localized: "Curl down to the bottom row with middle and index fingers."),
                   newKeyCodes: [8, 46, 43], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 6, title: String(localized: "Bottom row: index stretch"), summary: String(localized: "Index fingers cover the centre of the bottom row."),
                   newKeyCodes: [9, 11, 45], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 7, title: String(localized: "Little fingers reach up"), summary: String(localized: "Little fingers reach up; ring finger takes the full stop."),
                   newKeyCodes: [12, 35, 7, 47], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 8, title: String(localized: "The last letters"), summary: String(localized: "Finish the alphabet and add two punctuation keys."),
                   newKeyCodes: [6, 44, 39], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 9, title: String(localized: "Capital letters"), summary: String(localized: "Hold Shift with the little finger of the other hand."),
                   newKeyCodes: [], addsCapitals: true, addsShiftedSymbols: false),
        LessonPlan(id: 10, title: String(localized: "Numbers, left hand"), summary: String(localized: "Reach up two rows from the home keys to the numbers."),
                   newKeyCodes: [18, 19, 20, 21, 23], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 11, title: String(localized: "Numbers, right hand"), summary: String(localized: "Complete the number row and its neighbours."),
                   newKeyCodes: [22, 26, 28, 25, 29, 27, 24], addsCapitals: false, addsShiftedSymbols: false),
        LessonPlan(id: 12, title: String(localized: "Symbols"), summary: String(localized: "Shifted symbols for everyday writing."),
                   newKeyCodes: [], addsCapitals: false, addsShiftedSymbols: true),
    ]

    public static let exercises: [ExerciseKind] = [.keyIntro, .keyDrill, .wordDrill, .sentenceDrill, .paragraphDrill, .exam]

    // MARK: - Characters

    public static func newCharacters(lesson index: Int, layout: KeyboardLayoutMap) -> [Character] {
        let plan = lessons[index]
        if plan.addsCapitals {
            // Capitals, or on scripts without case the other letters Shift types (Arabic آ, Devanagari ष on the
            // comma key, Thai tone marks).
            let codes = (0..<index).flatMap { keyCodes(lesson: $0, layout: layout) } + shiftLetterCodes
            var seen = Set<Character>()
            // A stray Latin capital on a layout whose letters aren't Latin (Tamil99 types X on Shift-T) isn't taught.
            let latin = layout.hasLatinLetters
            return codes.compactMap { code -> Character? in
                guard let shifted = layout.character(code: code, shifted: true), isTaughtLetter(shifted),
                      latin || !shifted.isASCII,
                      shifted != layout.character(code: code, shifted: false), seen.insert(shifted).inserted else { return nil }
                return shifted
            }
        }
        if plan.addsShiftedSymbols {
            let all = (0..<index).flatMap { keyCodes(lesson: $0, layout: layout) }
            return all.compactMap { layout.character(code: $0, shifted: true) }
                .filter { !$0.isLetter && !$0.isWhitespace && !isMark($0) && !isDigit($0) }
        }
        return keyCodes(lesson: index, layout: layout).compactMap { layout.character(code: $0, shifted: false) }
    }

    /// Keys outside the 26 letter positions that type letters on some layouts: Russian х ъ ё, Arabic ج ة ذ.
    static let extraLetterCodes: [UInt16] = [33, 30, 42, 50, 27, 24]
    /// Punctuation and number keys whose Shift layer types letters on some layouts (Devanagari ष on the comma key,
    /// Thai ู on 6).
    static let shiftLetterCodes: [UInt16] = [41, 39, 43, 47, 44, 33, 30, 42, 50, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24]

    /// A letter, or a mark that ordinary spelling needs; not optional vowel marks or modifier letters.
    static func isTaughtLetter(_ c: Character) -> Bool {
        (c.isLetter && !isMark(c) && c.unicodeScalars.first?.properties.generalCategory != .modifierLetter) || c.isSpelledMark
    }

    /// The keys a lesson teaches on this layout: its own, and in "The last letters" any extra letter keys.
    public static func keyCodes(lesson index: Int, layout: KeyboardLayoutMap) -> [UInt16] {
        let codes = lessons[index].newKeyCodes
        guard index == 8 else { return codes }
        return codes + extraLetterCodes.filter { code in
            guard let c = layout.character(code: code, shifted: false) else { return false }
            return isTaughtLetter(c)
        }
    }

    /// Vowel signs and other combining marks (Arabic harakat), which only make sense on a letter.
    static func isMark(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first else { return false }
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark, .format: return true
        default: return false
        }
    }

    /// A decimal digit in any script: 0–9, Arabic-Indic ٠–٩, Persian and Urdu ۰–۹, Devanagari ०–९…
    public static func isDigit(_ c: Character) -> Bool {
        c.unicodeScalars.count == 1 && c.unicodeScalars.first?.properties.numericType == .decimal
    }

    public static func knownCharacters(through index: Int, layout: KeyboardLayoutMap) -> Set<Character> {
        var known: Set<Character> = [" ", "\n"]
        for i in 0...index {
            known.formUnion(newCharacters(lesson: i, layout: layout))
        }
        return known
    }

    // MARK: - Pass rules

    public static func requiredSpeed(lesson index: Int) -> Double {
        if index >= 10 { return 10 } // numbers and symbols are slower for everyone
        return min(8 + Double(index) * 1.5, 22)
    }

    // MARK: - Text generation

    /// - Parameter length: scales how much text each drill has (1 = standard). The lesson check is never scaled.
    public static func text(for kind: ExerciseKind, lesson index: Int, layout: KeyboardLayoutMap,
                            seed: UInt64 = UInt64.random(in: 0...UInt64.max), length: Double = 1,
                            language: TypingLanguage = .english) -> String {
        func scaled(_ n: Int, minimum: Int) -> Int { max(minimum, Int((Double(n) * length).rounded())) }
        var rng = SeededRandom(seed: seed)
        let newChars = newCharacters(lesson: index, layout: layout)
        let known = knownCharacters(through: index, layout: layout)
        let plan = lessons[index]
        switch kind {
        case .keyIntro:
            let shown = newChars.count > 8 ? rng.sample(newChars, count: 8) : newChars
            return keyIntro(newChars: shown, layout: layout, rng: &rng)
        case .keyDrill:
            return keyDrill(newChars: newChars, known: known, rng: &rng, lines: scaled(5, minimum: 3))
        case .wordDrill:
            let words = drillWords(newChars: newChars, known: known, plan: plan, count: scaled(30, minimum: 12), rng: &rng,
                                   language: language)
            return lines(of: words, perLine: 6)
        case .sentenceDrill:
            return sentences(newChars: newChars, known: known, plan: plan, count: scaled(4, minimum: 3), rng: &rng,
                             language: language).joined(separator: "\n")
        case .paragraphDrill:
            // One flowing paragraph that wraps on its own: no Return needed at line ends.
            return sentences(newChars: newChars, known: known, plan: plan, count: scaled(6, minimum: 4), rng: &rng,
                             language: language).joined(separator: " ")
        case .exam:
            let s = sentences(newChars: newChars, known: known, plan: plan, count: 5, rng: &rng, language: language)
            return s.joined(separator: " ")
        case .game:
            return ""
        }
    }

    static func keyIntro(newChars: [Character], layout: KeyboardLayoutMap, rng: inout SeededRandom) -> String {
        guard !newChars.isEmpty else { return "" }
        var out: [String] = []
        for c in newChars {
            let anchor = homeAnchor(for: c, layout: layout)
            let s = String(c)
            if let anchor, anchor != c {
                let a = String(anchor)
                out.append("\(s) \(s) \(s) \(s)\(s) \(a)\(s) \(s)\(a) \(s) \(s)")
            } else {
                out.append("\(s) \(s) \(s) \(s)\(s) \(s)\(s) \(s) \(s)")
            }
        }
        if newChars.count > 1 {
            var mix: [String] = []
            for _ in 0..<8 { mix.append(String((0..<2).map { _ in newChars[rng.int(newChars.count)] })) }
            out.append(mix.joined(separator: " "))
        }
        return out.joined(separator: "\n")
    }

    /// The home-row key of the finger that types `character`, used as an anchor in intro drills.
    static func homeAnchor(for character: Character, layout: KeyboardLayoutMap) -> Character? {
        guard let loc = layout.location(of: character), let key = PhysicalKeyboard.key(forCode: loc.code) else { return nil }
        guard let home = PhysicalKeyboard.characterKeys.first(where: { $0.isHomeRow && $0.finger == key.finger }),
              let code = home.keyCode else { return nil }
        return layout.character(code: code, shifted: false)
    }

    static func keyDrill(newChars: [Character], known: Set<Character>, rng: inout SeededRandom, lines lineCount: Int = 5) -> String {
        let pool = known.filter { !$0.isWhitespace }.sorted()
        guard !pool.isEmpty else { return "" }
        let focus = newChars.isEmpty ? pool : newChars
        var lines: [String] = []
        for _ in 0..<lineCount {
            var groups: [String] = []
            for _ in 0..<7 {
                let length = 2 + rng.int(3)
                let group = (0..<length).map { _ -> Character in
                    rng.double() < 0.55 ? focus[rng.int(focus.count)] : pool[rng.int(pool.count)]
                }
                groups.append(String(group))
            }
            lines.append(groups.joined(separator: " "))
        }
        return lines.joined(separator: "\n")
    }

    static func usableWords(known: Set<Character>, language: TypingLanguage = .english) -> [String] {
        language.words.filter { word in word.typingUnits.allSatisfy { known.contains($0) } }
    }

    static func drillWords(newChars: [Character], known: Set<Character>, plan: LessonPlan, count: Int,
                           rng: inout SeededRandom, language: TypingLanguage = .english) -> [String] {
        let lowerKnown = known.filter { !$0.isUppercase }
        let usable = usableWords(known: lowerKnown, language: language)
        let newLower = Set(newChars.map { Character($0.lowercased()) })
        let focused = usable.filter { $0.contains(where: { newLower.contains($0) }) }
        var picks: [String] = []
        for _ in 0..<count {
            if !focused.isEmpty && (rng.double() < 0.7 || usable.count == focused.count) {
                picks.append(focused[rng.int(focused.count)])
            } else if !usable.isEmpty {
                picks.append(usable[rng.int(usable.count)])
            } else {
                picks.append(pseudoWord(known: lowerKnown, focus: newChars, rng: &rng))
            }
        }
        if usable.count < 6 {
            // Too few real words with these keys: mix in letter patterns.
            for i in stride(from: 1, to: picks.count, by: 2) {
                picks[i] = pseudoWord(known: lowerKnown, focus: newChars, rng: &rng)
            }
        }
        if plan.addsCapitals {
            picks = picks.enumerated().map { i, w in i % 2 == 0 ? w.prefix(1).uppercased() + w.dropFirst() : w }
        } else if plan.addsShiftedSymbols {
            picks = picks.map { word in
                let symbol = newChars[rng.int(newChars.count)]
                return rng.double() < 0.5 ? "\(symbol)\(word)" : "\(word)\(symbol)"
            }
        } else if newChars.contains(where: \.isNumber) {
            picks = picks.map { word in
                rng.double() < 0.5 ? String((0..<(1 + rng.int(3))).map { _ in newChars[rng.int(newChars.count)] }) : word
            }
        }
        return picks
    }

    static func pseudoWord(known: Set<Character>, focus: [Character], rng: inout SeededRandom) -> String {
        let pool = known.filter(\.isLetter).sorted()
        let f = focus.filter(\.isLetter)
        guard !pool.isEmpty else { return String(focus.prefix(2)) }
        let length = 2 + rng.int(3)
        return String((0..<length).map { i -> Character in
            (i == 0 || rng.double() < 0.4) && !f.isEmpty ? f[rng.int(f.count)] : pool[rng.int(pool.count)]
        })
    }

    static func sentences(newChars: [Character], known: Set<Character>, plan: LessonPlan, count: Int,
                          rng: inout SeededRandom, language: TypingLanguage = .english) -> [String] {
        let fits = language.sentences.filter { s in s.typingUnits.allSatisfy { known.contains($0) } }
        if fits.count >= count {
            let newSet = Set(newChars)
            let focused = fits.filter { $0.contains(where: { newSet.contains($0) }) }
            let source = focused.count >= count ? focused : fits
            return rng.sample(source, count: count)
        }
        // Not enough real sentences for these keys yet: build phrases from drill words.
        return (0..<count).map { _ in
            drillWords(newChars: newChars, known: known, plan: plan, count: 7, rng: &rng, language: language)
                .joined(separator: " ")
        }
    }

    static func lines(of words: [String], perLine: Int) -> String {
        stride(from: 0, to: words.count, by: perLine)
            .map { words[$0..<min($0 + perLine, words.count)].joined(separator: " ") }
            .joined(separator: "\n")
    }

    /// Drill text focused on specific characters, for Custom Review.
    /// `length` scales every part; `theme` picks the word list for the word lines; `crazy` adds silly
    /// sentences built from words with the focus keys.
    public static func reviewText(focus: [Character], layout: KeyboardLayoutMap, wordsToo: Bool, pairs: [String] = [],
                                  length: ReviewLength = .normal, theme: WordTheme = .everyday, crazy: Bool = false,
                                  wordLetters: Set<Character>? = nil, seed: UInt64 = UInt64.random(in: 0...UInt64.max),
                                  language: TypingLanguage = .english) -> String {
        var rng = SeededRandom(seed: seed)
        func scaled(_ n: Int) -> Int { max(1, Int((Double(n) * length.factor).rounded())) }
        guard !focus.isEmpty || !pairs.isEmpty else { return "" }
        if focus.isEmpty { return pairText(pairs, count: scaled(24), rng: &rng, language: language) }
        let homeCodes = lessons[0].newKeyCodes
        let home = homeCodes.compactMap { layout.character(code: $0, shifted: false) }
        let all = layout.caps.values.compactMap { $0.base.count == 1 ? $0.base.first : nil }
        var known = Set(home).union(focus).union([" ", "\n"])
        var lines: [String] = []
        lines += keyDrill(newChars: focus, known: known, rng: &rng, lines: scaled(3)).split(separator: "\n").map(String.init)
        if wordsToo {
            known.formUnion(all)
            let focusLower = Set(focus.map { Character($0.lowercased()) })
            // With `wordLetters`, words may only use those letters (reviewing the keys studied so far).
            let allowed: (String) -> Bool = { word in wordLetters.map { set in word.typingUnits.allSatisfy { set.contains($0) } } ?? true }
            var words = language.themeWords(theme).filter { $0.contains(where: { focusLower.contains($0) }) && allowed($0) }
            // A theme with no words for these keys falls back to everyday words.
            if words.count < 4 { words = language.words.filter { $0.contains(where: { focusLower.contains($0) }) && allowed($0) } }
            if !words.isEmpty {
                var picks: [String] = []
                while picks.count < scaled(24) {
                    let w = words[rng.int(words.count)]
                    if w != picks.last || words.count == 1 { picks.append(w) }
                }
                lines += self.lines(of: picks, perLine: 6).split(separator: "\n").map(String.init)
            }
        }
        // With `wordLetters`, only sentences made of those letters; none when they can't be built yet.
        if crazy {
            lines += CrazySentences.make(focus: focus, count: scaled(3), rng: &rng, language: language,
                                         wordLetters: wordLetters, layout: wordLetters == nil ? nil : layout)
        }
        if !pairs.isEmpty { lines += pairText(pairs, count: scaled(24), rng: &rng, language: language).split(separator: "\n").map(String.init) }
        return lines.joined(separator: "\n")
    }

    /// Practice for letter pairs: each pair repeated, then real words that contain the pairs.
    static func pairText(_ pairs: [String], count: Int = 24, rng: inout SeededRandom,
                         language: TypingLanguage = .english) -> String {
        let pairs = pairs.filter { $0.count == 2 }
        guard !pairs.isEmpty else { return "" }
        var lines: [String] = []
        for chunk in stride(from: 0, to: pairs.count, by: 3).map({ Array(pairs[$0..<min($0 + 3, pairs.count)]) }) {
            lines.append(chunk.flatMap { [$0, $0, $0 + $0] }.joined(separator: " "))
        }
        let words = language.words.filter { w in pairs.contains { w.contains($0) } }
        if !words.isEmpty {
            let picks = (0..<count).map { _ in words[rng.int(words.count)] }
            lines += self.lines(of: picks, perLine: 6).split(separator: "\n").map(String.init)
        }
        return lines.joined(separator: "\n")
    }
}

/// Small deterministic random generator (SplitMix64), so drills can be reproduced in tests.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func int(_ upperBound: Int) -> Int {
        guard upperBound > 0 else { return 0 }
        return Int(next() % UInt64(upperBound))
    }

    public mutating func double() -> Double { Double(next() >> 11) / Double(1 << 53) }

    public mutating func sample<T>(_ items: [T], count: Int) -> [T] {
        var pool = items
        var out: [T] = []
        while out.count < count && !pool.isEmpty { out.append(pool.remove(at: int(pool.count))) }
        return out
    }
}
