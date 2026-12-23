import Foundation
import Testing
@testable import TypingTutorCore

struct BalloonRaceTests {
    @Test func pacersSurroundTheLearnersSpeed() {
        #expect(BalloonRace.pacerSpeeds(around: 40) == [34, 40, 46])
        #expect(BalloonRace.pacerSpeeds(around: 3).allSatisfy { $0 >= 8 })
        #expect(BalloonRace.typicalSpeed([]) == 20)
        var m = SessionMetrics.empty
        m.duration = 60; m.keystrokes = 200
        let records = [30.0, 50, 40].map { wpm -> SessionRecord in
            var metrics = m
            metrics.netWPM = wpm
            return SessionRecord(date: Date(), kind: .lesson, title: "x", metrics: metrics)
        }
        #expect(BalloonRace.typicalSpeed(records) == 40)
    }

    @Test func racesAreTimedFairly() {
        // 300 characters at 60 WPM (5 characters a second) take 60 seconds.
        #expect(abs(BalloonRace.pacerTime(wpm: 60, characters: 300) - 60) < 1e-9)
        #expect(BalloonRace.pacerProgress(wpm: 60, elapsed: 30, characters: 300) == 0.5)
        #expect(BalloonRace.pacerProgress(wpm: 60, elapsed: 600, characters: 300) == 1)
        #expect(BalloonRace.place(playerTime: 55, pacers: [50, 60, 70], characters: 300) == 2)  // pacers take 72, 60 and 51.4 s
        #expect(BalloonRace.place(playerTime: 40, pacers: [50, 60, 70], characters: 300) == 1)
        #expect(BalloonRace.place(playerTime: 90, pacers: [50, 60, 70], characters: 300) == 4)
    }

    @Test @MainActor func passagesAreAFewSentences() {
        for language in TypingLanguage.allCases {
            for seed in UInt64(1)...5 {
                let layout = language.testLayout
                language.typing {
                    let text = BalloonRace.passage(language: language, layout: layout, seed: seed)
                    #expect(text.count >= 100 && text.count <= 400, "\(language) \(text.count)")
                    #expect(text.typingUnits.allSatisfy { layout.canType($0) }, "\(language)")
                }
            }
        }
    }
}
