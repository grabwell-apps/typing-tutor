import Foundation
import Testing
@testable import TypingTutorCore

struct WelcomeTests {
    func metrics(wpm: Double, accuracy: Double = 95) -> SessionMetrics {
        var m = SessionMetrics.empty
        m.duration = 60
        m.netWPM = wpm
        m.accuracy = accuracy
        m.keystrokes = 200
        return m
    }

    @Test func profilesPointAtRealCoursesAndTexts() {
        for profile in TrainingProfile.allCases {
            #expect(Course.all.contains { $0.id == profile.course })
            #expect(!profile.title.isEmpty && !profile.summary.isEmpty && !profile.welcomeMessage.isEmpty)
        }
        #expect(TrainingProfile.junior.goal == .gentle)
        #expect(TrainingProfile.beginner.lessonsInOrder)
        #expect(!TrainingProfile.beginner.suggestsStartingTest)
        for language in TypingLanguage.allCases {
            let prose = TrainingProfile.startingTestText(for: language)
            #expect(prose?.level == .beginner)
            #expect(!NumberTests.texts(for: language).contains { $0.id == prose?.id })
            let numbers = TrainingProfile.startingTestText(for: language, numbers: true)
            #expect(NumberTests.texts(for: language).contains { $0.id == numbers?.id })
        }
    }

    @Test func welcomeShowsOnlyForNewUsers() throws {
        let store = DataStore(fileURL: nil)
        #expect(store.needsWelcome)
        store.finishWelcome(profile: .faster)
        #expect(!store.needsWelcome)
        #expect(store.data.trainingProfile == .faster)

        // Users who practised before the welcome existed don't see it.
        let older = DataStore(fileURL: nil)
        older.record(SessionRecord(date: Date(), kind: .test, title: "t", metrics: metrics(wpm: 30)), keyStats: [:])
        #expect(!older.needsWelcome)

        // The new fields round-trip, and older files without them still load.
        let data = try JSONEncoder().encode(store.data)
        let decoded = try JSONDecoder().decode(UserData.self, from: data)
        #expect(decoded.welcomed && decoded.trainingProfile == .faster)
        let old = try JSONDecoder().decode(UserData.self, from: Data(#"{"sessions":[]}"#.utf8))
        #expect(!old.welcomed && old.trainingProfile == nil)
    }

    @Test func progressIsMeasuredFromTheStartingTest() {
        let store = DataStore(fileURL: nil)
        let start = SessionRecord(date: Date(timeIntervalSinceNow: -100), kind: .test, title: "start", metrics: metrics(wpm: 20))
        store.record(start, keyStats: [:])
        store.markStartingTest(start)
        #expect(store.progressSinceStartingTest() == nil)
        store.record(SessionRecord(date: Date(timeIntervalSinceNow: -50), kind: .lesson, title: "a", metrics: metrics(wpm: 26)), keyStats: [:])
        store.record(SessionRecord(date: Date(timeIntervalSinceNow: -10), kind: .lesson, title: "b", metrics: metrics(wpm: 30)), keyStats: [:])
        let p = store.progressSinceStartingTest()
        #expect(p?.start.id == start.id)
        #expect(p?.netWPM == 28)
        #expect(p?.sessions == 2)
    }
}
