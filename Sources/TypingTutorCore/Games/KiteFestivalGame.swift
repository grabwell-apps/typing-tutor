import Foundation
import Observation

/// Kite Festival: kites drift across the sky from right to left, each carrying a word. Type a kite's word and press
/// Space or Return to catch it.
///
/// Golden kites score triple. Storm kites must be caught: each one that drifts off the left edge is a miss, and six
/// misses end the game. Other kites that get away cost nothing but end the catch streak. Every ten catches the level
/// rises: kites fly faster and carry longer words.
@Observable
public final class KiteFestivalGame {
    public enum State: Equatable, Sendable { case ready, playing, over }

    public enum Kind: Equatable, Sendable { case plain, golden, storm }

    public struct Kite: Identifiable, Equatable, Sendable {
        public let id: Int
        public let word: String
        public let kind: Kind
        /// Which height it flies at, 0 (highest) to `lanes - 1`.
        public let lane: Int
        /// Centre across the sky: 0 = left edge, 1 = right edge. Kites enter beyond the right edge.
        public internal(set) var x: Double
        /// Sky widths per second.
        public let speed: Double
    }

    /// Something that just happened, for the view to animate. `eventSerial` changes every time.
    public enum Event: Equatable, Sendable {
        case caught(points: Int, x: Double, lane: Int)
        /// Space or Return with no kite carrying the typed word.
        case noMatch
        case stormEscaped(lane: Int)
        case escaped
    }

    public static let gameID = "kites"
    public static let maxMisses = 6
    public static let lanes = 4
    public static let catchesPerLevel = 10
    /// Where kites appear and where they are gone.
    static let entryX = 1.1
    static let exitX = -0.1
    /// A kite can be caught once its centre is in the sky.
    public static let catchableX = 1.02
    /// Room kept between two kites at the same height, in sky widths.
    static let minimumGap = 0.22

    public private(set) var state: State = .ready
    public private(set) var kites: [Kite] = []
    public private(set) var input = ""
    public private(set) var score = 0
    public private(set) var level = 1
    public private(set) var misses = 0
    public private(set) var caught = 0
    public private(set) var streak = 0
    public private(set) var bestStreak = 0
    public private(set) var elapsed: Double = 0
    public private(set) var typedCharacters = 0
    public private(set) var lastEvent: Event?
    public private(set) var eventSerial = 0
    /// While paused kites stand still, no new ones come and keys are ignored.
    public private(set) var isPaused = false

    @ObservationIgnored private var words: [String] = []
    @ObservationIgnored private var rng = SeededRandom(seed: 1)
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var spawnTimer: Double = 0
    @ObservationIgnored private var nextKiteID = 0

    public init() {}

    public var isOver: Bool { state == .over }

    /// Kites far enough into the sky to be caught.
    public var catchableKites: [Kite] { kites.filter { $0.x <= Self.catchableX } }

    /// Typed text is the start of a word on a kite in the sky.
    public var inputMatches: Bool { input.isEmpty || catchableKites.contains { $0.word.typingHasPrefix(input) } }

    /// Words per minute over the kites caught so far (5 characters = 1 word).
    public var wpm: Double {
        guard elapsed > 3 else { return 0 }
        return Double(typedCharacters) / 5 / (elapsed / 60)
    }

    public func start(words: [String], seed: UInt64 = UInt64(Date().timeIntervalSince1970 * 1000)) {
        let cleaned = Array(Set(words.filter { $0.count >= 2 && $0.allSatisfy(\.isLetter) })).sorted()
        self.words = cleaned.isEmpty ? ["kite", "wind", "sky", "string", "tail", "cloud", "breeze", "high", "fly", "soar"] : cleaned
        rng = SeededRandom(seed: seed)
        kites = []
        input = ""
        score = 0
        level = 1
        misses = 0
        caught = 0
        streak = 0
        bestStreak = 0
        elapsed = 0
        typedCharacters = 0
        lastEvent = nil
        lastTick = nil
        spawnTimer = 0.5
        nextKiteID = 0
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

    public func stop() {
        guard state == .playing else { return }
        end()
    }

    public func tick(_ now: Date) {
        guard state == .playing, !isPaused else { lastTick = nil; return }
        let dt = min(lastTick.map { now.timeIntervalSince($0) } ?? 0, 0.1)
        lastTick = now
        elapsed += dt

        for i in kites.indices { kites[i].x -= kites[i].speed * dt }
        let gone = kites.filter { $0.x < Self.exitX }
        if !gone.isEmpty {
            kites.removeAll { $0.x < Self.exitX }
            streak = 0
            for kite in gone {
                if kite.kind == .storm {
                    misses += 1
                    emit(.stormEscaped(lane: kite.lane))
                } else {
                    emit(.escaped)
                }
            }
            if !inputMatches { input = "" }
            if misses >= Self.maxMisses {
                end()
                return
            }
        }

        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawnTimer = spawn() ? Self.spawnGap(level: level) * (0.8 + rng.double() * 0.4) : 0.3
        }
    }

