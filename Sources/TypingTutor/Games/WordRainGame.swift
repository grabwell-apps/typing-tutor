import Foundation
import TypingTutorCore
import Observation

/// Words drift down from the sky. Type a word to clear it before it reaches the ground.
/// Space or Return clears what you've typed; five words landing ends the game.
/// A round can also have a time limit: then it ends when time is up, or earlier if five words land.
@Observable
final class WordRainGame {
    enum State { case ready, playing, over }

    struct Drop: Identifiable {
        let id = UUID()
        let word: String
        let x: Double // 0...1, centre of the word
        var y: Double // 0 = top, 1 = ground
        let speed: Double // screen heights per second
        let golden: Bool
    }

    struct Burst: Identifiable {
        let id = UUID()
        let x: Double
        let y: Double
        let date: Date
        let points: Int
    }

    static let gameID = "wordrain"
    static let shields = 5
    /// Round lengths offered on the start card, in minutes; 0 is no limit.
    static let minuteChoices = [0, 1, 2, 3, 5]

    private(set) var state: State = .ready
    private(set) var drops: [Drop] = []
    private(set) var bursts: [Burst] = []
    private(set) var input = ""
    private(set) var score = 0
    private(set) var landed = 0
    private(set) var level = 1
    private(set) var cleared = 0
    private(set) var typedCharacters = 0
    /// Seconds played, without pauses.
    private(set) var elapsed: Double = 0
    /// While paused words stand still and keys are ignored.
    private(set) var isPaused = false
    /// Round length in seconds, or nil for no limit (the round ends only when words land).
    private(set) var timeLimit: TimeInterval?
    /// The round ended because its time ran out.
    private(set) var timeUp = false

    /// Seconds left in a timed round; paused time doesn't count. Nil when there's no limit.
    var timeLeft: TimeInterval? { timeLimit.map { max(0, $0 - elapsed) } }

    @ObservationIgnored private var words: [String] = []
    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var spawnTimer: Double = 0
    @ObservationIgnored private var rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970 * 1000))

    /// Words per minute of cleared words so far (5 characters = 1 word). Paused time doesn't count.
    var wpm: Double {
        guard elapsed > 3 else { return 0 }
        return Double(typedCharacters) / 5 / (elapsed / 60)
    }

    /// Typed text matches the start of at least one falling word.
    var inputMatches: Bool { input.isEmpty || drops.contains { $0.word.typingHasPrefix(input) } }

    func start(layout: KeyboardLayoutMap, language: TypingLanguage = .english, timeLimit: TimeInterval? = nil) {
        // Only words this keyboard layout can type.
        words = language.words.filter { word in word.count >= 2 && word.typingUnits.allSatisfy(layout.canType) }
        if words.isEmpty { words = ["type", "keys", "home", "row"] }
        drops = []
        bursts = []
        input = ""
        score = 0
        landed = 0
        level = 1
        cleared = 0
        typedCharacters = 0
        spawnTimer = 0.3
        lastTick = nil
        elapsed = 0
        isPaused = false
        self.timeLimit = timeLimit
        timeUp = false
        state = .playing
    }

    func pause() {
        guard state == .playing else { return }
        isPaused = true
        lastTick = nil
    }

    func resume() {
        isPaused = false
        lastTick = nil
    }

    func togglePause() { isPaused ? resume() : pause() }

    func tick(_ now: Date) {
        guard state == .playing, !isPaused else { lastTick = nil; return }
        let dt = min(lastTick.map { now.timeIntervalSince($0) } ?? 0, 0.1)
        lastTick = now
        elapsed += dt
        if let timeLimit, elapsed >= timeLimit {
            elapsed = timeLimit
            timeUp = true
            state = .over
            return
        }

        for i in drops.indices { drops[i].y += drops[i].speed * dt }
        let grounded = drops.filter { $0.y >= 1 }
        if !grounded.isEmpty {
            landed += grounded.count
            drops.removeAll { $0.y >= 1 }
            if !inputMatches { input = "" }
            if landed >= Self.shields { state = .over; isPaused = false }
        }

        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawn()
            spawnTimer = max(1.0, 3.0 - Double(level) * 0.22) * (0.8 + rng.double() * 0.4)
        }
        bursts.removeAll { now.timeIntervalSince($0.date) > 0.7 }
    }

    private func lengthRange() -> ClosedRange<Int> {
        switch level {
        case 1: return 2...4
        case 2: return 3...5
        case 3: return 3...6
        case 4: return 4...7
        default: return 4...9
        }
    }

    private func spawn() {
        let range = lengthRange()
        let pool = words.filter { range.contains($0.count) }
        let source = pool.isEmpty ? words : pool
        // Avoid two falling words with the same first letter, so typing is never ambiguous.
        let firstLetters = Set(drops.compactMap(\.word.first))
        let candidates = source.filter { !firstLetters.contains($0.first!) }
        guard let word = (candidates.isEmpty ? source : candidates).randomElement(using: &rng) else { return }
        let golden = rng.double() < 0.1
        let speed = (0.045 + Double(level) * 0.009) * (golden ? 1.35 : 1) * (0.85 + rng.double() * 0.3)
        // Pick a column away from words still near the top, so pills never overlap.
        let nearTop = drops.filter { $0.y < 0.25 }.map(\.x)
        var x = 0.12 + rng.double() * 0.76
        for _ in 0..<12 where nearTop.contains(where: { abs($0 - x) < 0.16 }) {
            x = 0.12 + rng.double() * 0.76
        }
        drops.append(Drop(word: word, x: x, y: -0.04, speed: speed, golden: golden))
    }

    func handle(_ event: InputEvent, at now: Date = Date()) {
        guard state == .playing, !isPaused else { return }
        switch event {
        case .backspace:
            if !input.isEmpty { input.removeLast() }
        case .character(let c):
            if c == " " || c == "\n" { input = ""; return }
            input.append(c)
            if let index = drops.firstIndex(where: { $0.word == input }) {
                let drop = drops.remove(at: index)
                let points = drop.word.count * 10 * level * (drop.golden ? 3 : 1)
                score += points
                cleared += 1
                typedCharacters += drop.word.count + 1
                bursts.append(Burst(x: drop.x, y: drop.y, date: now, points: points))
                input = ""
                if cleared % 8 == 0 { level += 1 }
            }
        }
    }

    func stop() {
        state = .over
        isPaused = false
    }
}

