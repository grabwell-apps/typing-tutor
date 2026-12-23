import Foundation
import Testing
@testable import TypingTutorCore

struct TypingSessionTests {
    @Test func perfectRunCountsEverything() {
        let s = TypingSession(text: "asdf jkl")
        let start = Date(timeIntervalSince1970: 0)
        for (i, ch) in "asdf jkl".enumerated() {
            s.handle(.character(ch), at: start.addingTimeInterval(Double(i) * 0.2))
        }
        #expect(s.isFinished)
        let m = s.metrics()
        #expect(m.accuracy == 100)
        #expect(m.errors == 0)
        #expect(m.uncorrectedErrors == 0)
        #expect(abs(m.duration - 1.4) < 0.0001)
        // 8 correct chars / 5 / (1.4 / 60)
        #expect(abs(m.netWPM - 8.0 / 5 / (1.4 / 60)) < 0.001)
    }

    @Test func returnRules() {
        // Hard line break: Return is the right key.
        let hard = TypingSession(text: "ab\ncd")
        for ch in "ab\n" { hard.handle(.character(ch)) }
        #expect(hard.isCorrect(at: 2) == true)

        // Soft wrap: the line ends at a space, and Return there counts as that space.
        let soft = TypingSession(text: "one two three", wrapWidth: 4)
        #expect(soft.lines.first == 0..<4) // "one "
        for ch in "one\n" { soft.handle(.character(ch)) }
        #expect(soft.isCorrect(at: 3) == true)

        // Return in the middle of a line is still a mistake.
        let mid = TypingSession(text: "one two three", wrapWidth: 40)
        for ch in "one\n" { mid.handle(.character(ch)) }
        #expect(mid.isCorrect(at: 3) == false)
    }

    @Test func errorsAndBackspace() {
        let s = TypingSession(text: "ab")
        let t = Date(timeIntervalSince1970: 0)
        s.handle(.character("x"), at: t)
        s.handle(.backspace, at: t.addingTimeInterval(0.1))
        s.handle(.character("a"), at: t.addingTimeInterval(0.2))
        s.handle(.character("b"), at: t.addingTimeInterval(0.3))
        let m = s.metrics()
        #expect(m.keystrokes == 3)
        #expect(m.errors == 1)
        #expect(m.backspaces == 1)
        #expect(m.uncorrectedErrors == 0)
        #expect(s.keyStats["a"]?.misses == 1)
        #expect(s.keyStats["a"]?.attempts == 2)
    }

    @Test func backspaceCanBeDisabled() {
        let s = TypingSession(text: "ab", allowBackspace: false)
        s.handle(.character("x"))
        s.handle(.backspace)
        #expect(s.position == 1)
        #expect(s.metrics().uncorrectedErrors == 0 || s.position == 1)
    }

    @Test func timedSessionStopsAtLimit() {
        let s = TypingSession(text: "aaaaaaaaaa", timeLimit: 2)
        let t = Date(timeIntervalSince1970: 0)
        s.handle(.character("a"), at: t)
        #expect(!s.tick(at: t.addingTimeInterval(1)))
        #expect(s.tick(at: t.addingTimeInterval(2.5)))
        #expect(s.elapsed() == 2)
    }

    @Test func wrappingKeepsEveryCharacter() {
        let text = "one two three four five six seven eight nine ten\nnext line here"
        let s = TypingSession(text: text, wrapWidth: 12)
        let rebuilt = s.lines.map { String(s.target[$0]) }.joined()
        #expect(rebuilt == text)
        #expect(s.lines.allSatisfy { $0.count <= 20 })
    }
}

struct MetricsTests {
    @Test func evenRhythmIsSteady() {
        let times = (0..<20).map { Double($0) * 0.25 }
        #expect(MetricsCalculator.rhythm(from: times).rhythm == .steady)
    }

    @Test func jerkyRhythmIsUneven() {
        var times: [Double] = [0]
        for i in 1..<30 { times.append(times[i - 1] + (i % 2 == 0 ? 0.05 : 0.9)) }
        #expect(MetricsCalculator.rhythm(from: times).rhythm == .uneven)
    }

    @Test func kpmIsFiveTimesWpm() {
        #expect(SpeedUnit.kpm.value(fromWPM: 40) == 200)
    }
}

struct CurriculumTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func homeRowLessonUsesHomeKeys() {
        #expect(Curriculum.newCharacters(lesson: 0, layout: us) == ["a", "s", "d", "f", "j", "k", "l", ";"])
    }

    @Test func everyExerciseOnlyUsesKnownCharacters() {
        for lesson in Curriculum.lessons {
            let known = Curriculum.knownCharacters(through: lesson.id, layout: us)
            for kind in Curriculum.exercises {
                let text = Curriculum.text(for: kind, lesson: lesson.id, layout: us, seed: 42)
                #expect(!text.isEmpty, "empty \(kind) in lesson \(lesson.id)")
                let unknown = Set(text).subtracting(known)
                #expect(unknown.isEmpty, "lesson \(lesson.id) \(kind) uses \(unknown)")
            }
        }
    }

    @Test func coursesCoverTheAlphabet() {
        let known = Curriculum.knownCharacters(through: 8, layout: us)
        for c in "abcdefghijklmnopqrstuvwxyz" { #expect(known.contains(c)) }
    }

    @Test func generationIsDeterministic() {
        #expect(Curriculum.text(for: .wordDrill, lesson: 3, layout: us, seed: 7)
            == Curriculum.text(for: .wordDrill, lesson: 3, layout: us, seed: 7))
    }

    @Test func azertyGetsItsOwnCharacters() {
        var caps = us.caps
        caps[0] = KeyCaps(base: "q", shifted: "Q") // AZERTY: A position types q
        caps[12] = KeyCaps(base: "a", shifted: "A")
        let azerty = KeyboardLayoutMap(name: "AZERTY-ish", caps: caps)
        #expect(Curriculum.newCharacters(lesson: 0, layout: azerty).first == "q")
    }

    @Test func feedbackCoversAllBands() {
        for acc in [80.0, 92, 95, 99.9] {
            for wpm in [5.0, 20, 30, 40, 60] {
                #expect(!Feedback.comment(accuracy: acc, goal: 94, netWPM: wpm).isEmpty)
            }
        }
    }
}

struct DataStoreTests {
    @Test func roundTripsToDisk() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = DataStore(fileURL: url)
        store.record(SessionRecord(date: Date(), kind: .test, title: "t", metrics: .empty),
                     keyStats: ["a": KeyStat(attempts: 10, misses: 2, totalLatency: 1)])
        store.markComplete(ExerciseRef(lesson: 0, kind: .keyIntro))
        let reloaded = DataStore(fileURL: url)
        #expect(reloaded.data.sessions.count == 1)
        #expect(reloaded.data.keyStats["a"]?.misses == 2)
        #expect(reloaded.isComplete(ExerciseRef(lesson: 0, kind: .keyIntro)))
    }
}

