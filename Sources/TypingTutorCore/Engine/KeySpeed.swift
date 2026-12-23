import Foundation

/// How long each key takes to reach, from the key pressed before it. Upper and lower case count as one key.
public struct KeySpeed: Hashable, Sendable {
    public let key: String
    /// Average seconds from the previous key press.
    public let seconds: Double
    public let presses: Int
    /// `seconds` against the typist's usual key time: 1 is usual, 2 takes twice as long.
    public let relative: Double

    /// Keys need this many timed presses before their speed is shown.
    public static let minPresses = 5

    /// Every letter, digit and symbol key with enough presses, slowest first.
    public static func all(_ stats: [String: KeyStat], minPresses: Int = minPresses) -> [KeySpeed] {
        let timed = timedKeys(stats, minPresses: minPresses)
        guard let usual = median(timed.values.map(\.averageLatency)) else { return [] }
        return timed
            .map { KeySpeed(key: $0.key, seconds: $0.value.averageLatency, presses: $0.value.timedPresses,
                            relative: $0.value.averageLatency / usual) }
            .sorted { ($0.seconds, $1.key) > ($1.seconds, $0.key) }
    }

    /// The typist's usual time per key: the median over keys, so one slow symbol doesn't move it.
    public static func usualSeconds(_ stats: [String: KeyStat], minPresses: Int = minPresses) -> Double? {
        median(timedKeys(stats, minPresses: minPresses).values.map(\.averageLatency))
    }

    /// Keys merged across upper and lower case, without Space and Return, with enough timed presses.
    private static func timedKeys(_ stats: [String: KeyStat], minPresses: Int) -> [String: KeyStat] {
        var merged: [String: KeyStat] = [:]
        for (key, stat) in stats where key != " " && key != "\n" {
            merged[key.lowercased(), default: KeyStat()].merge(stat)
        }
        return merged.filter { $0.value.timedPresses >= minPresses && $0.value.totalLatency > 0 }
    }

    private static func median(_ values: [Double]) -> Double? {
        let v = values.sorted()
        guard !v.isEmpty else { return nil }
        let mid = v.count / 2
        return v.count.isMultiple(of: 2) ? (v[mid - 1] + v[mid]) / 2 : v[mid]
    }

    /// Keys at least this many times the usual time count as slow.
    public static let slowFactor = 1.25

    /// Keys that take clearly longer than usual, slowest first.
    public static func slowest(_ stats: [String: KeyStat], limit: Int = 8) -> [KeySpeed] {
        Array(all(stats).filter { $0.relative >= slowFactor }.prefix(limit))
    }
}
