import Foundation
import Testing
@testable import TypingTutorCore

struct CourseTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func touchCourseKeepsItsProgressKeys() {
        // Older progress files store touch-course keys without a course prefix.
        #expect(ExerciseRef(lesson: 3, kind: .wordDrill).key == "L3.wordDrill")
        #expect(ExerciseRef(course: .touch, lesson: 3, kind: .wordDrill).key == "L3.wordDrill")
        #expect(ExerciseRef(course: .speed, lesson: 3, kind: .wordDrill).key == "speed.L3.wordDrill")
        #expect(ExerciseRef(course: .numpad, lesson: 0, kind: .exam).key == "numpad.L0.exam")
    }

    @Test func progressIsKeptPerCourse() {
        let store = DataStore(fileURL: nil)
        for kind in Course.speed.exercises { store.markComplete(ExerciseRef(course: .speed, lesson: 0, kind: kind)) }
        store.markComplete(ExerciseRef(lesson: 0, kind: .keyIntro))
        #expect(store.completedCount(course: .speed, lesson: 0) == Course.speed.exercises.count)
        #expect(store.completedCount(lesson: 0) == 1)
        #expect(store.progress(of: .numpad) == 0)
        let speedTotal = Double(Course.speed.lessons.count * Course.speed.exercises.count)
        #expect(abs(store.progress(of: .speed) - Double(Course.speed.exercises.count) / speedTotal) < 1e-9)
        let touchTotal = Double(Curriculum.lessons.count * Curriculum.exercises.count)
        #expect(abs(store.courseProgress - 1 / touchTotal) < 1e-9)
        #expect(store.nextExercise(in: .speed)?.lesson == 1)
        #expect(store.nextExercise(in: .touch)?.kind == .keyDrill)
    }

    @Test func everyCourseCanBeWalkedToTheEnd() {
        for course in Course.all {
            var step: (lesson: Int, kind: ExerciseKind)? = (0, course.exercises[0])
            var count = 0
            while let s = step {
                count += 1
                step = course.exercise(after: s.kind, lesson: s.lesson)
            }
            #expect(count == course.lessons.count * course.exercises.count, "\(course.id)")
            #expect(course.lessons.map(\.id) == Array(0..<course.lessons.count))
        }
    }

    @Test func speedTextIsTypeableAndNonEmpty() {
        let allowed = Curriculum.knownCharacters(through: SpeedCourse.assumedTouchLesson, layout: us)
        for lesson in Course.speed.lessons {
            for kind in Course.speed.exercises {
                for seed: UInt64 in [1, 2, 3] {
                    let text = Course.speed.text(for: kind, lesson: lesson.id, layout: us, seed: seed)
                    #expect(text.count > 30, "speed L\(lesson.id) \(kind)")
                    let stray = Set(text).subtracting(allowed)
                    #expect(stray.isEmpty, "speed L\(lesson.id) \(kind) uses \(stray)")
                }
            }
        }
    }

    @Test func speedWordsLeanOnTheFocusFingers() {
        for lesson in 0..<4 {
            let focus = Set(Course.speed.newCharacters(lesson: lesson, layout: us))
            #expect(!focus.isEmpty)
            let text = Course.speed.text(for: .wordDrill, lesson: lesson, layout: us, seed: 11)
            let letters = text.filter(\.isLetter)
            let share = Double(letters.filter { focus.contains($0) }.count) / Double(letters.count)
            // Compare with how often these letters turn up in the word list as a whole.
            let all = WordBank.english.joined().filter(\.isLetter)
            let usual = Double(all.filter { focus.contains($0) }.count) / Double(all.count)
            #expect(share > usual * 1.5, "lesson \(lesson): \(share) vs \(usual)")
        }
        #expect(Set(Course.speed.newCharacters(lesson: 2, layout: us)) == Set("wsxol"))
    }

    @Test func numpadTextUsesOnlyLearnedKeypadKeys() {
        for lesson in Course.numpad.lessons {
            let allowed = Set(NumpadCourse.known(through: lesson.id, layout: us)).union(["\n"])
            for kind in Course.numpad.exercises {
                for seed: UInt64 in [1, 2, 3, 4] {
                    let text = Course.numpad.text(for: kind, lesson: lesson.id, layout: us, seed: seed)
                    let stray = Set(text).subtracting(allowed)
                    #expect(stray.isEmpty, "numpad L\(lesson.id) \(kind) uses \(stray)")
                    let items = text.split(separator: "\n", omittingEmptySubsequences: false)
                    #expect(items.count >= 6 && items.allSatisfy { !$0.isEmpty }, "numpad L\(lesson.id) \(kind)")
                    // Every item is a figure: digits at both ends, at most one operator or decimal point between.
                    #expect(items.allSatisfy { $0.first?.isNumber == true }, "numpad L\(lesson.id) \(kind)")
                    #expect(items.allSatisfy { $0.last?.isNumber == true }, "numpad L\(lesson.id) \(kind)")
                    #expect(items.allSatisfy { $0.filter { !$0.isNumber }.count <= 1 }, "numpad L\(lesson.id) \(kind)")
                }
            }
        }
    }

    @Test func numpadCoversTheKeypad() {
        let taught = Set(Course.numpad.lessons.flatMap(\.newKeyCodes))
        let typing = Set(NumericKeypad.characterKeys.map(\.keyCode)).subtracting([81]) // "=" isn't taught
        #expect(taught == typing)
        #expect(NumericKeypad.key(forCode: 87)?.hasBump == true)
    }

    @Test func numpadDecimalFollowsTheLayout() {
        var keypad = NumericKeypad.defaultCharacters
        keypad[65] = ","
        let german = KeyboardLayoutMap(name: "German", caps: us.caps, keypad: keypad)
        #expect(Course.numpad.newCharacters(lesson: 1, layout: german) == ["0", ","])
        #expect(german.keypadCode(of: ",") == 65)
        // The main keyboard's comma is still found on the main keyboard.
        #expect(german.location(of: ",")?.code == 43)
    }

    @Test func textIsReproducible() {
        for course in Course.all {
            for kind in course.exercises {
                #expect(course.text(for: kind, lesson: 1, layout: us, seed: 42) == course.text(for: kind, lesson: 1, layout: us, seed: 42))
            }
        }
    }
}

