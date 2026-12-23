import Testing
@testable import TypingTutorCore

@Suite struct LocalizationTests {
    @Test func everyFingerHasItsOwnSentence() {
        let sentences = Finger.allCases.map(\.useSentence)
        #expect(Set(sentences).count == Finger.allCases.count)
        #expect(sentences.allSatisfy { $0.hasPrefix("Use your ") && $0.hasSuffix(".") })
    }

    @Test func courseTabsAreShortAndDistinct() {
        let tabs = Course.all.map(\.tabTitle)
        #expect(Set(tabs).count == Course.all.count)
        #expect(tabs.allSatisfy { !$0.contains("Course") && !$0.isEmpty })
    }

    @Test func testLevelsHaveTitles() {
        #expect(TestText.Level.allCases.allSatisfy { !$0.title.isEmpty })
    }
}
