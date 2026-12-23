import Foundation
import Testing
@testable import TypingTutorCore

struct BoostCourseTests {
    init() { TestPacks.load() }

    let us = KeyboardLayoutMap.usQWERTY

    @Test func lessonsSplitTheTwoHundredCommonWords() {
        let first = BoostCourse.words(lesson: 0, language: .english)
        let second = BoostCourse.words(lesson: 1, language: .english)
        #expect(first.count == 100 && second.count == 100)
        #expect(Set(first).isDisjoint(with: second))
        #expect(first.first == TypingLanguage.english.commonWords.first)
        #expect(BoostCourse.words(lesson: 1, language: .spanish).count == 100)
    }

    @Test func drillsLeanOnTheDifficultKeys() {
        let words = Course.boost.text(for: .wordDrill, lesson: 0, layout: us, seed: 4, weakKeys: ["q", "Z", "v"])
            .split(whereSeparator: \.isWhitespace).map(String.init)
        let lessonWords = Set(BoostCourse.words(lesson: 0, language: .english))
        #expect(words.allSatisfy(lessonWords.contains))
        let withV = words.filter { $0.contains("v") }.count
        let plain = Course.boost.text(for: .wordDrill, lesson: 0, layout: us, seed: 4)
            .split(whereSeparator: \.isWhitespace).filter { $0.contains("v") }.count
        #expect(withV > plain)
        #expect(withV * 2 >= words.count)

        let warmUp = Course.boost.text(for: .keyDrill, lesson: 0, layout: us, seed: 1, weakKeys: ["v"])
        for line in warmUp.split(separator: "\n") {
            #expect(line.hasPrefix("v v "))
            #expect(line.split(separator: " ").dropFirst(2).allSatisfy { $0.contains("v") })
        }
    }

    @Test func withoutDifficultKeysTheWarmUpFollowsFrequency() {
        let warmUp = Course.boost.text(for: .keyDrill, lesson: 0, layout: us, seed: 1)
        let words = warmUp.split(whereSeparator: \.isWhitespace).map(String.init)
        #expect(Array(words.prefix(5)) == Array(TypingLanguage.english.commonWords.prefix(5)))
        // Keys that aren't letters (space, punctuation) are not "difficult keys" for this course.
        #expect(BoostCourse.focus([" ", ".", "E", "e"], layout: us) == ["e"])
    }

    @Test @MainActor func everyExerciseHasText() {
        for language in TypingLanguage.allCases {
            for lesson in Course.boost.lessons.indices {
                for kind in Course.boost.exercises {
                    let text = language.typing {
                        Course.boost.text(for: kind, lesson: lesson, layout: language.testLayout, seed: 9, language: language,
                                          weakKeys: ["k"])
                    }
                    #expect(!text.isEmpty, "\(language) L\(lesson) \(kind)")
                }
            }
        }
        #expect(Course.available(for: .english).contains { $0.id == .boost })
        #expect(Course.available(for: .spanish).contains { $0.id == .boost })
    }
}