@Suite struct SymbolsCourseTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func lessonsSplitTheNumberRowAndSymbols() {
        #expect(SymbolsCourse.newCharacters(lesson: 0, layout: us) == Array("12345"))
        #expect(SymbolsCourse.newCharacters(lesson: 1, layout: us) == Array("67890"))
        // "/" and "'" come from the touch course's last letter lesson, ";" from the home row.
        #expect(Set(SymbolsCourse.newCharacters(lesson: 2, layout: us)) == Set(":-"))
        #expect(Set(SymbolsCourse.newCharacters(lesson: 3, layout: us)) == Set("!@#$%"))
        #expect(Set(SymbolsCourse.newCharacters(lesson: 4, layout: us)) == Set("^&*()_=+"))
        #expect(Set(SymbolsCourse.newCharacters(lesson: 5, layout: us)) == Set("[]{}\\|\"<>?`~"))
        #expect(SymbolsCourse.newCharacters(lesson: 6, layout: us).isEmpty)
    }

    @Test func everyKeyOnTheUSLayoutIsTaught() {
        let taught = SymbolsCourse.knownCharacters(through: 6, layout: us)
        let all = us.caps.values.flatMap { [$0.base, $0.shifted] }.compactMap { $0.count == 1 ? $0.first : nil }
        let missing = all.filter { !taught.contains($0) }
        #expect(missing.isEmpty, "\(missing)")
    }

    @Test func digitsFollowTheLayout() {
        // A layout where the number row types symbols and needs Shift for digits, as on AZERTY.
        var caps = us.caps
        let row: [(UInt16, String, String)] = [(18, "&", "1"), (19, "é", "2"), (20, "\"", "3"), (21, "'", "4"), (23, "(", "5")]
        for (code, base, shifted) in row { caps[code] = KeyCaps(base: base, shifted: shifted) }
        let layout = KeyboardLayoutMap(name: "Test", caps: caps)
        #expect(SymbolsCourse.newCharacters(lesson: 0, layout: layout) == Array("12345"))
        #expect(Set(SymbolsCourse.newCharacters(lesson: 3, layout: layout)) == Set("&\"("))
    }

    @Test func textUsesOnlyKnownCharacters() {
        for lesson in SymbolsCourse.lessons.indices {
            let known = SymbolsCourse.knownCharacters(through: lesson, layout: us)
            for kind in SymbolsCourse.exercises {
                let text = Course.symbols.text(for: kind, lesson: lesson, layout: us, seed: UInt64(lesson * 7 + 1))
                let stray = text.filter { !known.contains($0) }
                #expect(!text.isEmpty, "lesson \(lesson) \(kind)")
                #expect(stray.isEmpty, "lesson \(lesson) \(kind): \(stray)")
            }
        }
    }

    @Test func numberLessonsUseOnlyTheirDigits() {
        let text = Course.symbols.text(for: .sentenceDrill, lesson: 0, layout: us, seed: 5)
        let digits = text.filter(\.isNumber)
        #expect(!digits.isEmpty)
        #expect(digits.allSatisfy { "12345".contains($0) })
    }

    @Test func symbolLessonsPractiseTheirSymbols() {
        for lesson in 3...5 {
            let focus = Set(SymbolsCourse.newCharacters(lesson: lesson, layout: us))
            let text = Course.symbols.text(for: .sentenceDrill, lesson: lesson, layout: us, seed: 11)
            let lines = text.split(separator: "\n")
            let withFocus = lines.filter { $0.contains(where: { focus.contains($0) }) }.count
            #expect(withFocus == lines.count, "lesson \(lesson): \(text)")
        }
    }
}
