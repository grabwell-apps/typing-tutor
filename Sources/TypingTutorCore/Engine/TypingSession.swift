import Foundation
import Observation

extension String {
    /// The text as the units typing works in: one Unicode code point each. For Latin text written with precomposed
    /// letters this is the same as its characters; in scripts such as Devanagari or Thai one visible letter (कि)
    /// takes several keystrokes, and each is a unit of its own.
    /// In Korean, Vietnamese, Japanese and Chinese the units are the keys of the language's typing scheme.
    public var typingUnits: [Character] { TypingConverter.current.units(self) }

    /// Whether the text starts with `prefix`, counting a letter typed halfway (क of कि) as a match.
    public func typingHasPrefix(_ prefix: String) -> Bool {
        let converter = TypingConverter.current
        return converter.units(self).starts(with: converter.units(prefix))
    }
}

public enum InputEvent: Equatable, Sendable {
    case character(Character)
    case backspace
}

/// One typing exercise: the text to type, what has been typed and the timing of every keystroke.
///
/// Wrong keystrokes advance the cursor and are marked; Backspace fixes them unless it is disabled.
@Observable
public final class TypingSession {
    public let target: [Character]
    /// The text as shown, each piece with the units that type it (one each for most languages).
    public let segments: [TypingSegment]
    /// Where each segment's units start in `target`.
    public let segmentStarts: [Int]
    /// Display lines as ranges into `target`. A line ends after "\n" (Return required) or after a wrap space.
    public let lines: [Range<Int>]
    /// Monospaced columns each line takes on screen.
    public let lineColumns: [Int]
    public let allowBackspace: Bool
    public let timeLimit: TimeInterval?
    /// Speed tests: Space inside a word moves on to the next word, leaving the rest of the word missed, and a
    /// letter typed where a space is due counts as an extra wrong key without moving on. So one slip spoils one
    /// word, not every letter after it.
    public let spaceSkipsWord: Bool
    /// Stands in `typed` for each letter skipped with Space; never equal to a letter of the text.
    public static let missedMark: Character = "\u{FFFF}"

    public private(set) var typed: [Character] = []
    public private(set) var keystrokes = 0
    public private(set) var wrongKeystrokes = 0
    public private(set) var backspaces = 0
    /// Letters typed where a space was due (with `spaceSkipsWord`).
    public private(set) var extraKeys = 0
    public private(set) var startDate: Date?
    public private(set) var endDate: Date?
    public private(set) var keyTimes: [TimeInterval] = []
    public private(set) var keyStats: [String: KeyStat] = [:]
    /// Letter pairs such as "th", keyed in lower case. A pair is counted when its second letter is typed.
    public private(set) var bigramStats: [String: KeyStat] = [:]
    /// Increments on every keystroke so views can flash feedback.
    public private(set) var lastInput: (id: Int, correct: Bool) = (0, true)
    /// When the session was paused; nil while it runs.
    public private(set) var pausedAt: Date?
    /// Seconds spent paused after the first key. Left out of the duration, the time limit, speed and rhythm.
    public private(set) var pausedDuration: TimeInterval = 0

    @ObservationIgnored private var lastKeyDate: Date?

    public init(text: String, wrapWidth: Int = 52, allowBackspace: Bool = true, timeLimit: TimeInterval? = nil,
                spaceSkipsWord: Bool = false, converter: TypingConverter = .current) {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\t", with: " ")
        self.segments = converter.segments(normalized)
        var starts: [Int] = []
        var target: [Character] = []
        for segment in segments {
            starts.append(target.count)
            target += segment.units
        }
        self.segmentStarts = starts
        self.target = target
        (self.lines, self.lineColumns) = Self.wrap(segments, width: wrapWidth)
        self.allowBackspace = allowBackspace
        self.timeLimit = timeLimit
        self.spaceSkipsWord = spaceSkipsWord
    }

    /// Letters skipped with Space (with `spaceSkipsWord`).
    public var missedCount: Int { typed.reduce(0) { $1 == Self.missedMark ? $0 + 1 : $0 } }

    public var position: Int { typed.count }
    public var isStarted: Bool { startDate != nil }
    public var isFinished: Bool { endDate != nil }
    public var isPaused: Bool { pausedAt != nil }
    public var expected: Character? { position < target.count ? target[position] : nil }
    public var progress: Double { target.isEmpty ? 1 : Double(position) / Double(target.count) }

