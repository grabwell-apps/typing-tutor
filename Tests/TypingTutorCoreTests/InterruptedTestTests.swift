import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct InterruptedTestTests {
    private func record(_ title: String = "Typing Test: Memo") -> SessionRecord {
        let m = SessionMetrics(duration: 40, grossWPM: 30, netWPM: 28, accuracy: 95, errors: 2, uncorrectedErrors: 1,
                               backspaces: 1, keystrokes: 120, charactersCompleted: 110, rhythmScore: 80, rhythm: .steady)
        return SessionRecord(date: Date(), kind: .test, title: title, metrics: m)
    }

    @Test func interruptedTestsStayOutOfHistory() {
        let store = DataStore(fileURL: nil)
        store.keepInterruptedTest(record())
        #expect(store.data.interruptedTests.count == 1)
        #expect(store.data.sessions.isEmpty)
        #expect(store.data.practiceSeconds == 0)
    }

    @Test func onlyTheNewestAreKept() {
        let store = DataStore(fileURL: nil)
        for i in 0..<(DataStore.interruptedTestLimit + 5) { store.keepInterruptedTest(record("Test \(i)")) }
        #expect(store.data.interruptedTests.count == DataStore.interruptedTestLimit)
        #expect(store.data.interruptedTests.last?.title == "Test \(DataStore.interruptedTestLimit + 4)")
        #expect(store.data.interruptedTests.first?.title == "Test 5")
    }

    @Test func interruptedTestsRoundTripAndOldFilesLoad() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = DataStore(fileURL: url)
        store.keepInterruptedTest(record())
        let again = DataStore(fileURL: url)
        #expect(again.data.interruptedTests.map(\.title) == ["Typing Test: Memo"])

        let old = try JSONDecoder().decode(UserData.self, from: Data(#"{"sessions": []}"#.utf8))
        #expect(old.interruptedTests.isEmpty)
    }

    @Test func commentDependsOnHowFarAndHowWell() {
        let early = Feedback.interruptedComment(accuracy: 99, goal: 94, progress: 0.1, tooShort: false)
        let short = Feedback.interruptedComment(accuracy: 99, goal: 94, progress: 0.8, tooShort: true)
        let atGoal = Feedback.interruptedComment(accuracy: 96, goal: 94, progress: 0.6, tooShort: false)
        let below = Feedback.interruptedComment(accuracy: 90, goal: 94, progress: 0.6, tooShort: false)
        #expect(early == short)
        #expect(Set([early, atGoal, below]).count == 3)
        #expect(atGoal.contains("goal") && below.contains("below"))
    }
}
