import Foundation

/// Alphabet Race: type the alphabet in order (or backwards) as fast as you can. Each letter pops its bubble; a wrong key
/// adds a second to the time. The clock starts with the first correct letter.
public struct AlphabetRace: Sendable {
    public static let gameID = "alphabet-race"
    /// Seconds added for each wrong key.
    public static let penalty: TimeInterval = 1

    public enum Direction: String, CaseIterable, Sendable {
        case forward, backward
    }

    public enum Outcome: Equatable, Sendable { case correct, wrong, ignored }

    public let letters: [Character]
    /// Where each letter's bubble sits, as fractions of the playfield (0…1), in `letters` order.
    public let positions: [CGPointValue]
    public private(set) var next = 0
    public private(set) var mistakes = 0
    public private(set) var startedAt: Date?
    public private(set) var finishedAt: Date?
    /// When the race was paused; nil while it runs.
    public private(set) var pausedAt: Date?
    /// Seconds spent paused after the clock started, left out of the time.
    public private(set) var pausedTotal: TimeInterval = 0

    public struct CGPointValue: Equatable, Sendable {
        public let x: Double
        public let y: Double
    }

    /// The language's alphabet in lower case (Spanish adds ñ after n), keeping only letters the layout types.
    public static func alphabet(for language: TypingLanguage, layout: KeyboardLayoutMap) -> [Character] {
        language.content.alphabet.filter(layout.canType)
    }

    public init(letters: [Character], direction: Direction = .forward, seed: UInt64 = UInt64.random(in: 0...UInt64.max)) {
        self.letters = direction == .forward ? letters : letters.reversed()
        // Bubbles on a jittered grid, shuffled, so none overlap.
        var rng = SeededRandom(seed: seed)
        let columns = 7
        let rows = max(1, (letters.count + columns - 1) / columns)
        var cells = Array(0..<(columns * rows))
        for i in stride(from: cells.count - 1, to: 0, by: -1) { cells.swapAt(i, rng.int(i + 1)) }
        positions = cells.prefix(letters.count).map { cell in
            let col = Double(cell % columns), row = Double(cell / columns)
            return CGPointValue(x: (col + 0.5 + (rng.double() - 0.5) * 0.4) / Double(columns),
                                y: (row + 0.5 + (rng.double() - 0.5) * 0.4) / Double(rows))
        }
    }

    public var isFinished: Bool { finishedAt != nil }
    public var nextLetter: Character? { next < letters.count ? letters[next] : nil }
    public var isPaused: Bool { pausedAt != nil }

    /// Race time so far, penalties included, pauses left out.
    public func time(at now: Date) -> TimeInterval {
        guard let startedAt else { return 0 }
        let end = finishedAt ?? pausedAt ?? now
        return max(0, end.timeIntervalSince(startedAt) - pausedTotal) + Double(mistakes) * Self.penalty
    }

    /// Stops the clock; letters are ignored until `resume`.
    public mutating func pause(at now: Date) {
        guard !isFinished, pausedAt == nil else { return }
        pausedAt = now
    }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        self.pausedAt = nil
        guard let startedAt else { return }
        pausedTotal += max(0, now.timeIntervalSince(max(pausedAt, startedAt)))
    }

    /// Letters are matched without regard to case; spaces and other keys before the start are ignored.
    public mutating func press(_ character: Character, at now: Date) -> Outcome {
        guard let expected = nextLetter, !isFinished, !isPaused else { return .ignored }
        let typed = Character(character.lowercased())
        if typed == expected {
            if startedAt == nil { startedAt = now }
            next += 1
            if next == letters.count { finishedAt = now }
            return .correct
        }
        // Before the first letter nothing counts, so a stray key doesn't start the clock with a penalty.
        guard startedAt != nil, typed.isLetter else { return .ignored }
        mistakes += 1
        return .wrong
    }

    /// Best times are kept apart for each direction and alphabet: "alphabet-race", "alphabet-race-back-es".
    public static func scoreID(direction: Direction, language: TypingLanguage) -> String {
        gameID + (direction == .backward ? "-back" : "") + (language == .english ? "" : "-\(language.rawValue)")
    }

    /// The score stored for a finished race: the time in hundredths of a second (lower is better).
    public func scoreCentiseconds(at now: Date) -> Int { Int((time(at: now) * 100).rounded()) }
}
