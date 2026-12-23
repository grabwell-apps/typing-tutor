import Foundation
import Observation

/// Stepping Stones: cross a river by typing the word on a stone in the next row to hop onto it.
///
/// Each row holds three stones with different words, so the player chooses a path: a short word, or a
/// golden one worth triple. The stone underfoot slowly sinks, faster further across; if it goes under
/// before the next hop, the player splashes, loses a life and gets fresh words in the next row.
/// Reaching the far bank wins, with bonuses for time and lives left.
@Observable
public final class SteppingStonesGame {
    public enum State: Equatable, Sendable { case ready, playing, won, lost }

    public struct Stone: Identifiable, Equatable, Sendable {
        public let id: Int
        public let word: String
        public let lane: Int
        public let golden: Bool
    }

    /// Something that just happened, for the view to animate. `serial` changes every time.
    public enum Event: Equatable, Sendable {
        case hop(points: Int)
        case splash
        case miss
    }

    public static let gameID = "stones"
    public static let rowsToCross = 20
    public static let lanes = 3
    public static let lives = 3

    public private(set) var state: State = .ready
    /// Row 0 is the near bank; rows 1...rowsToCross hold stones. Reaching the last row wins.
    public private(set) var rows: [[Stone]] = []
    public private(set) var row = 0
    public private(set) var lane = 1
    public private(set) var input = ""
    public private(set) var score = 0
    public private(set) var livesLeft = lives
    public private(set) var hops = 0
    /// Seconds until the stone underfoot sinks; nil on the bank.
    public private(set) var sinkLeft: Double?
    public private(set) var sinkTotal: Double = 1
    public private(set) var elapsed: Double = 0
    public private(set) var typedCharacters = 0
    public private(set) var lastEvent: Event?
    public private(set) var eventSerial = 0
    /// While paused the stone stops sinking, the clock stops and keys are ignored.
    public private(set) var isPaused = false

    @ObservationIgnored private var words: [String] = []
    @ObservationIgnored private var rng = SeededRandom(seed: 1)
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var nextStoneID = 0

    public init() {}

    /// The stones that can be hopped to now.
    public var nextStones: [Stone] { row + 1 < rows.count ? rows[row + 1] : [] }
    /// Typed text is the start of a word in the next row.
    public var inputMatches: Bool { input.isEmpty || nextStones.contains { $0.word.typingHasPrefix(input) } }
    public var isOver: Bool { state == .won || state == .lost }

    /// Words per minute over the hops so far (5 characters = 1 word).
    public var wpm: Double {
        guard elapsed > 3 else { return 0 }
        return Double(typedCharacters) / 5 / (elapsed / 60)
    }

    /// How long a stone in this row stays up: 6 s near the start, down to 2.8 s at the far side.
    public static func sinkTime(row: Int) -> Double { max(2.8, 6.0 - Double(row) * 0.17) }

    public func start(words: [String], seed: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000)) {
        let cleaned = Array(Set(words.filter { $0.count >= 2 && $0.allSatisfy(\.isLetter) })).sorted()
        self.words = cleaned.isEmpty ? ["stone", "river", "hop", "frog", "jump", "splash", "bank", "reed"] : cleaned
        rng = SeededRandom(seed: seed)
        nextStoneID = 0
        rows = [[]] + (1...Self.rowsToCross).map { makeRow($0) }
        row = 0
        lane = 1
        input = ""
        score = 0
        livesLeft = Self.lives
        hops = 0
        sinkLeft = nil
        sinkTotal = 1
        elapsed = 0
        typedCharacters = 0
        lastEvent = nil
        lastTick = nil
        isPaused = false
        state = .playing
    }

    public func pause() {
        guard state == .playing else { return }
        isPaused = true
        lastTick = nil
    }

    public func resume() {
        isPaused = false
        lastTick = nil
    }

    public func tick(_ now: Date) {
        guard state == .playing, !isPaused else { lastTick = nil; return }
        let dt = min(lastTick.map { now.timeIntervalSince($0) } ?? 0, 0.1)
        lastTick = now
        elapsed += dt
        guard let left = sinkLeft else { return }
        let remaining = left - dt
        if remaining > 0 { sinkLeft = remaining; return }
        splash()
    }

    public func handle(_ event: InputEvent) {
        guard state == .playing, !isPaused else { return }
        switch event {
        case .backspace:
            if !input.isEmpty { input.removeLast() }
        case .character(let c):
            if c == " " || c == "\n" {
                // A finished word that isn't on a stone: clear it and lose a little time.
                if !input.isEmpty {
                    input = ""
                    if let left = sinkLeft { sinkLeft = max(0.3, left - 0.5) }
                    emit(.miss)
                }
                return
            }
            input.append(c)
            if let stone = nextStones.first(where: { $0.word == input }) { hop(to: stone) }
        }
    }

    public func stop() {
        guard state == .playing else { return }
        isPaused = false
        state = .lost
    }

    // MARK: - Moves

    private func hop(to stone: Stone) {
        let points = stone.word.count * 10 * (stone.golden ? 3 : 1)
        // A quick hop earns a bonus for the time left on the stone underfoot.
        let timeBonus = sinkLeft.map { Int(($0 * 5).rounded()) } ?? 0
        score += points + timeBonus
        typedCharacters += stone.word.count + 1
        hops += 1
        row += 1
        lane = stone.lane
        input = ""
        emit(.hop(points: points + timeBonus))
        if row == Self.rowsToCross {
            // The last row lies against the far bank: one hop onto it and you're across.
            finish()
            return
        }
        sinkTotal = Self.sinkTime(row: row)
        sinkLeft = sinkTotal
    }

    private func finish() {
        sinkLeft = nil
        score += 500 + livesLeft * 200
        state = .won
    }

    private func splash() {
        livesLeft -= 1
        input = ""
        emit(.splash)
        if livesLeft <= 0 {
            sinkLeft = nil
            state = .lost
            return
        }
        // The stone bobs back up; the next row gets fresh words in case those were the trouble.
        sinkLeft = sinkTotal
        if row + 1 < rows.count { rows[row + 1] = makeRow(row + 1) }
    }

    private func emit(_ event: Event) {
        lastEvent = event
        eventSerial += 1
    }

    // MARK: - Rows

    /// Word lengths grow as the river widens.
    static func lengthRange(row: Int) -> ClosedRange<Int> {
        switch row {
        case ...5: return 3...4
        case ...10: return 4...6
        case ...15: return 5...7
        default: return 6...9
        }
    }

    /// Three stones whose words start with different letters and never begin one another,
    /// so a typed prefix always points at one stone.
    private func makeRow(_ index: Int) -> [Stone] {
        let range = Self.lengthRange(row: index)
        let pool = words.filter { range.contains($0.count) }
        let source = pool.count >= 6 ? pool : words
        let goldenLane = rng.double() < 0.25 ? rng.int(Self.lanes) : nil
        let longer = words.filter { $0.count >= range.upperBound + 1 }
        var stones: [Stone] = []
        var chosen: [String] = []
        for lane in 0..<Self.lanes {
            let golden = lane == goldenLane && !longer.isEmpty
            let candidates = (golden ? longer : source).filter { word in
                !chosen.contains { $0.first == word.first || $0.typingHasPrefix(word) || word.typingHasPrefix($0) }
            }
            guard let word = candidates.isEmpty ? nil : candidates[rng.int(candidates.count)] else { continue }
            chosen.append(word)
            stones.append(Stone(id: nextStoneID, word: word, lane: lane, golden: golden))
            nextStoneID += 1
        }
        return stones
    }
}