    public func handle(_ event: InputEvent) {
        guard state == .playing, !isPaused else { return }
        switch event {
        case .backspace:
            if !input.isEmpty { input.removeLast() }
        case .character(let c):
            if c == " " || c == "\n" {
                submit()
                return
            }
            guard input.count < 40 else { return }
            input.append(c)
        }
    }

    // MARK: - Rules

    /// Points for catching a kite: 10 a letter, times the level, triple for gold, plus 5 for each catch in the
    /// streak before this one (up to 50).
    public static func points(word: String, kind: Kind, level: Int, streak: Int) -> Int {
        word.count * 10 * level * (kind == .golden ? 3 : 1) + min(max(streak - 1, 0), 10) * 5
    }

    /// Sky widths per second for a kite at this level, before a little variety.
    public static func speed(level: Int) -> Double { min(0.2, 0.06 + Double(level - 1) * 0.012) }

    /// Seconds between kites.
    static func spawnGap(level: Int) -> Double { max(1.0, 2.6 - Double(level - 1) * 0.16) }

    /// Words get longer as the level rises.
    public static func lengthRange(level: Int) -> ClosedRange<Int> {
        switch level {
        case ...1: return 3...4
        case 2: return 3...5
        case 3: return 4...6
        case 4: return 4...7
        case 5: return 5...8
        default: return 5...9
        }
    }

    // MARK: - Moves

    private func submit() {
        guard !input.isEmpty else { return }
        defer { input = "" }
        guard let index = kites.firstIndex(where: { $0.x <= Self.catchableX && $0.word == input }) else {
            emit(.noMatch)
            return
        }
        let kite = kites.remove(at: index)
        streak += 1
        bestStreak = max(bestStreak, streak)
        let points = Self.points(word: kite.word, kind: kite.kind, level: level, streak: streak)
        score += points
        caught += 1
        typedCharacters += kite.word.count + 1
        emit(.caught(points: points, x: kite.x, lane: kite.lane))
        if caught % Self.catchesPerLevel == 0 { level += 1 }
    }

    private func end() {
        state = .over
        isPaused = false
        input = ""
        kites = []
    }

    private func emit(_ event: Event) {
        lastEvent = event
        eventSerial += 1
    }

    /// Launches a kite at a height with room at the right edge. False if every height is still crowded.
    @discardableResult
    private func spawn() -> Bool {
        let free = (0..<Self.lanes).filter { lane in !kites.contains { $0.lane == lane && $0.x > Self.entryX - Self.minimumGap - 0.08 } }
        guard !free.isEmpty else { return false }
        let lane = free[rng.int(free.count)]
        let roll = rng.double()
        let stormChance = min(0.3, 0.18 + Double(level - 1) * 0.02)
        let kind: Kind = roll < stormChance ? .storm : (roll < stormChance + 0.1 ? .golden : .plain)
        guard let word = pickWord() else { return false }
        var speed = Self.speed(level: level) * (0.85 + rng.double() * 0.3) * (kind == .golden ? 1.25 : 1)
        // Never catch up with a slower kite ahead at the same height before it leaves the sky.
        for ahead in kites where ahead.lane == lane && ahead.speed > 0 {
            let timeLeft = (ahead.x - Self.exitX) / ahead.speed
            guard timeLeft > 0 else { continue }
            speed = min(speed, ahead.speed + max(0, Self.entryX - ahead.x - Self.minimumGap) / timeLeft)
        }
        launch(word: word, kind: kind, lane: lane, x: Self.entryX, speed: speed)
        return true
    }

    /// A word of the level's length that no kite in the sky carries, preferring a first letter none of them
    /// starts with, so the typed letters point at one kite.
    private func pickWord() -> String? {
        let range = Self.lengthRange(level: level)
        let pool = words.filter { range.contains($0.count) }
        let source = pool.count >= 6 ? pool : words
        let flying = Set(kites.map(\.word))
        let firstLetters = Set(kites.compactMap(\.word.first))
        let unused = source.filter { !flying.contains($0) }
        let distinct = unused.filter { $0.first.map { !firstLetters.contains($0) } ?? false }
        let candidates = distinct.isEmpty ? unused : distinct
        guard !candidates.isEmpty else { return nil }
        return candidates[rng.int(candidates.count)]
    }

    /// Adds a kite. Internal so tests can set up a sky.
    func launch(word: String, kind: Kind, lane: Int, x: Double, speed: Double) {
        kites.append(Kite(id: nextKiteID, word: word, kind: kind, lane: lane, x: x, speed: speed))
        nextKiteID += 1
    }
}
