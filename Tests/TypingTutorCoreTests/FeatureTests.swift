import Foundation
import Testing
@testable import TypingTutorCore

struct KeyboardShapeTests {
    @Test func everyRowIsFifteenUnitsWide() {
        for shape in KeyboardShape.allCases {
            for (i, row) in shape.rows.enumerated() {
                let width = row.reduce(0) { $0 + $1.width }
                #expect(abs(width - PhysicalKeyboard.unitsPerRow) < 0.001, "\(shape) row \(i) is \(width) units")
                #expect(Set(row.map(\.id)).count == row.count, "\(shape) row \(i) repeats a key id")
            }
        }
    }

    @Test func extraKeysHaveFingers() {
        #expect(PhysicalKeyboard.key(forCode: 10)?.finger == .leftPinky)
        #expect(PhysicalKeyboard.key(forCode: 93)?.finger == .rightPinky)
        // Shared codes still resolve to their ANSI entries.
        #expect(PhysicalKeyboard.key(forCode: 50)?.id == "grave")
    }
}

struct BigramTests {
    @Test func pairsAreCountedOnTheirSecondLetter() {
        let s = TypingSession(text: "the then")
        for ch in "thx then" { s.handle(.character(ch)) }
        #expect(s.bigramStats["th"]?.attempts == 2)
        #expect(s.bigramStats["he"]?.misses == 1) // typed x for e
        #expect(s.bigramStats["e "] == nil) // spaces don't form pairs
    }

    @Test func storeMergesAndRanksPairs() {
        let store = DataStore(fileURL: nil)
        let record = SessionRecord(date: Date(), kind: .lesson, title: "t", metrics: TypingSession(text: "x").metrics())
        store.record(record, keyStats: [:], bigramStats: ["th": KeyStat(attempts: 10, misses: 4), "an": KeyStat(attempts: 10, misses: 0)])
        #expect(store.difficultBigrams().map(\.pair) == ["th"])
    }

    @Test func pairReviewUsesThePairs() {
        let text = Curriculum.reviewText(focus: [], layout: .usQWERTY, wordsToo: false, pairs: ["th", "ng"], seed: 3)
        #expect(text.contains("th th thth"))
        #expect(text.contains("ng"))
    }
}

struct CourseContentTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func paragraphDrillWrapsOnItsOwn() {
        for lesson in [0, 5, 9] {
            let text = Curriculum.text(for: .paragraphDrill, lesson: lesson, layout: us, seed: 7)
            #expect(!text.contains("\n"))
            #expect(text.count > 40)
        }
    }

    @Test func lengthScalesDrillsButNotTheCheck() {
        for kind in [ExerciseKind.keyDrill, .wordDrill, .sentenceDrill, .paragraphDrill] {
            let short = Curriculum.text(for: kind, lesson: 6, layout: us, seed: 1, length: 1)
            let long = Curriculum.text(for: kind, lesson: 6, layout: us, seed: 1, length: 1.7)
            #expect(long.count > short.count, "\(kind) did not get longer")
        }
        let exam1 = Curriculum.text(for: .exam, lesson: 6, layout: us, seed: 1, length: 1)
        let exam2 = Curriculum.text(for: .exam, lesson: 6, layout: us, seed: 1, length: 1.7)
        #expect(exam1 == exam2)
    }
}

struct PersistenceTests {
    @Test func oldProgressFilesStillLoad() throws {
        // A file written before bigrams, custom texts and course layouts existed.
        let json = #"{"completedExercises":["L0.keyIntro"],"gameScores":[],"keyStats":{"a":{"attempts":3,"misses":1,"totalLatency":0.5}},"practiceSeconds":12,"sessions":[]}"#
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("progress.json")
        try json.write(to: url, atomically: true, encoding: .utf8)
        let store = DataStore(fileURL: url)
        #expect(store.isComplete(ExerciseRef(lesson: 0, kind: .keyIntro)))
        #expect(store.data.keyStats["a"]?.misses == 1)
        #expect(store.data.customTexts.isEmpty)
        #expect(store.data.courseLayout == nil)
    }

