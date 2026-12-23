import Foundation

/// The quick speed test: random common words of the typing language, timed or counted, started by the first key.
public enum SpeedTestKind: String, Codable, CaseIterable, Sendable {
    /// Type for a fixed number of seconds.
    case time
    /// Type a fixed number of words.
    case words

    /// The lengths offered: seconds for a timed test, words for a counted one.
    public var lengths: [Int] { self == .time ? [15, 30, 60, 120] : [10, 25, 50, 100] }
    public var defaultLength: Int { self == .time ? 30 : 25 }
}

/// What a speed test asks for. Each combination (with the typing language) keeps its own personal best.
public struct SpeedTestOptions: Hashable, Codable, Sendable {
    public var kind: SpeedTestKind
    public var length: Int
    /// Capitals at the start of sentences, commas and sentence ends, in the language's own marks.
    public var punctuation: Bool
    /// Numbers, in the language's own digits, about one word in ten.
    public var numbers: Bool

    public init(kind: SpeedTestKind = .time, length: Int? = nil, punctuation: Bool = false, numbers: Bool = false) {
        self.kind = kind
        self.length = length.flatMap { kind.lengths.contains($0) ? $0 : nil } ?? kind.defaultLength
        self.punctuation = punctuation
        self.numbers = numbers
    }

    public var timeLimit: TimeInterval? { kind == .time ? TimeInterval(length) : nil }

    /// Identifies the test for personal bests and history: language, kind, length and extras, e.g. "en time 30 pn".
    public func key(language: String) -> String {
        var key = "\(language) \(kind.rawValue) \(length)"
        let extras = (punctuation ? "p" : "") + (numbers ? "n" : "")
        if !extras.isEmpty { key += " \(extras)" }
        return key
    }

    /// "30 seconds" or "25 words", plus the extras: "30 seconds · punctuation · numbers".
    public var title: String {
        var parts = [kind == .time ? String(localized: "\(length) seconds") : String(localized: "\(length) words")]
        if punctuation { parts.append(String(localized: "punctuation")) }
        if numbers { parts.append(String(localized: "numbers")) }
        return parts.joined(separator: " · ")
    }
}

/// Makes the text of a speed test from a language's most common words.
public enum SpeedTestText {
    /// Words a timed test prepares: enough for 300 WPM, so nobody runs out before the time is up.
    public static func wordCount(for options: SpeedTestOptions) -> Int {
        options.kind == .time ? options.length * 5 + 20 : options.length
    }

    /// Random words from the language's 200 most common, never the same word twice in a row. With punctuation,
    /// the words form sentences of 4–12 words: a capital first letter (in scripts that have them), now and then a
    /// comma, and a sentence end. With numbers, about one word in ten is a number of 1–4 digits.
    public static func make<R: RandomNumberGenerator>(_ options: SpeedTestOptions, language: LanguageContent,
                                                       using rng: inout R) -> String {
        let pool = Array(language.commonWords.filter { !$0.isEmpty && !$0.contains(" ") }.prefix(200))
        let words = pool.isEmpty ? Array(CommonWords.english.prefix(200)) : pool
        let marks = options.punctuation ? Marks(language) : nil
        let digits = options.numbers ? Self.digits(of: language) : []
        let count = wordCount(for: options)
        var out: [String] = []
        var previous = ""
        var sentenceLeft = 0
        var sentenceStart = true
        for i in 0..<count {
            var word: String
            if !digits.isEmpty, Int.random(in: 0..<10, using: &rng) == 0 {
                let length = Int.random(in: 1...4, using: &rng)
                word = String((0..<length).map { k in
                    k == 0 && length > 1 ? digits[Int.random(in: 1...9, using: &rng)] : digits[Int.random(in: 0...9, using: &rng)]
                })
            } else {
                repeat { word = words[Int.random(in: 0..<words.count, using: &rng)] } while word == previous && words.count > 1
                previous = word
            }
            if let marks {
                if sentenceLeft == 0 { sentenceLeft = Int.random(in: 4...12, using: &rng) }
                if sentenceStart, let first = word.first, first.isLetter {
                    word = String(first).uppercased(with: Locale(identifier: language.code)) + word.dropFirst()
                }
                sentenceStart = false
                sentenceLeft -= 1
                let last = i == count - 1
                if sentenceLeft == 0 || last {
                    word += marks.end(Int.random(in: 0..<10, using: &rng))
                    sentenceStart = true
                    sentenceLeft = 0
                } else if let comma = marks.comma, Int.random(in: 0..<7, using: &rng) == 0 {
                    word += String(comma)
                }
            }
            out.append(word)
        }
        return out.joined(separator: " ")
    }

    public static func make(_ options: SpeedTestOptions, language: LanguageContent) -> String {
        var rng = SystemRandomNumberGenerator()
        return make(options, language: language, using: &rng)
    }

    /// Whether the language has sentence marks to add (Thai, for one, writes sentences without them).
    public static func hasPunctuation(_ language: LanguageContent) -> Bool { Marks(language).ends.isEmpty == false }

    /// The digits 0–9 the language's number tests are written in (Arabic-Indic, Devanagari…), or 0–9.
    static func digits(of language: LanguageContent) -> [Character] {
        var byValue: [Int: Character] = [:]
        for test in language.numberTests {
            for c in test.body where c.isNumber {
                if let v = c.wholeNumberValue, (0...9).contains(v), byValue[v] == nil, !c.isASCII { byValue[v] = c }
            }
        }
        let ascii = language.numberTests.contains { $0.body.contains { $0.isASCII && $0.isNumber } }
        if byValue.count == 10, !ascii { return (0...9).map { byValue[$0]! } }
        return Array("0123456789")
    }

