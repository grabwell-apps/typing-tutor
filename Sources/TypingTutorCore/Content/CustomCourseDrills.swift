import Foundation

/// Drill text for the steps of the user's own courses.
public enum CustomDrill {
    /// The keys in groups of at most `size` (1–4), in the order given. Each group gets its own line.
    public static func groups(_ keys: [Character], size: Int) -> [[Character]] {
        let size = min(max(size, 1), 4)
        return stride(from: 0, to: keys.count, by: size).map { Array(keys[$0..<min($0 + size, keys.count)]) }
    }

    /// One line for a group: each key three times, then the group forwards, backwards and forwards again.
    /// "fff jjj fj jf fj"; a single key: "fff f ff f fff".
    public static func pattern(_ group: [Character]) -> String {
        guard let first = group.first else { return "" }
        if group.count == 1 {
            let k = String(first)
            return [k + k + k, k, k + k, k, k + k + k].joined(separator: " ")
        }
        var parts = group.map { String(repeating: String($0), count: 3) }
        parts.append(String(group))
        parts.append(String(group.reversed()))
        parts.append(String(group))
        return parts.joined(separator: " ")
    }

    /// A key drill: one line per group, each line typed `repeats` times (1–5) before the next group.
    public static func keyDrill(keys: [Character], groupSize: Int, repeats: Int) -> String {
        let repeats = min(max(repeats, 1), 5)
        return groups(keys, size: groupSize)
            .flatMap { Array(repeating: pattern($0), count: repeats) }
            .joined(separator: "\n")
    }

    /// Extra practice after a key drill: the lines of the groups that contain a missed key, each typed `times` more
    /// times (0–5). Empty when nothing was missed or `times` is 0.
    public static func mistakeDrill(keys: [Character], groupSize: Int, missed: Set<Character>, times: Int) -> String {
        let times = min(max(times, 0), 5)
        guard times > 0 else { return "" }
        return groups(keys, size: groupSize)
            .filter { group in group.contains { missed.contains($0) } }
            .flatMap { Array(repeating: pattern($0), count: times) }
            .joined(separator: "\n")
    }

    /// Short practice after a key introduction: each key alone, then the keys in pairs.
    /// "f f f ff f" for each key, then "fj jf fj" when there are several.
    public static func introPractice(keys: [Character]) -> String {
        guard !keys.isEmpty else { return "" }
        var lines = keys.map { c -> String in
            let k = String(c)
            return [k, k, k, k + k, k].joined(separator: " ")
        }
        if keys.count > 1 {
            var pairs: [String] = []
            for i in keys.indices {
                let a = keys[i], b = keys[(i + 1) % keys.count]
                pairs.append(String([a, b]))
                pairs.append(String([b, a]))
            }
            lines.append(pairs.prefix(12).joined(separator: " "))
        }
        return lines.joined(separator: "\n")
    }

    /// A plain lesson plan for the shared word and sentence generators: no capitals, symbols or finger focus.
    static let plainPlan = LessonPlan(id: 0, title: "", summary: "", newKeyCodes: [], addsCapitals: false,
                                      addsShiftedSymbols: false)
}

/// Time estimates for course texts: a typist at 30 words per minute, a word being 5 characters.
public enum TypingTime {
    public static let referenceWPM: Double = 30
    /// Reading speed for instruction pages, slower than ordinary reading because learners look at the keyboard too.
    public static let readingWPM: Double = 150

    /// Minutes to type `characters` characters at `wpm`.
    public static func minutes(characters: Int, wpm: Double = referenceWPM) -> Double {
        guard wpm > 0 else { return 0 }
        return Double(characters) / 5 / wpm
    }

    /// Minutes to type a text as it will be typed (tidied).
    public static func minutes(text: String, wpm: Double = referenceWPM) -> Double {
        minutes(characters: CustomLesson.normalised(text).count, wpm: wpm)
    }

    /// Whole minutes for display, at least 1 when there is any text.
    public static func roundedMinutes(_ minutes: Double) -> Int {
        minutes <= 0 ? 0 : max(1, Int(minutes.rounded()))
    }
}
