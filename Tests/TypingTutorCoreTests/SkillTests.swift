import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct SkillTests {
    func metrics(net: Double, accuracy: Double, rhythm: Rhythm = .steady, keystrokes: Int = 200, backspaces: Int = 0,
                 completed: Int = 200, uncorrected: Int = 0, duration: Double = 60) -> SessionMetrics {
        SessionMetrics(duration: duration, grossWPM: net, netWPM: net, accuracy: accuracy, errors: 0,
                       uncorrectedErrors: uncorrected, backspaces: backspaces, keystrokes: keystrokes,
                       charactersCompleted: completed, rhythmScore: 80, rhythm: rhythm)
    }

    @Test func rhythmOnlyCountsWhenAsked() {
        let m = metrics(net: 30, accuracy: 96, rhythm: .uneven)
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 20, evenRhythm: false).passed)
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 20, evenRhythm: true).missed == [.rhythm])
        let fair = metrics(net: 30, accuracy: 96, rhythm: .fair)
        #expect(LessonCheck.evaluate(fair, accuracy: 94, speed: 20, evenRhythm: true).passed)
        let unknown = metrics(net: 30, accuracy: 96, rhythm: .unknown)
        #expect(LessonCheck.evaluate(unknown, accuracy: 94, speed: 20, evenRhythm: true).passed)
    }

    @Test func checkListsEveryMissedRule() {
        let m = metrics(net: 10, accuracy: 80, rhythm: .uneven)
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 20, evenRhythm: true).missed == [.accuracy, .speed, .rhythm])
        let short = metrics(net: 50, accuracy: 100, keystrokes: 5, duration: 2)
        #expect(LessonCheck.evaluate(short, accuracy: 94, speed: 20, evenRhythm: false).missed == [.tooShort])
    }

    @Test func efficiencyAndScore() {
        // 200 keys + 10 Backspaces; 190 of 200 characters correct.
        let m = metrics(net: 40, accuracy: 95, keystrokes: 200, backspaces: 10, completed: 200, uncorrected: 10)
        #expect(abs(m.efficiency - 190.0 / 210 * 100) < 0.001)
        #expect(m.score == Int((40 * 0.95 * (190.0 / 210) * 10).rounded()))
        #expect(metrics(net: 0, accuracy: 0, keystrokes: 0, completed: 0).efficiency == 0)
    }

    @Test func levelsNeedSpeedAndAccuracy() {
        #expect(SkillLevel.level(netWPM: 10, accuracy: 99) == .beginner)
        #expect(SkillLevel.level(netWPM: 20, accuracy: 90) == .novice)
        #expect(SkillLevel.level(netWPM: 70, accuracy: 90) == .novice)
        #expect(SkillLevel.level(netWPM: 50, accuracy: 95) == .advanced)
        #expect(SkillLevel.level(netWPM: 65, accuracy: 97) == .excellent)
        #expect(SkillLevel.excellent.next == nil)
    }

    @Test func ratingUsesRecentScoredSessions() {
        func record(_ day: Int, net: Double, kind: SessionKind = .test) -> SessionRecord {
            SessionRecord(date: Date(timeIntervalSince1970: Double(day) * 86_400), kind: kind, title: "t",
                          metrics: metrics(net: net, accuracy: 95))
        }
        #expect(SkillRating.rate([record(1, net: 40), record(2, net: 40)]) == nil)
        var records = (0..<12).map { record($0, net: 10) }       // old, slow sessions drop out
        records += (20..<30).map { record($0, net: 50) }
        records.append(record(40, net: 99, kind: .game))         // games don't count
        let rating = SkillRating.rate(records)
        #expect(rating?.sessionsRated == 10)
        #expect(rating?.netWPM == 50)
        #expect(rating?.level == .advanced)
    }
}
