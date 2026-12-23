import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct KeySpeedTests {
    @Test func firstKeyOfARunIsNotTimed() {
        let s = TypingSession(text: "ab")
        let t0 = Date(timeIntervalSince1970: 0)
        s.handle(.character("a"), at: t0)
        s.handle(.character("b"), at: t0.addingTimeInterval(0.4))
        #expect(s.keyStats["a"]?.attempts == 1)
        #expect(s.keyStats["a"]?.timedPresses == 0)
        #expect(s.keyStats["a"]?.averageLatency == 0)
        #expect(s.keyStats["b"]?.timedPresses == 1)
        #expect(abs((s.keyStats["b"]?.averageLatency ?? 0) - 0.4) < 0.001)
    }

    @Test func olderFilesTimeEveryPress() throws {
        let json = #"{"attempts":4,"misses":1,"totalLatency":1.2}"#
        let stat = try JSONDecoder().decode(KeyStat.self, from: Data(json.utf8))
        #expect(stat.timedPresses == 4)
        #expect(abs(stat.averageLatency - 0.3) < 0.0001)
        let again = try JSONDecoder().decode(KeyStat.self, from: JSONEncoder().encode(stat))
        #expect(again == stat)
    }

    @Test func speedsAreSlowestFirstAndRelativeToTheMedian() {
        let stats: [String: KeyStat] = [
            "a": KeyStat(attempts: 10, totalLatency: 2.0),   // 0.2 s
            "s": KeyStat(attempts: 10, totalLatency: 2.0),   // 0.2 s
            "q": KeyStat(attempts: 8, totalLatency: 3.2),    // 0.4 s
            "Q": KeyStat(attempts: 2, totalLatency: 0.8),    // merges into q
            "z": KeyStat(attempts: 3, totalLatency: 3.0),    // too few presses
            " ": KeyStat(attempts: 50, totalLatency: 50),    // space is left out
        ]
        let speeds = KeySpeed.all(stats)
        #expect(speeds.map(\.key) == ["q", "a", "s"])
        #expect(speeds[0].presses == 10)
        #expect(abs(speeds[0].relative - 2.0) < 0.0001)
        #expect(abs((KeySpeed.usualSeconds(stats) ?? 0) - 0.2) < 0.0001)
        #expect(KeySpeed.slowest(stats).map(\.key) == ["q"])
        #expect(KeySpeed.all([:]).isEmpty)
    }
}
