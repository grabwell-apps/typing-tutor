import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct SpeedTestTests {
    @Test func optionsKeepToTheOfferedLengths() {
        #expect(SpeedTestOptions(kind: .time, length: 45).length == 30)
        #expect(SpeedTestOptions(kind: .words, length: 50).length == 50)
        #expect(SpeedTestOptions(kind: .words, length: 15).length == 25)
        #expect(SpeedTestOptions(kind: .time, length: 60).timeLimit == 60)
        #expect(SpeedTestOptions(kind: .words).timeLimit == nil)
    }

    @Test func eachCombinationHasItsOwnKey() {
        let plain = SpeedTestOptions(kind: .time, length: 30)
        #expect(plain.key(language: "en") == "en time 30")
        #expect(SpeedTestOptions(kind: .time, length: 30, punctuation: true, numbers: true).key(language: "en") == "en time 30 pn")
        #expect(SpeedTestOptions(kind: .words, length: 25, numbers: true).key(language: "de") == "de words 25 n")
        var keys = Set<String>()
        for kind in SpeedTestKind.allCases {
            for length in kind.lengths {
                for p in [false, true] {
                    for n in [false, true] {
                        keys.insert(SpeedTestOptions(kind: kind, length: length, punctuation: p, numbers: n).key(language: "en"))
                    }
                }
            }
        }
        #expect(keys.count == 32)
    }

    @Test func plainWordsComeFromTheCommonWords() {
        var rng = SeededRandom(seed: 3)
        let text = SpeedTestText.make(SpeedTestOptions(kind: .words, length: 50), language: .english, using: &rng)
        let words = text.split(separator: " ").map(String.init)
        #expect(words.count == 50)
        let common = Set(CommonWords.english.prefix(200))
        #expect(words.allSatisfy { common.contains($0) })
        for i in 1..<words.count { #expect(words[i] != words[i - 1]) }
        #expect(!text.contains("  "))
    }

    @Test func timedTestsHaveWordsForThreeHundredWPM() {
        var rng = SeededRandom(seed: 4)
        for length in SpeedTestKind.time.lengths {
            let text = SpeedTestText.make(SpeedTestOptions(kind: .time, length: length), language: .english, using: &rng)
            // 300 WPM is 25 characters a second.
            #expect(text.count >= length * 25, "\(length) s: \(text.count) characters")
        }
    }

    @Test func punctuationMakesSentences() {
        var rng = SeededRandom(seed: 5)
        let text = SpeedTestText.make(SpeedTestOptions(kind: .words, length: 100, punctuation: true), language: .english, using: &rng)
        #expect(text.first?.isUppercase == true)
        #expect(text.last.map { ".?!".contains($0) } == true)
        #expect(text.filter { $0 == "." }.count >= 5)
        // A capital follows every sentence end.
        let words = text.split(separator: " ")
        for i in 1..<words.count where words[i - 1].last.map({ ".?!".contains($0) }) == true {
            #expect(words[i].first?.isUppercase == true || words[i].first?.isNumber == true, "\(words[i - 1]) \(words[i])")
        }
    }

    @Test func numbersAppearNowAndThen() {
        var rng = SeededRandom(seed: 6)
        let text = SpeedTestText.make(SpeedTestOptions(kind: .words, length: 100, numbers: true), language: .english, using: &rng)
        let numbers = text.split(separator: " ").filter { $0.allSatisfy(\.isNumber) }
        #expect(numbers.count >= 4 && numbers.count <= 30, "\(numbers.count)")
        #expect(numbers.allSatisfy { $0.count <= 4 && ($0.count == 1 || $0.first != "0") })
    }

    @Test @MainActor func everyLanguageMakesTypeableTests() {
        for language in TypingLanguage.allCases {
            let layout = language.testLayout
            let content = language.content
            for options in [SpeedTestOptions(kind: .words, length: 50),
                            SpeedTestOptions(kind: .words, length: 100, punctuation: true, numbers: true)] {
                var rng = SeededRandom(seed: 7)
                let text = SpeedTestText.make(options, language: content, using: &rng)
                #expect(text.split(separator: " ").count == options.length, "\(language)")
                language.typing {
                    let missing = String(text.typingUnits.filter { !layout.canType($0) })
                    #expect(missing.isEmpty, "\(language) can't type \(missing) in \(text)")
                }
            }
        }
    }

    @Test func languagesUseTheirOwnMarksAndDigits() {
        TestPacks.load()
        let ur = TypingLanguage(rawValue: "ur").content
        let marks = SpeedTestText.Marks(ur)
        #expect(marks.ends.first == "۔", "\(marks.ends)")
        let thai = TypingLanguage(rawValue: "th").content
        #expect(SpeedTestText.hasPunctuation(thai) == !SpeedTestText.Marks(thai).ends.isEmpty)
        #expect(SpeedTestText.digits(of: .english) == Array("0123456789"))
    }

    @Test func samplesFollowTheSeconds() {
        var trace = SpeedTrace()
        // 2.5 seconds: ten keys a second, one wrong in the second second, and a Backspace that fixes it.
        var correct = 0
        for i in 0..<25 {
            let t = Double(i) * 0.1
            let wrong = i == 12
            if !wrong { correct += 1 }
            trace.key(at: t, correct: !wrong, correctTotal: correct)
        }
        let samples = trace.samples(duration: 2.5)
        #expect(samples.map(\.second) == [1, 2, 2.5])
        #expect(abs(samples[0].rawWPM - 11.0 / 5 * 60) < 1e-9)      // keys at 0.0…1.0
        #expect(samples[1].errors == 1)
        #expect(samples[2].errors == 0)
        // Net speed at the end: 24 correct characters in 2.5 s.
        #expect(abs(samples[2].netWPM - 24.0 / 5 / (2.5 / 60)) < 1e-9)
        // A short last part (0.3 s) is folded into the second before.
        #expect(trace.samples(duration: 2.3).map(\.second) == [1, 2.3])
    }

    @Test func consistencyRewardsAnEvenPace() {
        let even = (1...10).map { SpeedSample(second: Double($0), netWPM: 60, rawWPM: 60, errors: 0) }
        let uneven = (1...10).map { SpeedSample(second: Double($0), netWPM: 60, rawWPM: $0 % 2 == 0 ? 20 : 100, errors: 0) }
        #expect(SpeedTrace.consistency(even) == 100)
        #expect((SpeedTrace.consistency(uneven) ?? 100) < 60)
        #expect(SpeedTrace.consistency(Array(even.prefix(2))) == nil)
    }

    @Test func spaceMovesOnToTheNextWord() {
        let s = TypingSession(text: "abc def ghi", spaceSkipsWord: true)
        for c in "a " { s.handle(.character(c)) }        // "bc" missed
        #expect(s.position == 4 && s.expected == "d")
        #expect(s.missedCount == 2)
        for c in "defx" { s.handle(.character(c)) }      // x is extra: no move past the space
        #expect(s.position == 7 && s.extraKeys == 1)
        s.handle(.character(" "))
        s.handle(.character(" "))                         // Space before a word is begun does nothing
        #expect(s.position == 8)
        for c in "gxi" { s.handle(.character(c)) }        // one wrong letter, then the text is done
        #expect(s.isFinished)
        let chars = SpeedCharacters(s)
        #expect(chars == SpeedCharacters(correct: 8, wrong: 1, extra: 1, missed: 2))   // spaces count as correct
        #expect(s.keystrokes == 10 && s.wrongKeystrokes == 2)   // a, space, d e f x, space, g x i
    }

    @Test func backspaceReturnsToTheSkippedWord() {
        let s = TypingSession(text: "abc def", spaceSkipsWord: true)
        for c in "a " { s.handle(.character(c)) }
        s.handle(.backspace)
        #expect(s.position == 1 && s.missedCount == 0)
        for c in "bc def" { s.handle(.character(c)) }
        #expect(s.isFinished && SpeedCharacters(s) == SpeedCharacters(correct: 7, wrong: 0, extra: 0, missed: 0))
    }

    @Test func lessonsKeepOneKeyPerLetter() {
        let s = TypingSession(text: "abc def")
        for c in "a " { s.handle(.character(c)) }
        #expect(s.position == 2 && s.missedCount == 0)
    }

    @Test func personalBestIsTheFastestWithTheSameKey() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("kc-speed-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = DataStore(fileURL: url)
        func record(_ wpm: Double, _ key: String?) -> SessionRecord {
            var m = SessionMetrics.empty
            m.netWPM = wpm; m.duration = 30; m.keystrokes = 100
            var r = SessionRecord(date: Date(), kind: .test, title: "t", metrics: m)
            r.speedTest = key
            return r
        }
        store.record(record(50, "en time 30"), keyStats: [:])
        store.record(record(70, "en time 30"), keyStats: [:])
        store.record(record(90, "en time 60"), keyStats: [:])
        store.record(record(99, nil), keyStats: [:])
        #expect(store.speedTestBest("en time 30")?.metrics.netWPM == 70)
        #expect(store.speedTestBest("en time 60")?.metrics.netWPM == 90)
        #expect(store.speedTestBest("en time 15") == nil)
        #expect(store.speedTests.count == 3)
        // Saved and loaded again, the key is kept.
        let again = DataStore(fileURL: url)
        #expect(again.speedTestBest("en time 30")?.metrics.netWPM == 70)
    }
}
