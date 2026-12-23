import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct FeedbackTests {
    @Test func failedRhythmCheckTalksAboutRhythmNotGoals() {
        let check = LessonCheckResult(missed: [.rhythm])
        let note = Feedback.comment(accuracy: 99.9, goal: 94, netWPM: 60, check: check)
        let plain = Feedback.comment(accuracy: 99.9, goal: 94, netWPM: 60)
        #expect(plain.contains("raising your goal"))
        #expect(note != plain)
        #expect(!note.contains("goal"))
        #expect(note.lowercased().contains("rhythm"))
    }

    @Test func eachFailedRuleGetsItsOwnNote() {
        let combos: [[LessonCheckResult.Rule]] = [[.accuracy], [.speed], [.rhythm], [.accuracy, .speed],
                                                  [.accuracy, .rhythm], [.speed, .rhythm], [.tooShort]]
        let notes = combos.map { Feedback.comment(accuracy: 99, goal: 94, netWPM: 60, check: LessonCheckResult(missed: $0)) }
        #expect(Set(notes).count == combos.count)
        #expect(notes.allSatisfy { !$0.isEmpty && !$0.contains("raising") })
        #expect(notes[0].lowercased().contains("accuracy"))
        #expect(notes[1].lowercased().contains("speed"))
    }

    @Test func accuracyComesFirstWhenEverythingMissed() {
        let all = Feedback.comment(accuracy: 80, goal: 94, netWPM: 10, check: LessonCheckResult(missed: [.accuracy, .speed, .rhythm]))
        let both = Feedback.comment(accuracy: 80, goal: 94, netWPM: 10, check: LessonCheckResult(missed: [.accuracy, .speed]))
        #expect(all == both)
    }

    @Test func passedCheckUsesTheUsualNote() {
        let passed = LessonCheckResult(missed: [])
        #expect(Feedback.comment(accuracy: 95, goal: 94, netWPM: 20, check: passed)
            == Feedback.comment(accuracy: 95, goal: 94, netWPM: 20))
    }

    @Test func noRaiseWhenGoalCantGoHigher() {
        let note = Feedback.comment(accuracy: 99.9, goal: 94, netWPM: 60, canRaiseGoal: false)
        #expect(!note.contains("goal"))
        #expect(note.hasPrefix("Outstanding"))
    }

    @Test func fastOnlyAtQuickSpeeds() {
        // 34 WPM rates "Good", so the note mustn't call it fast.
        let good = Feedback.comment(accuracy: 100, goal: 94, netWPM: 34, canRaiseGoal: false)
        #expect(good == "Excellent accuracy at a good pace. Keep it up.")
        #expect(Feedback.comment(accuracy: 100, goal: 94, netWPM: 40).hasPrefix("Outstanding: precise and fast"))
    }

    @Test func lowerGoalLevels() {
        #expect(Feedback.lowerGoal(than: .standard) == .relaxed)
        #expect(Feedback.lowerGoal(than: .expert) == .demanding)
        #expect(Feedback.lowerGoal(than: .relaxed) == .gentle)
        #expect(Feedback.lowerGoal(than: .gentle) == nil)
        #expect(Feedback.lowerGoal(than: .none) == nil)
    }

    @Test func lowerGoalOnlyAfterThreeLessonsWellBelow() {
        #expect(Feedback.suggestsLowerGoal(recentAccuracies: [80, 85, 88], goal: .standard))
        #expect(Feedback.suggestsLowerGoal(recentAccuracies: [99, 80, 85, 88], goal: .standard))
        #expect(!Feedback.suggestsLowerGoal(recentAccuracies: [80, 85], goal: .standard))
        // 92% is below 94% but not well below.
        #expect(!Feedback.suggestsLowerGoal(recentAccuracies: [80, 92, 85], goal: .standard))
        #expect(!Feedback.suggestsLowerGoal(recentAccuracies: [80, 85, 88, 95], goal: .standard))
        #expect(!Feedback.suggestsLowerGoal(recentAccuracies: [50, 50, 50], goal: .gentle))
        #expect(!Feedback.suggestsLowerGoal(recentAccuracies: [50, 50, 50], goal: .none))
    }

    @Test func lowerGoalTipPointsToSettings() {
        let tip = Feedback.lowerGoalTip(recentAccuracies: [80, 82, 84], goal: .standard)
        #expect(tip?.contains("Settings") == true)
        #expect(tip?.contains(GoalLevel.relaxed.label) == true)
        #expect(Feedback.lowerGoalTip(recentAccuracies: [96, 97, 98], goal: .standard) == nil)
    }

    @Test func recentLessonAccuraciesSkipTestsAndShortRuns() {
        func metrics(_ accuracy: Double, keystrokes: Int = 100) -> SessionMetrics {
            var m = SessionMetrics.empty
            m.duration = 60
            m.keystrokes = keystrokes
            m.accuracy = accuracy
            return m
        }
        let start = Date(timeIntervalSince1970: 1_000_000)
        let sessions = [
            SessionRecord(date: start.addingTimeInterval(50), kind: .lesson, title: "", metrics: metrics(70)),
            SessionRecord(date: start, kind: .lesson, title: "", metrics: metrics(60)),
            SessionRecord(date: start.addingTimeInterval(10), kind: .lesson, title: "", metrics: metrics(61)),
            SessionRecord(date: start.addingTimeInterval(20), kind: .test, title: "", metrics: metrics(99)),
            SessionRecord(date: start.addingTimeInterval(30), kind: .lesson, title: "", metrics: metrics(99, keystrokes: 3)),
            SessionRecord(date: start.addingTimeInterval(40), kind: .lesson, title: "", metrics: metrics(65)),
        ]
        #expect(Feedback.recentLessonAccuracies(sessions) == [61, 65, 70])
    }

    @Test func keysToWatchAreWorstFirst() {
        let stats = [
            "a": KeyStat(attempts: 10, misses: 5),
            "b": KeyStat(attempts: 10, misses: 2),
            "c": KeyStat(attempts: 100, misses: 5),   // 5%: below the threshold
            "d": KeyStat(attempts: 20, misses: 10),   // same rate as a, more misses
        ]
        #expect(Feedback.keysToWatch(stats) == ["d", "a", "b"])
        #expect(Feedback.keysToWatch(stats, limit: 1) == ["d"])
        let pairs = ["th": KeyStat(attempts: 4, misses: 2), "he": KeyStat(attempts: 10, misses: 1)]
        #expect(Feedback.pairsToWatch(pairs) == ["th"])
    }

    @Test func reviewKeysAreSingleCharacters() {
        #expect(Feedback.reviewKeys(["a", " ", "th", "B"]) == ["a", "B"])
    }
}

