import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct ReviewTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func keyRatingsFollowMissRate() {
        #expect(KeyRating.rating(for: KeyStat(attempts: 5, misses: 4)) == nil)
        #expect(KeyRating.rating(for: KeyStat(attempts: 100, misses: 2)) == .ok)
        #expect(KeyRating.rating(for: KeyStat(attempts: 100, misses: 8)) == .difficult)
        #expect(KeyRating.rating(for: KeyStat(attempts: 100, misses: 20)) == .problematic)
    }

    @Test func studiedKeysFollowFurthestLesson() {
        let store = DataStore(fileURL: nil)
        #expect(store.studiedCharacters(layout: us).isEmpty)
        store.markComplete(ExerciseRef(lesson: 0, kind: .keyDrill))
        let home = store.studiedCharacters(layout: us)
        #expect(Set(home) == Set("asdfjkl;"))
        store.markComplete(ExerciseRef(course: .junior, lesson: 1, kind: .game))
        let more = store.studiedCharacters(layout: us)
        #expect(more.count > home.count)
        #expect(more.contains("e"))
        #expect(!more.contains(" "))
        #expect(store.furthestLesson(in: .junior) == 1)
        #expect(store.furthestLesson(in: .touch) == 0)
    }

    @Test func otherCoursesDontCountAsStudied() {
        let store = DataStore(fileURL: nil)
        store.markComplete(ExerciseRef(course: .speed, lesson: 5, kind: .keyDrill))
        #expect(store.studiedCharacters(layout: us).isEmpty)
    }

    @Test func lengthScalesReviewText() {
        let focus: [Character] = ["e", "r"]
        let short = Curriculum.reviewText(focus: focus, layout: us, wordsToo: true, length: .short, seed: 4)
        let long = Curriculum.reviewText(focus: focus, layout: us, wordsToo: true, length: .long, seed: 4)
        #expect(long.count > short.count * 2)
    }

    @Test func themedWordsUseTheTheme() {
        let text = Curriculum.reviewText(focus: ["k"], layout: us, wordsToo: true, theme: .food, seed: 9)
        let food = Set(WordTheme.food.words)
        let wordLines = text.split(separator: "\n").dropFirst(3)
        let words = wordLines.flatMap { $0.split(separator: " ").map(String.init) }
        let allFood = words.allSatisfy { food.contains($0) }
        #expect(!words.isEmpty)
        #expect(allFood)
    }

    @Test func themesHaveWords() {
        for theme in WordTheme.allCases {
            let words = theme.words
            let clean = words.allSatisfy { $0.allSatisfy { $0.isLowercase && $0.isLetter } }
            #expect(words.count >= 60, "\(theme)")
            #expect(clean, "\(theme)")
        }
    }

    @Test func crazySentencesFavourFocusKeys() {
        var rng = SeededRandom(seed: 3)
        let sentences = CrazySentences.make(focus: ["z", "q"], count: 20, rng: &rng)
        #expect(sentences.count == 20)
        let shaped = sentences.allSatisfy { $0.first!.isUppercase && $0.hasSuffix(".") }
        #expect(shaped)
        let withFocus = sentences.filter { $0.contains("z") || $0.contains("q") }.count
        #expect(withFocus >= 16)
    }

    @Test func crazySentencesAppearInReview() {
        let plain = Curriculum.reviewText(focus: ["j"], layout: us, wordsToo: false, seed: 2)
        let crazy = Curriculum.reviewText(focus: ["j"], layout: us, wordsToo: false, crazy: true, seed: 2)
        #expect(!plain.contains("."))
        #expect(crazy.split(separator: "\n").filter { $0.hasSuffix(".") }.count == 3)
    }

    @Test func reviewGameFavoursFocus() {
        let chars = ReviewGame.characters(focus: ["q"], layout: us)
        #expect(chars.filter { $0 == "q" }.count == 3)
        #expect(chars.contains("a"))
    }
}

@Suite struct ReviewWordLetterTests {
    @Test func studiedKeyWordsUseOnlyStudiedLetters() {
        let letters = Set("asdfjkleiru")
        let text = Curriculum.reviewText(focus: Array(letters), layout: .usQWERTY, wordsToo: true,
                                         wordLetters: letters, seed: 8)
        let words = text.split(separator: "\n").dropFirst(3).flatMap { $0.split(separator: " ") }
        let clean = words.allSatisfy { $0.allSatisfy { letters.contains($0) } }
        #expect(!words.isEmpty)
        #expect(clean)
    }

    @Test func onlineTextsSortEasiestFirst() {
        let body = String(repeating: "word ", count: 12)
        let cache = LibraryCache(fetchedAt: Date(), language: "en", texts: [
            LibraryText(slug: "b", title: "B", level: "advanced", category: "", language: "en", body: body),
            LibraryText(slug: "a", title: "A", level: "beginner", category: "", language: "en", body: body),
            LibraryText(slug: "c", title: "C", level: "intermediate", category: "", language: "en", body: body),
        ])
        #expect(cache.testTexts.map(\.title) == ["A", "C", "B"])
    }
}