    @Test func unreadableFileIsBackedUpNotLost() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("progress.json")
        try "not json".write(to: url, atomically: true, encoding: .utf8)
        _ = DataStore(fileURL: url)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(files.contains { $0.hasPrefix("progress.unreadable-") })
    }

    @Test func customTextsRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = dir.appendingPathComponent("progress.json")
        let store = DataStore(fileURL: url)
        store.addCustomText(CustomText(title: "Mine", body: "Hello there."))
        store.setCourseLayout(CourseLayout(id: "com.apple.keylayout.US", name: "U.S."))
        let reloaded = DataStore(fileURL: url)
        #expect(reloaded.data.customTexts.map(\.title) == ["Mine"])
        #expect(reloaded.data.courseLayout?.name == "U.S.")
        reloaded.removeCustomText(id: reloaded.data.customTexts[0].id)
        #expect(DataStore(fileURL: url).data.customTexts.isEmpty)
    }

    @Test func importedTextIsTidied() {
        let raw = "\u{FEFF}It\u{2019}s  a \u{201C}test\u{201D}\u{2014}really.\n\n\tNew   paragraph\u{2026}"
        #expect(CustomText.clean(raw) == "It's a \"test\"-really. New paragraph...")
        let long = String(repeating: "word ", count: 3000)
        let clipped = CustomText.clean(long, maxLength: 100)
        #expect(clipped.count <= 100)
        #expect(!clipped.hasSuffix(" "))
    }
}

struct ProfileTests {
    @Test func addSelectRenameRemove() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let profiles = ProfileDirectory(folder: dir, defaultName: "Sam")
        #expect(profiles.current.name == "Sam")
        #expect(profiles.currentProgressURL?.lastPathComponent == "progress.json")

        let kim = profiles.add(name: "Kim")
        profiles.select(kim.id)
        #expect(profiles.currentProgressURL?.lastPathComponent == "progress-\(kim.id).json")
        profiles.rename(kim.id, to: "Kimberly")

        let reloaded = ProfileDirectory(folder: dir, defaultName: "ignored")
        #expect(reloaded.profiles.map(\.name) == ["Sam", "Kimberly"])
        #expect(reloaded.current.id == kim.id)

        reloaded.remove(kim.id) // active: refused
        #expect(reloaded.profiles.count == 2)
        reloaded.select(Profile.defaultID)
        reloaded.remove(kim.id)
        #expect(reloaded.profiles.map(\.name) == ["Sam"])
        reloaded.remove(Profile.defaultID) // last one: refused
        #expect(reloaded.profiles.count == 1)
    }
}

struct ReportTests {
    @Test func timeSavings() throws {
        let s = try #require(TimeSavings.estimate(currentWPM: 30, gain: 10, dailyMinutes: 60))
        #expect(s.targetWPM == 40)
        #expect(abs(s.minutesPerDay - 15) < 0.001) // 60 × (1 − 30/40)
        #expect(abs(s.hoursPerWeek - 1.25) < 0.001)
        #expect(abs(s.workingDaysPerYear - 15 * 230 / 60 / 8) < 0.001)
        #expect(TimeSavings.estimate(currentWPM: 2) == nil)
    }

    @Test func csvEscapesAndSorts() {
        let m = TypingSession(text: "x").metrics()
        let later = SessionRecord(date: Date(timeIntervalSince1970: 200), kind: .test, title: "Test: \"Bridges\", part 1", metrics: m, passed: true)
        let earlier = SessionRecord(date: Date(timeIntervalSince1970: 100), kind: .lesson, title: "Lesson 1", metrics: m)
        let lines = StatsExport.csv([later, earlier]).split(separator: "\n")
        #expect(lines.count == 3)
        #expect(lines[1].contains("Lesson 1"))
        #expect(lines[2].contains("\"Test: \"\"Bridges\"\", part 1\""))
        #expect(lines[2].hasSuffix(",yes"))
    }
}

struct KeyHintTests {
    @Test func hintsWaitUnlessImmediateOrAfterAMistake() {
        #expect(KeyHintDelay.immediate.showsHint(secondsSinceLastKey: 0, lastKeyWasWrong: false))
        #expect(!KeyHintDelay.short.showsHint(secondsSinceLastKey: 0.5, lastKeyWasWrong: false))
        #expect(KeyHintDelay.short.showsHint(secondsSinceLastKey: 0.75, lastKeyWasWrong: false))
        #expect(!KeyHintDelay.long.showsHint(secondsSinceLastKey: 2.9, lastKeyWasWrong: false))
        #expect(KeyHintDelay.long.showsHint(secondsSinceLastKey: 0.1, lastKeyWasWrong: true))
        let ordered = KeyHintDelay.allCases.map(\.seconds)
        #expect(ordered == ordered.sorted())
    }
}
