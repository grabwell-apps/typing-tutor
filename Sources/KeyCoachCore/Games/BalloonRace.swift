import Foundation

/// Balloon Race: type a short passage while three pacer balloons fly at steady speeds set around your own recent
/// speed. Your balloon moves as you type; finish ahead of as many as you can.
public enum BalloonRace {
    public static let gameID = "balloon-race"
    /// A standard word is five characters.
    static let charactersPerWord = 5.0

    /// Pacer speeds: a little slower than you, about your speed, and a little faster. Never below 8 WPM.
    public static func pacerSpeeds(around average: Double) -> [Double] {
        let base = max(10, average)
        return [base * 0.85, base, base * 1.15].map { max(8, ($0).rounded()) }
    }

    /// The learner's typical speed: the median net speed of their recent sessions, or 20 WPM with none yet.
    public static func typicalSpeed(_ sessions: [SessionRecord], recent: Int = 12) -> Double {
        let speeds = sessions.suffix(80).filter { !$0.metrics.isTooShort && $0.kind != .game }.suffix(recent)
            .map(\.metrics.netWPM).sorted()
        guard !speeds.isEmpty else { return 20 }
        return speeds[speeds.count / 2]
    }

    /// How far a pacer has flown: 0 at the start, 1 at the finish.
    public static func pacerProgress(wpm: Double, elapsed: TimeInterval, characters: Int) -> Double {
        guard characters > 0, elapsed > 0 else { return 0 }
        return min(1, wpm * charactersPerWord / 60 * elapsed / Double(characters))
    }

    /// Seconds a pacer needs for the whole passage.
    public static func pacerTime(wpm: Double, characters: Int) -> TimeInterval {
        Double(characters) / (wpm * charactersPerWord / 60)
    }

    /// The player's finishing place, 1 to 4, given their time and the pacers' speeds.
    public static func place(playerTime: TimeInterval, pacers: [Double], characters: Int) -> Int {
        1 + pacers.filter { pacerTime(wpm: $0, characters: characters) < playerTime }.count
    }

    /// Two or three of the language's sentences, together about 140 to 260 characters, that the layout can type.
    public static func passage(language: TypingLanguage, layout: KeyboardLayoutMap,
                               seed: UInt64 = UInt64.random(in: 0...UInt64.max)) -> String {
        var rng = SeededRandom(seed: seed)
        let usable = language.sentences.filter { $0.typingUnits.allSatisfy(layout.canType) }
        guard !usable.isEmpty else { return language.commonWords.prefix(30).joined(separator: " ") }
        var picked: [String] = []
        var length = 0
        var tries = 0
        while length < 140 && tries < 50 {
            tries += 1
            let sentence = usable[rng.int(usable.count)]
            guard !picked.contains(sentence), length + sentence.count <= 260 || picked.isEmpty else { continue }
            picked.append(sentence)
            length += sentence.count + 1
        }
        return picked.joined(separator: " ")
    }
}