    /// The sentence marks a language's own sentences use: the ends (most used first) and the comma.
    struct Marks {
        var ends: [Character] = []
        var comma: Character?

        init(_ language: LanguageContent) {
            var endCounts: [Character: Int] = [:]
            var innerCounts: [Character: Int] = [:]
            for sentence in language.sentences {
                let chars = Array(sentence.trimmingCharacters(in: .whitespaces))
                guard let last = chars.last else { continue }
                if last.isPunctuation { endCounts[last, default: 0] += 1 }
                for (i, c) in chars.enumerated() where i < chars.count - 1 && c.isPunctuation {
                    // A comma-like mark is followed by a space (or, in Chinese and Japanese, by the next word).
                    innerCounts[c, default: 0] += 1
                }
            }
            ends = endCounts.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.map(\.key).filter { !"'’\"”»)".contains($0) }
            let commas: Set<Character> = [",", "،", "，", "、", "፣"]
            comma = innerCounts.filter { commas.contains($0.key) }.max { $0.value < $1.value }?.key
        }

        /// The most used end mark seven times in ten; the others share the rest.
        func end(_ roll: Int) -> String {
            guard let first = ends.first else { return "" }
            if roll < 7 || ends.count == 1 { return String(first) }
            return String(ends[1 + (roll - 7) % (ends.count - 1)])
        }
    }
}

/// One second of a speed test, for the result chart.
public struct SpeedSample: Hashable, Sendable {
    /// Seconds from the first key to the end of this sample (the last may be a part second).
    public var second: Double
    /// Net speed so far: correct characters standing at that moment, 5 per word, per minute of the test so far.
    public var netWPM: Double
    /// Keys pressed in this second alone, 5 per word, per minute.
    public var rawWPM: Double
    /// Wrong keys pressed in this second.
    public var errors: Int
}

/// What happened when, during a speed test: every key (right or wrong) and the correct characters standing after it.
public struct SpeedTrace: Sendable {
    struct Stroke: Sendable { var time: Double; var correct: Bool }
    struct Standing: Sendable { var time: Double; var correct: Int }
    private var strokes: [Stroke] = []
    private var standing: [Standing] = []

    public init() {}

    /// A key typed at `time` seconds after the first key; `correctTotal` is the correct characters standing after it.
    public mutating func key(at time: Double, correct: Bool, correctTotal: Int) {
        strokes.append(Stroke(time: time, correct: correct))
        standing.append(Standing(time: time, correct: correctTotal))
    }

    /// Backspace at `time`: no key counted, but fewer correct characters may stand.
    public mutating func backspace(at time: Double, correctTotal: Int) {
        standing.append(Standing(time: time, correct: correctTotal))
    }

    /// One sample per second of a test that lasted `duration` seconds. A final part second shorter than half a
    /// second is folded into the one before.
    public func samples(duration: Double) -> [SpeedSample] {
        guard duration > 0, !strokes.isEmpty else { return [] }
        var ends: [Double] = []
        var t = 1.0
        while t <= duration - 0.5 { ends.append(t); t += 1 }
        ends.append(duration)
        var out: [SpeedSample] = []
        var start = 0.0
        var s = 0, k = 0
        var correct = 0
        for end in ends {
            var pressed = 0, wrong = 0
            while s < strokes.count, strokes[s].time <= end + 1e-9 {
                pressed += 1
                if !strokes[s].correct { wrong += 1 }
                s += 1
            }
            while k < standing.count, standing[k].time <= end + 1e-9 { correct = standing[k].correct; k += 1 }
            let width = max(end - start, 0.001)
            out.append(SpeedSample(second: end, netWPM: Double(correct) / 5 / (max(end, 0.001) / 60),
                                   rawWPM: Double(pressed) / 5 / (width / 60), errors: wrong))
            start = end
        }
        return out
    }

    /// How even the speed stayed from second to second, 0–100: 100 minus the spread of the per-second raw speeds
    /// as a percentage of their average. Nil under three seconds.
    public static func consistency(_ samples: [SpeedSample]) -> Double? {
        let raw = samples.map(\.rawWPM)
        guard raw.count >= 3 else { return nil }
        let mean = raw.reduce(0, +) / Double(raw.count)
        guard mean > 0 else { return 0 }
        let variance = raw.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(raw.count)
        return max(0, min(100, 100 - sqrt(variance) / mean * 100))
    }
}

/// The characters of a finished speed test.
public struct SpeedCharacters: Hashable, Sendable {
    /// Correct letters standing at the end.
    public var correct: Int
    /// Wrong letters left standing at the end.
    public var wrong: Int
    /// Letters typed where a space was due.
    public var extra: Int
    /// Letters skipped by moving on to the next word with Space.
    public var missed: Int

    public init(_ session: TypingSession) {
        let missed = session.missedCount
        correct = session.correctCount
        wrong = session.position - session.correctCount - missed
        extra = session.extraKeys
        self.missed = missed
    }

    public init(correct: Int, wrong: Int, extra: Int, missed: Int) {
        self.correct = correct
        self.wrong = wrong
        self.extra = extra
        self.missed = missed
    }
}