    public var correctCount: Int {
        var n = 0
        for i in 0..<typed.count where typed[i] == target[i] { n += 1 }
        return n
    }

    public func isCorrect(at index: Int) -> Bool? {
        index < typed.count ? typed[index] == target[index] : nil
    }

    /// The segment that contains unit `index`.
    public func segmentIndex(containing index: Int) -> Int {
        var low = 0, high = segmentStarts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if segmentStarts[mid] <= index { low = mid } else { high = mid - 1 }
        }
        return max(0, low)
    }

    public func unitRange(ofSegment i: Int) -> Range<Int> {
        segmentStarts[i]..<(i + 1 < segmentStarts.count ? segmentStarts[i + 1] : target.count)
    }

    /// The segments shown on a line.
    public func segments(onLine line: Range<Int>) -> Range<Int> {
        guard !line.isEmpty else { return 0..<0 }
        return segmentIndex(containing: line.lowerBound)..<(segmentIndex(containing: line.upperBound - 1) + 1)
    }

    /// The keys of the segment being typed, and how many of them are typed, when they differ from the text
    /// shown (pinyin under Chinese, romaji under Japanese). Nil for most languages.
    public var currentReading: (keys: String, typed: Int)? {
        guard position < target.count else { return nil }
        let i = segmentIndex(containing: position)
        guard segments[i].hasReading else { return nil }
        return (String(segments[i].units), position - segmentStarts[i])
    }

    /// The text shown from unit `index` on, for VoiceOver.
    public func displayText(from index: Int, segments count: Int) -> String {
        guard index < target.count else { return "" }
        let first = segmentIndex(containing: index)
        return segments[first..<min(segments.count, first + count)].map(\.display).joined()
    }

    public func lineIndex(containing index: Int) -> Int {
        lines.firstIndex { $0.contains(index) } ?? max(0, lines.count - 1)
    }

    public func handle(_ event: InputEvent, at now: Date = Date()) {
        guard !isFinished, !isPaused else { return }
        switch event {
        case .backspace:
            guard allowBackspace, !typed.isEmpty else { return }
            typed.removeLast()
            backspaces += 1
            // Back from the next word: to where the skipped word was left.
            while typed.last == Self.missedMark { typed.removeLast() }
        case .character(var ch):
            // A key that types several code points (a Devanagari conjunct, or क़ which the text spells क + ़)
            // counts as one press for each, in the same normal form as the text.
            let units = String(ch).precomposedStringWithCanonicalMapping.unicodeScalars
            if units.count > 1 {
                for scalar in units { handle(.character(Character(scalar)), at: now) }
                return
            }
            guard let expected else { return }
            if ch == "\t" { return }
            // A wrapped line visually ends at a space; pressing Return there is a natural move, so accept it.
            if ch == "\n", expected == " ", lines.contains(where: { $0.upperBound - 1 == typed.count }) { ch = " " }
            if spaceSkipsWord, skipOrExtra(ch, expected: expected, at: now) { return }
            if startDate == nil { startDate = now }
            let correct = ch == expected
            keystrokes += 1
            if !correct { wrongKeystrokes += 1 }
            let latency = lastKeyDate.map { min(now.timeIntervalSince($0), MetricsCalculator.pauseCutoff) }
            lastKeyDate = now
            keyTimes.append(now.timeIntervalSince(startDate ?? now) - pausedDuration)
            if expected != " " && expected != "\n" {
                var stat = keyStats[String(expected), default: KeyStat()]
                stat.attempts += 1
                if !correct { stat.misses += 1 }
                if let latency { stat.totalLatency += latency; stat.timedPresses += 1 }
                keyStats[String(expected)] = stat
            }
            let position = typed.count
            if position > 0, expected.isLetter, target[position - 1].isLetter {
                let pair = (String(target[position - 1]) + String(expected)).lowercased()
                var stat = bigramStats[pair, default: KeyStat()]
                stat.attempts += 1
                if !correct { stat.misses += 1 }
                if let latency { stat.totalLatency += latency; stat.timedPresses += 1 }
                bigramStats[pair] = stat
            }
            typed.append(ch)
            lastInput = (lastInput.id + 1, correct)
            if typed.count == target.count { finish(at: now) }
        }
    }

    /// Space inside a word, or a letter where a space is due, when `spaceSkipsWord` is on. Returns true when handled.
    private func skipOrExtra(_ ch: Character, expected: Character, at now: Date) -> Bool {
        let position = typed.count
        if ch == " ", expected != " " {
            let wordStart = target[..<position].lastIndex(of: " ").map { $0 + 1 } ?? 0
            // Space before a word is begun does nothing; the last word has no next word to move to.
            guard position > wordStart, let end = target[position...].firstIndex(of: " ") else { return true }
            countKey(correct: true, at: now)
            typed += Array(repeating: Self.missedMark, count: end - position)
            typed.append(" ")
            lastInput = (lastInput.id + 1, true)
            if typed.count == target.count { finish(at: now) }
            return true
        }
        if ch != " ", ch != "\n", expected == " " {
            countKey(correct: false, at: now)
            extraKeys += 1
            lastInput = (lastInput.id + 1, false)
            return true
        }
        return false
    }

    /// Counts a key that `skipOrExtra` handles: the clock, the key count and its time.
    private func countKey(correct: Bool, at now: Date) {
        if startDate == nil { startDate = now }
        keystrokes += 1
        if !correct { wrongKeystrokes += 1 }
        lastKeyDate = now
        keyTimes.append(now.timeIntervalSince(startDate ?? now) - pausedDuration)
    }

    /// Ends a timed session once its limit passes. Returns true if it finished now.
    @discardableResult
    public func tick(at now: Date = Date()) -> Bool {
        guard let limit = timeLimit, let start = startDate, !isFinished, !isPaused else { return false }
        if elapsed(at: now) >= limit {
            finish(at: start.addingTimeInterval(limit + pausedDuration))
            return true
        }
        return false
    }

    public func finish(at now: Date = Date()) {
        guard endDate == nil else { return }
        if isPaused { resume(at: now) }
        if startDate == nil { startDate = now }
        endDate = now
    }

    /// Stops the clock: keys are ignored and no time passes until `resume`. A pause before the first key
    /// only holds the keys back, since the clock hasn't started.
    public func pause(at now: Date = Date()) {
        guard !isFinished, pausedAt == nil else { return }
        pausedAt = now
    }

    public func resume(at now: Date = Date()) {
        guard let pausedAt else { return }
        self.pausedAt = nil
        guard let start = startDate else { return }
        let paused = max(0, now.timeIntervalSince(max(pausedAt, start)))
        pausedDuration += paused
        // The first key after the pause is timed from the last one before it, as if there had been no break.
        lastKeyDate = lastKeyDate.map { $0.addingTimeInterval(paused) }
    }

    /// Typing time so far, without pauses.
    public func elapsed(at now: Date = Date()) -> TimeInterval {
        guard let start = startDate else { return 0 }
        let end = endDate ?? pausedAt ?? now
        return max(0, end.timeIntervalSince(start) - pausedDuration)
    }

    public func metrics(at now: Date = Date()) -> SessionMetrics {
        MetricsCalculator.compute(correctCharacters: correctCount, completed: typed.count, keystrokes: keystrokes,
                                  wrongKeystrokes: wrongKeystrokes, backspaces: backspaces, keyTimes: keyTimes,
                                  duration: elapsed(at: now))
    }

    /// Keys missed in this session, worst first.
    public func difficultKeys(limit: Int = 6) -> [String] {
        keyStats
            .filter { $0.value.misses > 0 && $0.value.missRate >= 0.1 }
            .sorted { ($0.value.missRate, $0.value.misses) > ($1.value.missRate, $1.value.misses) }
            .prefix(limit)
            .map(\.key)
    }

    /// Lines for plain text (one unit per character), as ranges into it.
    static func wrap(_ text: [Character], width: Int) -> [Range<Int>] {
        wrap(text.map { TypingSegment(display: String($0), units: [$0]) }, width: width).lines
    }

    /// Breaks the text into lines of about `width` columns, at spaces where it can; text without spaces
    /// (Chinese, Japanese, Thai phrases) breaks between letters. Returns unit ranges and their widths.
    static func wrap(_ segments: [TypingSegment], width: Int) -> (lines: [Range<Int>], columns: [Int]) {
        let display = segments.map { $0.display.first ?? " " }
        var starts: [Int] = []
        var unit = 0
        for segment in segments { starts.append(unit); unit += segment.units.count }
        let total = unit
        func unitStart(_ i: Int) -> Int { i < starts.count ? starts[i] : total }
        func cols(_ range: Range<Int>) -> Int { range.reduce(0) { $0 + segments[$1].columns } }

        var lines: [Range<Int>] = []
        var widths: [Int] = []
        var start = 0
        var column = 0
        var lastSpace: Int?
        var i = 0
        while i < segments.count {
            let c = display[i]
            if c == "\n" {
                lines.append(unitStart(start)..<unitStart(i + 1))
                widths.append(cols(start..<i) + 1)
                start = i + 1
                column = 0
                lastSpace = nil
                i += 1
                continue
            }
            if c == " ", isBreakable(display, at: i) { lastSpace = i }
            if column >= width, i > start, lastSpace.map({ $0 >= start }) == true || !display[start..<i].contains(" ") {
                if let space = lastSpace, space >= start {
                    lines.append(unitStart(start)..<unitStart(space + 1))
                    widths.append(cols(start..<space))
                    start = space + 1
                } else {
                    // Text without spaces (Chinese, Japanese): break before this letter, keeping marks with their
                    // letter and closing punctuation with the word before it.
                    var cut = wordBreak(display, from: start, before: i, minimum: width / 2, columns: cols) ?? i
                    while cut > start + 1, startsWithMark(segments[cut]) || endsWithVirama(segments[cut - 1])
                        || "。、，．？！：；）」』》…ー".contains(display[cut]) { cut -= 1 }
                    lines.append(unitStart(start)..<unitStart(cut))
                    widths.append(cols(start..<cut))
                    start = cut
                }
                lastSpace = nil
                // A break at the space being looked at moves past it.
                if start > i { i = start }
                column = cols(start..<i)
                continue
            }
            column += segments[i].columns
            i += 1
        }
        if start < segments.count {
            lines.append(unitStart(start)..<total)
            widths.append(cols(start..<segments.count))
        }
        return (lines, widths)
    }

    /// Thai, Lao, Khmer and Burmese write words without spaces between them; the system's dictionary finds where
    /// one word ends, so a long run breaks between words rather than inside one. Nil for other scripts.
    private static func wordBreak(_ display: [Character], from start: Int, before cut: Int, minimum: Int,
                                  columns: (Range<Int>) -> Int) -> Int? {
        func dictionaryScript(_ c: Character) -> Bool {
            guard let v = c.unicodeScalars.first?.value else { return false }
            return (0x0E00...0x0EFF).contains(v) || (0x1000...0x109F).contains(v) || (0x1780...0x17FF).contains(v)
        }
        guard cut < display.count, display[start..<cut].contains(where: dictionaryScript) else { return nil }
        var offsets: [Int: Int] = [:]  // UTF-16 offset → index in `display`
        var text = ""
        // The dictionary needs the words after the cut too, or the cut-off word segments wrongly.
        for k in start..<min(display.count, cut + 30) {
            offsets[text.utf16.count] = k
            text.append(display[k])
        }
        var wordStarts: [Int] = []
        let ns = text as NSString
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            if let k = offsets[range.location] { wordStarts.append(k) }
        }
        return wordStarts.last { $0 > start && $0 <= cut && columns(start..<$0) >= minimum }
    }

    private static func startsWithMark(_ segment: TypingSegment) -> Bool {
        guard let s = segment.display.unicodeScalars.first else { return false }
        switch s.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark, .format: return true
        default: return false
        }
    }

    private static func endsWithVirama(_ segment: TypingSegment) -> Bool {
        segment.display.unicodeScalars.last?.properties.canonicalCombiningClass == .virama
    }

    /// A space a line may end at. French puts a space before ? ! : ; » % € and after «, and between digit groups
    /// (27 600); a line never breaks there, so the mark stays with its word or number.
    static func isBreakable(_ text: [Character], at i: Int) -> Bool {
        let next = i + 1 < text.count ? text[i + 1] : nil
        let previous = i > 0 ? text[i - 1] : nil
        if let next, "?!:;»%€".contains(next) { return false }
        if previous == "«" { return false }
        if let previous, let next, previous.isNumber, next.isNumber { return false }
        return true
    }
}
