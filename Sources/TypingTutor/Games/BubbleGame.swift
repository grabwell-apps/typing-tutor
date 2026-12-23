import Foundation
import TypingTutorCore
import Observation

/// Letters float up in bubbles; type a letter to pop it before it escapes at the top.
@Observable
final class BubbleGame {
    enum State { case ready, playing, over }

    enum CharacterSet: String, CaseIterable, Identifiable {
        case lowercase = "a–z"
        case mixedCase = "a–z + A–Z"
        case withDigits = "a–z + 0–9"
        var id: String { rawValue }
    }

    struct Bubble: Identifiable {
        let id = UUID()
        let character: Character
        let x: Double // 0...1 across
        var y: Double // 0 = top, 1 = bottom
        let speed: Double // screen heights per second
        let bonus: Bool
        let wobble: Double
    }

    struct Pop: Identifiable {
        let id = UUID()
        let x: Double
        let y: Double
        let date: Date
        let points: Int
    }

    static let gameID = "bubbles"
    static let maxMisses = 6

    private(set) var state: State = .ready
    private(set) var bubbles: [Bubble] = []
    private(set) var pops: [Pop] = []
    private(set) var score = 0
    private(set) var misses = 0
    private(set) var level = 1
    private(set) var popped = 0
    private(set) var wrongFlash = 0
    /// Timed rounds (lesson games) last this long, and escaped bubbles don't end them.
    private(set) var timeLimit: TimeInterval?
    private(set) var elapsed: TimeInterval = 0
    /// True when a timed round ran to the end, rather than being stopped.
    private(set) var finishedRound = false
    /// While paused bubbles stand still, the round clock stops and keys are ignored.
    private(set) var isPaused = false
    var timeLeft: TimeInterval? { timeLimit.map { max(0, $0 - elapsed) } }

    @ObservationIgnored private var lastTick: Date?
    @ObservationIgnored private var spawnTimer: Double = 0
    @ObservationIgnored private var characters: [Character] = []
    @ObservationIgnored private var rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970 * 1000))

    func start(layout: KeyboardLayoutMap, set: CharacterSet) {
        let letters = PhysicalKeyboard.characterKeys.compactMap { key -> Character? in
            guard let code = key.keyCode, let c = layout.character(code: code, shifted: false), c.isLetter else { return nil }
            return c
        }
        var chars = letters.isEmpty ? Array("asdfjkl") : letters
        switch set {
        case .lowercase: break
        case .mixedCase: chars += chars.map { Character($0.uppercased()) }
        case .withDigits: chars += Array("0123456789")
        }
        start(characters: chars, timeLimit: nil)
    }

    /// Starts a game with these characters (repeat one to make it more frequent). With a time limit,
    /// the round ends when time runs out instead of after too many escapes.
    func start(characters chars: [Character], timeLimit: TimeInterval?) {
        characters = chars.isEmpty ? Array("asdfjkl") : chars
        self.timeLimit = timeLimit
        elapsed = 0
        finishedRound = false
        bubbles = []
        pops = []
        score = 0
        misses = 0
        level = 1
        popped = 0
        spawnTimer = 0.4
        lastTick = nil
        isPaused = false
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
            finishedRound = true
            end()
            return
        }

        for i in bubbles.indices { bubbles[i].y -= bubbles[i].speed * dt }
        let escaped = bubbles.filter { $0.y < -0.08 }.count
        if escaped > 0 {
            misses += escaped
            bubbles.removeAll { $0.y < -0.08 }
            if timeLimit == nil && misses >= Self.maxMisses { end() }
        }

        spawnTimer -= dt
        if spawnTimer <= 0 {
            spawn()
            spawnTimer = max(0.42, 1.5 - Double(level) * 0.11) * (0.75 + rng.double() * 0.5)
        }
        pops.removeAll { now.timeIntervalSince($0.date) > 0.6 }
    }

    private func spawn() {
        guard !characters.isEmpty else { return }
        let bonus = rng.double() < 0.14
        let base = 0.085 + Double(level) * 0.014
        bubbles.append(Bubble(character: characters[rng.int(characters.count)],
                              x: 0.08 + rng.double() * 0.84, y: 1.08,
                              speed: base * (bonus ? 1.45 : 1) * (0.85 + rng.double() * 0.3),
                              bonus: bonus, wobble: rng.double() * .pi * 2))
    }

    func type(_ character: Character, at now: Date = Date()) {
        guard state == .playing, !isPaused else { return }
        // Pop the matching bubble closest to escaping.
        guard let index = bubbles.indices.filter({ bubbles[$0].character == character }).min(by: { bubbles[$0].y < bubbles[$1].y }) else {
            score = max(0, score - 2)
            wrongFlash += 1
            return
        }
        let b = bubbles.remove(at: index)
        let points = (b.bonus ? 30 : 10) * level
        score += points
        popped += 1
        pops.append(Pop(x: b.x, y: b.y, date: now, points: points))
        if popped % 15 == 0 { level += 1 }
    }

    func stop() { end() }

    /// Ends the game and clears the remaining bubbles, so none stay frozen behind the end card.
    private func end() {
        state = .over
        isPaused = false
        bubbles = []
    }
}
