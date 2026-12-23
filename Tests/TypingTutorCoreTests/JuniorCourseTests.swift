import Foundation
import Testing
@testable import TypingTutorCore

struct JuniorCourseTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func juniorSharesTheTouchKeyGroupsButHasItsOwnExercises() {
        #expect(Course.junior.lessons.map(\.newKeyCodes) == Curriculum.lessons.map(\.newKeyCodes))
        #expect(Course.junior.exercises.last == .game)
        #expect(Course.junior.exercises.contains(.exam))
        #expect(!Course.junior.exercises.contains(.paragraphDrill))
        // Only the junior course has a game step.
        for course in Course.all where course.id != .junior { #expect(!course.exercises.contains(.game), "\(course.id)") }
        #expect(ExerciseRef(course: .junior, lesson: 0, kind: .game).key == "junior.L0.game")
    }

    @Test func juniorTextOnlyUsesLearnedCharacters() {
        for lesson in Course.junior.lessons {
            let known = Curriculum.knownCharacters(through: lesson.id, layout: us)
            for kind in Course.junior.exercises where kind != .game {
                for seed: UInt64 in [1, 2, 3, 4] {
                    let text = Course.junior.text(for: kind, lesson: lesson.id, layout: us, seed: seed)
                    #expect(text.count > 20, "junior L\(lesson.id) \(kind)")
                    let stray = Set(text).subtracting(known)
                    #expect(stray.isEmpty, "junior L\(lesson.id) \(kind) uses \(stray)")
                }
            }
            #expect(Course.junior.text(for: .game, lesson: lesson.id, layout: us, seed: 1).isEmpty)
        }
    }

    @Test func juniorWordsAndSentencesAreClean() {
        for word in JuniorWords.english {
            let clean = !word.isEmpty && word.allSatisfy { $0.isLetter && $0.isLowercase }
            #expect(clean, "\(word)")
        }
        #expect(JuniorWords.english.count >= 250)
        for sentence in JuniorSentences.english {
            #expect(sentence.first?.isUppercase == true, "\(sentence)")
            #expect([".", "?", "!"].contains(sentence.last), "\(sentence)")
            #expect(!sentence.contains("  ") && !sentence.contains("'"), "\(sentence)")
        }
    }

    @Test func wordDrillsUseJuniorWordsOnceThereAreEnough() {
        // By "The last letters" every junior word is typeable.
        let text = Course.junior.text(for: .wordDrill, lesson: 8, layout: us, seed: 7)
        let words = text.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        let junior = Set(JuniorWords.english)
        #expect(words.count >= 12)
        let allJunior = words.allSatisfy { junior.contains($0) }
        #expect(allJunior)
    }

    @Test func sentencesAppearBeforeCapitalsInLowerCase() {
        // Lesson 8 knows every letter, the comma and full stop, but not capitals.
        let text = Course.junior.text(for: .sentenceDrill, lesson: 8, layout: us, seed: 3)
        let adapted = Set(JuniorSentences.english.map { JuniorCourse.adapt($0, to: Curriculum.knownCharacters(through: 8, layout: us)) })
        for line in text.split(separator: "\n").map(String.init) {
            #expect(adapted.contains(line), "\(line)")
            let hasCapital = line.contains(where: \.isUppercase)
            #expect(!hasCapital)
        }
        let known = Curriculum.knownCharacters(through: 8, layout: us)
        #expect(JuniorCourse.adapt("What a fantastic goal!", to: known) == "what a fantastic goal.")
        // Questions stay questions, so they are left out until ? is taught.
        #expect(JuniorCourse.adapt("Are you ready for the quiz?", to: known) == "are you ready for the quiz?")
        #expect(!known.contains("?"))
        #expect(JuniorCourse.adapt("Lunch today is pasta, salad and fresh fruit.", to: [" ", "a"]) == "lunch today is pasta salad and fresh fruit")
        // After capitals, sentences keep their case.
        let caps = Curriculum.knownCharacters(through: 9, layout: us)
        #expect(JuniorCourse.adapt("Our team won.", to: caps) == "Our team won.")
    }

    @Test func numberLessonsPractiseNumbers() {
        for lesson in [10, 11] {
            let text = Course.junior.text(for: .exam, lesson: lesson, layout: us, seed: 5)
            let hasDigit = text.contains(where: \.isNumber)
            #expect(hasDigit, "L\(lesson): \(text)")
        }
        let symbols = Course.junior.text(for: .exam, lesson: 12, layout: us, seed: 5)
        #expect(symbols.contains("?") || symbols.contains("!"))
    }

    @Test func juniorChecksAreEasier() {
        for lesson in Course.junior.lessons {
            #expect(Course.junior.requiredSpeed(lesson: lesson.id) <= Course.touch.requiredSpeed(lesson: lesson.id))
            #expect(Course.junior.requiredSpeed(lesson: lesson.id) <= 15)
        }
        #expect(Course.junior.requiredAccuracy(goal: 98) == 90)
        #expect(Course.junior.requiredAccuracy(goal: 85) == 85)
        #expect(Course.touch.requiredAccuracy(goal: 98) == 98)
        // Lesson checks are shorter than the touch course's.
        let junior = Course.junior.text(for: .exam, lesson: 9, layout: us, seed: 2)
        #expect(junior.filter { $0 == "." }.count == 4)
    }

    @Test func gameRoundsUseLearnedKeysAndFavourNewOnes() {
        for lesson in Course.junior.lessons {
            let chars = Course.junior.gameCharacters(lesson: lesson.id, layout: us)
            let known = Curriculum.knownCharacters(through: lesson.id, layout: us)
            #expect(!chars.isEmpty)
            let learned = chars.allSatisfy { known.contains($0) && !$0.isWhitespace }
            #expect(learned, "L\(lesson.id)")
        }
        let home = Course.junior.gameCharacters(lesson: 1, layout: us)
        let newShare = Double(home.filter { $0 == "e" || $0 == "i" }.count) / Double(home.count)
        #expect(newShare > 0.4)
        #expect(Course.touch.gameCharacters(lesson: 0, layout: us).isEmpty)
    }
}