@Suite struct SessionRecordMissedKeysTests {
    @Test func oldRecordsStillLoad() throws {
        let record = SessionRecord(date: Date(timeIntervalSince1970: 0), kind: .test, title: "Typing Test: x", metrics: .empty)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var json = try #require(JSONSerialization.jsonObject(with: encoder.encode(record)) as? [String: Any])
        json["missedKeys"] = nil
        json["missedPairs"] = nil
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let old = try decoder.decode(SessionRecord.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.missedKeys == nil)
        #expect(old.missedPairs == nil)
        #expect(old.title == "Typing Test: x")
    }

    @Test func missedKeysRoundTrip() throws {
        let record = SessionRecord(date: Date(timeIntervalSince1970: 0), kind: .test, title: "t", metrics: .empty,
                                   passed: true, missedKeys: ["q", "z"], missedPairs: ["th"])
        let data = try JSONEncoder().encode(record)
        let back = try JSONDecoder().decode(SessionRecord.self, from: data)
        #expect(back.missedKeys == ["q", "z"])
        #expect(back.missedPairs == ["th"])
    }
}

@Suite struct CrazySentenceLetterTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func checksLettersIgnoringCaseAndTypablePunctuation() {
        let letters = Set("thecatdog")
        #expect(CrazySentences.uses(only: letters, "The cat.", layout: us))
        #expect(CrazySentences.uses(only: letters, "The cat, the dog.", layout: us))
        #expect(!CrazySentences.uses(only: letters, "The fox.", layout: us))
        #expect(!CrazySentences.uses(only: letters, "The cat。", layout: us))
        #expect(CrazySentences.uses(only: letters, "The cat。"))
    }

    @Test func homeRowCantBuildSentences() {
        let home = Set("asdfjkl;")
        #expect(!CrazySentences.canBuild(wordLetters: home, layout: us))
        var rng = SeededRandom(seed: 5)
        #expect(CrazySentences.make(focus: Array("asdf"), count: 3, rng: &rng, wordLetters: home, layout: us).isEmpty)
        let text = Curriculum.reviewText(focus: Array("asdfjkl"), layout: us, wordsToo: true, crazy: true,
                                         wordLetters: home, seed: 3)
        #expect(!text.isEmpty)
        #expect(!text.split(separator: "\n").contains { $0.hasSuffix(".") })
    }

    @Test func sentencesUseOnlyTheGivenLetters() {
        let letters = Set("thecadogjumpenvrx")
        #expect(CrazySentences.canBuild(wordLetters: letters, layout: us))
        var rng = SeededRandom(seed: 11)
        let sentences = CrazySentences.make(focus: ["j"], count: 5, rng: &rng, wordLetters: letters, layout: us)
        #expect(!sentences.isEmpty)
        let fit = sentences.allSatisfy { CrazySentences.uses(only: letters, $0, layout: us) }
        #expect(fit)
    }

    @Test func everyLetterBuildsTheFullCount() {
        let letters = Set("abcdefghijklmnopqrstuvwxyz")
        #expect(CrazySentences.canBuild(wordLetters: letters, layout: us))
        let text = Curriculum.reviewText(focus: ["j"], layout: us, wordsToo: false, crazy: true, wordLetters: letters, seed: 2)
        #expect(text.split(separator: "\n").filter { $0.hasSuffix(".") }.count == 3)
    }

    @Test func withoutLettersNothingChanges() {
        var a = SeededRandom(seed: 4), b = SeededRandom(seed: 4)
        #expect(CrazySentences.make(focus: ["z"], count: 4, rng: &a) == CrazySentences.make(focus: ["z"], count: 4, rng: &b))
        var c = SeededRandom(seed: 4)
        #expect(CrazySentences.make(focus: ["z"], count: 4, rng: &c).count == 4)
    }
}
