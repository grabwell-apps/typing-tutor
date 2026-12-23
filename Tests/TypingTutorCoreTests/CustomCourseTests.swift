import Foundation
import Testing
@testable import TypingTutorCore

struct CustomCourseTests {
    let us = KeyboardLayoutMap.usQWERTY

    @Test func textLessonsAreTidiedForTyping() {
        let raw = "“Hello”\t world —  it’s\r\n\r\n\r\n\nfine…  \n"
        #expect(CustomLesson.normalised(raw) == "\"Hello\" world - it's\n\nfine...")
    }

    @Test func keyLessonsDrillOnlyKeysLearnedSoFar() {
        let course = CustomCourse(title: "Mine", lessons: [
            CustomLesson(title: "Home", kind: .keys, keys: "f j"),
            CustomLesson(title: "Next", kind: .keys, keys: "dk"),
            CustomLesson(title: "Text", kind: .text, text: "Just type this."),
        ])
        let first = course.text(for: 0, layout: us, seed: 3)
        #expect(!first.isEmpty)
        #expect(first.allSatisfy { "fj \n".contains($0) })
        let second = course.text(for: 1, layout: us, seed: 3)
        #expect(second.allSatisfy { "fjdk \n".contains($0) })
        #expect(second.contains("d") && second.contains("k"))
        #expect(course.text(for: 2, layout: us) == "Just type this.")
        #expect(course.text(for: 9, layout: us).isEmpty)
    }

    @Test func courseFilesRoundTripWithFreshIDs() throws {
        let course = CustomCourse(title: "Office words", lessons: [CustomLesson(title: "Memo", text: "Please file the memo.")],
                                  targetSpeed: 30, targetAccuracy: 95)
        let data = try CustomCourseFile.export(course)
        #expect(String(data: data, encoding: .utf8)?.contains("\"keycoach-course\"") == true)
        let back = try CustomCourseFile.importCourse(data, fileName: "x.json")
        #expect(back.title == course.title && back.lessons.map(\.text) == course.lessons.map(\.text))
        #expect(back.targetSpeed == 30 && back.targetAccuracy == 95)
        #expect(back.id != course.id && back.lessons[0].id != course.lessons[0].id)
    }

    @Test func badFilesAreRefused() {
        #expect(throws: CustomCourseFile.ImportError.notACourse) {
            try CustomCourseFile.importCourse(Data("{\"format\":\"other\",\"version\":1,\"course\":{\"title\":\"x\",\"lessons\":[]}}".utf8), fileName: "a.json")
        }
        #expect(throws: CustomCourseFile.ImportError.newerVersion) {
            try CustomCourseFile.importCourse(Data("{\"format\":\"keycoach-course\",\"version\":99,\"course\":{\"id\":\"8B0D1E2A-6C3B-4E1F-9A57-1D2C3B4A5E6F\",\"title\":\"x\",\"lessons\":[]}}".utf8), fileName: "a.json")
        }
        #expect(throws: CustomCourseFile.ImportError.notACourse) {
            try CustomCourseFile.importCourse(Data("{ \"something\": 1 }".utf8), fileName: "a.json")
        }
        #expect(throws: CustomCourseFile.ImportError.empty) {
            try CustomCourseFile.importCourse(Data("   \n\n ".utf8), fileName: "a.txt")
        }
        #expect(throws: CustomCourseFile.ImportError.tooLarge) {
            try CustomCourseFile.importCourse(Data(count: CustomCourseFile.maximumBytes + 1), fileName: "a.txt")
        }
    }

    @Test func plainTextBecomesOneLessonPerBlock() throws {
        let text = "Greetings\nDear Sam, thanks for the note.\n\nThe second block has no heading. It is just text."
        let course = try CustomCourseFile.importCourse(Data(text.utf8), fileName: "Letters.txt")
        #expect(course.title == "Letters")
        #expect(course.lessons.count == 2)
        #expect(course.lessons[0].title == "Greetings" && course.lessons[0].text == "Dear Sam, thanks for the note.")
        #expect(course.lessons[1].text.hasPrefix("The second block"))
    }

    @Test func storeKeepsCoursesAndTheirProgress() {
        let store = DataStore(fileURL: nil)
        var course = CustomCourse(title: "A", lessons: [CustomLesson(title: "1", text: "abc def")])
        store.saveCustomCourse(course)
        store.markComplete(course.lessons[0], of: course)
        #expect(store.isComplete(course.lessons[0], of: course))
        course.title = "B"
        store.saveCustomCourse(course)
        #expect(store.data.customCourses.map(\.title) == ["B"])
        store.removeCustomCourse(id: course.id)
        #expect(store.data.customCourses.isEmpty)
        #expect(!store.isComplete(course.lessons[0], of: course))
    }
}
