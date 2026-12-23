import Foundation
import Testing
@testable import TypingTutorCore

/// The course editor's model: lessons made of steps, older data and files, drills, "Check keys", copies of built-in
/// courses and time estimates.
struct CourseEditorTests {
    let us = KeyboardLayoutMap.usQWERTY

    static let courseID = "8B0D1E2A-6C3B-4E1F-9A57-1D2C3B4A5E6F"
    static let keysLessonID = "11111111-2222-3333-4444-555555555555"
    static let textLessonID = "66666666-7777-8888-9999-AAAAAAAAAAAA"

    /// A course as version 1 saved it: lessons with a kind, a text and keys.
    static let oldCourseJSON = """
    {"id":"\(courseID)","title":"Old course","targetSpeed":20,"targetAccuracy":94,"lessons":[
      {"id":"\(keysLessonID)","title":"Home keys","kind":"keys","text":"","keys":"f j"},
      {"id":"\(textLessonID)","title":"Memo","kind":"text","text":"Please file the memo.","keys":"zz"}
    ]}
    """

    // MARK: - Older data

    @Test func oldCoursesInProgressFilesBecomeLessonsWithSteps() throws {
        let json = """
        {"customCourses":[\(Self.oldCourseJSON)],
         "completedExercises":["custom.\(Self.courseID).\(Self.keysLessonID)"]}
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("keycoach-old-\(UUID().uuidString).json")
        try Data(json.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let store = DataStore(fileURL: url)
        let course = try #require(store.data.customCourses.first)
        #expect(course.title == "Old course" && course.targetSpeed == 20 && course.targetAccuracy == 94)
        #expect(course.summary.isEmpty && course.keyboard == nil && course.language == nil)
        #expect(course.lessonMinutes == CustomCourse.defaultLessonMinutes)

        let keysLesson = course.lessons[0]
        #expect(keysLesson.keys == "f j")
        #expect(keysLesson.steps.count == 1)
        #expect(keysLesson.steps[0].kind == .keyDrill && keysLesson.steps[0].keys == "f j" && keysLesson.steps[0].addWords)
        #expect(keysLesson.steps[0].id == keysLesson.id)

        let textLesson = course.lessons[1]
        #expect(textLesson.keys.isEmpty)
        #expect(textLesson.steps.map(\.kind) == [.textDrill])
        #expect(textLesson.steps[0].text == "Please file the memo.")

        // A lesson completed before steps existed stays complete; the other doesn't become complete.
        #expect(store.isComplete(keysLesson, of: course))
        #expect(store.isComplete(keysLesson.steps[0], in: keysLesson, of: course))
        #expect(!store.isComplete(textLesson, of: course))
        // An older lesson without a check is scored on its drill, as before.
        #expect(course.isScored(lesson: 1, step: 0))
    }

    @Test func oldCourseFilesStillImport() throws {
        let file = "{\"format\":\"keycoach-course\",\"version\":1,\"course\":\(Self.oldCourseJSON)}"
        let course = try CustomCourseFile.importCourse(Data(file.utf8), fileName: "old.json")
        #expect(course.lessons.map(\.title) == ["Home keys", "Memo"])
        #expect(course.lessons[0].steps.map(\.kind) == [.keyDrill])
        #expect(course.lessons[1].steps[0].text == "Please file the memo.")
        #expect(course.id.uuidString != Self.courseID)
        #expect(course.lessons[0].id.uuidString != Self.keysLessonID)
    }

    @Test func newCourseFilesKeepDetailsAndSteps() throws {
        let picture = Data([0x89, 0x50, 0x4E, 0x47, 1, 2, 3])
        var drill = CustomStep.keyDrill(keys: "a s", groupSize: 2, repeats: 3, mistakeRepeats: 4)
        drill.title = "Warm-up"
        let lesson = CustomLesson(title: "One", keys: "a s", steps: [
            .instructions(title: "Sit up", text: "Feet flat.", picture: picture),
            .keyIntro(keys: "a s", text: "Find the keys.", spaceFirst: true),
            drill,
            .check("as sa"),
        ], minutes: 12, targetSpeed: 15, targetAccuracy: 90, notes: "Go slowly.")
        let course = CustomCourse(title: "Mine", summary: "Home row first.", keyboard: CourseLayout(id: "com.apple.keylayout.US", name: "U.S."),
                                  language: .english, lessonMinutes: 8, lessons: [lesson])
        let data = try CustomCourseFile.export(course)
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.contains("\"version\" : 2"))

        let back = try CustomCourseFile.importCourse(data, fileName: "x.json")
        #expect(back.summary == "Home row first." && back.keyboard?.name == "U.S." && back.language == .english)
        #expect(back.lessonMinutes == 8)
        let l = back.lessons[0]
        #expect(l.minutes == 12 && l.targetSpeed == 15 && l.targetAccuracy == 90 && l.notes == "Go slowly.")
        #expect(l.steps.map(\.kind) == [.instructions, .keyIntro, .keyDrill, .check])
        #expect(l.steps[0].picture == picture)
        #expect(l.steps[1].spaceFirst && l.steps[1].text == "Find the keys.")
        #expect(l.steps[2].groupSize == 2 && l.steps[2].repeats == 3 && l.steps[2].mistakeRepeats == 4 && l.steps[2].title == "Warm-up")
        #expect(Set(l.steps.map(\.id)).isDisjoint(with: lesson.steps.map(\.id)))
    }

    @Test func unknownStepKindsDoNotBreakTheFile() throws {
        let json = "{\"title\":\"x\",\"lessons\":[{\"title\":\"a\",\"steps\":[{\"kind\":\"hologram\",\"text\":\"hi\",\"repeats\":99}]}]}"
        let course = try JSONDecoder().decode(CustomCourse.self, from: Data(json.utf8))
        #expect(course.lessons[0].steps[0].kind == .textDrill)
        #expect(course.lessons[0].steps[0].repeats == 5)
    }

    // MARK: - Key drills

    @Test func keyDrillGroupsHaveAtMostFourKeys() {
        let keys = Array("asdfjkl;g")
        #expect(CustomDrill.groups(keys, size: 4).map { String($0) } == ["asdf", "jkl;", "g"])
        #expect(CustomDrill.groups(keys, size: 9).map(\.count) == [4, 4, 1])
        #expect(CustomDrill.groups(keys, size: 0).count == 9)
        #expect(CustomDrill.groups([], size: 4).isEmpty)
    }

    @Test func keyDrillRepeatsEachGroupLine() {
        let drill = CustomDrill.keyDrill(keys: Array("asdfjk"), groupSize: 4, repeats: 3)
        let lines = drill.split(separator: "\n").map(String.init)
        #expect(lines.count == 6)
        #expect(Set(lines[0..<3]).count == 1 && Set(lines[3..<6]).count == 1)
        #expect(lines[0] == "aaa sss ddd fff asdf fdsa asdf")
        #expect(lines[3] == "jjj kkk jk kj jk")
        #expect(drill.allSatisfy { "asdfjk \n".contains($0) })
        // Repeats are kept between 1 and 5.
        #expect(CustomDrill.keyDrill(keys: ["f"], groupSize: 4, repeats: 9).split(separator: "\n").count == 5)
        #expect(CustomDrill.keyDrill(keys: ["f"], groupSize: 4, repeats: 0).split(separator: "\n").count == 1)
    }

    @Test func mistakesRepeatOnlyTheirGroups() {
        let keys = Array("asdfjkl;")
        let extra = CustomDrill.mistakeDrill(keys: keys, groupSize: 4, missed: ["k"], times: 2)
        #expect(extra.split(separator: "\n").map(String.init) == Array(repeating: CustomDrill.pattern(Array("jkl;")), count: 2))
        #expect(CustomDrill.mistakeDrill(keys: keys, groupSize: 4, missed: ["k"], times: 0).isEmpty)
        #expect(CustomDrill.mistakeDrill(keys: keys, groupSize: 4, missed: [], times: 3).isEmpty)
    }

    @Test func keyDrillStepsUseTheirSettings() {
        let course = CustomCourse(title: "c", lessons: [
            CustomLesson(title: "1", keys: "f j", steps: [.keyDrill(keys: "f j d k", groupSize: 2, repeats: 2)]),
        ])
        let text = course.text(lesson: 0, step: 0, layout: us, seed: 1)
        #expect(text.split(separator: "\n").count == 4)
        #expect(text.allSatisfy { "fjdk \n".contains($0) })
    }

    @Test func emptyChecksAreMadeFromTheLessonsKeys() {
        let course = CustomCourse(title: "c", lessons: [
            CustomLesson(title: "1", keys: "a s d f j k l", steps: [.check()]),
            CustomLesson(title: "2", steps: [.check()]),
        ])
        let text = course.text(lesson: 0, step: 0, layout: us, seed: 5)
        #expect(!text.isEmpty)
        #expect(text.allSatisfy { "asdfjkl ".contains($0) })
        #expect(course.isUsable(lesson: 1, step: 0))
        #expect(!CustomCourse(title: "c", lessons: [CustomLesson(title: "1", steps: [.check()])]).isUsable(lesson: 0, step: 0))
    }

    // MARK: - Check keys

    func verifierCourse() -> CustomCourse {
        CustomCourse(title: "Check me", lessons: [
            CustomLesson(title: "Home", keys: "f j", steps: [
                .instructions(text: "Anything goes here: 123!"),
                .keyDrill(keys: "fj"),
                .textDrill("fj jf. Fj"),
            ]),
            CustomLesson(title: "More", steps: [
                .keyIntro(keys: "d k ;"),
                .textDrill("fd jk: dk"),
                .keyDrill(keys: "dkx"),
                .check(),
            ]),
        ])
    }

    @Test func checkKeysListsStrayCharacters() {
        let problems = CourseVerifier.checkKeys(verifierCourse())
        #expect(problems.map(\.lesson) == [0, 1, 1])
        #expect(problems.map(\.step) == [2, 1, 2])
        #expect(problems.map { String($0.stray) } == [".", ":", "x"])
        #expect(problems[0].lessonTitle == "Home" && problems[0].stepTitle == CustomStep.Kind.textDrill.title)
    }

    @Test func checkKeysAllowsShiftedKeysOfTheCoursesKeyboard() {
        // On a U.S. keyboard ":" is Shift and ";", which lesson 2 introduces. Capitals are always allowed.
        let problems = CourseVerifier.checkKeys(verifierCourse(), layout: us)
        #expect(problems.map { String($0.stray) } == [".", "x"])
        #expect(CourseVerifier.isAllowed("F", known: ["f"], layout: nil))
        #expect(!CourseVerifier.isAllowed("G", known: ["f"], layout: nil))
        #expect(CourseVerifier.isAllowed("\n", known: [], layout: nil))
    }

    @Test func checkKeysKnowsWhenNothingIsIntroduced() {
        let course = CustomCourse(title: "Texts", lessons: [CustomLesson(title: "1", text: "Hello there.")])
        #expect(!CourseVerifier.introducesKeys(course))
        #expect(CourseVerifier.introducesKeys(verifierCourse()))
    }

    // MARK: - Copies of built-in courses

    @Test func copiesOfTheTouchCourseHaveStepsForEachExercise() {
        let copy = CustomCourse.copy(of: .touch, layout: us, language: .english, goal: .standard)
        #expect(copy.title.contains("(my copy)"))
        #expect(copy.lessons.count == Curriculum.lessons.count)
        let first = copy.lessons[0]
        #expect(Set(first.keyCharacters) == Set("asdfjkl;"))
        #expect(first.steps.map(\.kind) == [.instructions, .keyIntro, .keyDrill, .textDrill, .textDrill, .textDrill, .check])
        #expect(first.steps[1].keyCharacters.count == 8)
        #expect(first.steps.allSatisfy { $0.hasContent })
        #expect(first.targetAccuracy == 94 && first.targetSpeed == Course.touch.requiredSpeed(lesson: 0).rounded())
        #expect(copy.keyboard?.id == us.id)
        // The letter lessons only use keys introduced so far.
        #expect(CourseVerifier.checkKeys(copy, layout: us).filter { $0.lesson < 9 }.isEmpty)
    }

    @Test func copiesLeaveOutGamesAndCanHaveNoGoals() {
        let copy = CustomCourse.copy(of: .junior, layout: us, goal: .none)
        #expect(copy.lessons.allSatisfy { lesson in lesson.steps.allSatisfy { $0.hasContent } })
        #expect(copy.lessons.allSatisfy { $0.targetSpeed == nil && $0.targetAccuracy == nil })
        #expect(copy.lessons[0].steps.last?.kind == .check)
    }

    @Test func copiesOfCoursesWithoutNewKeysListEveryKeyFirst() {
        let copy = CustomCourse.copy(of: .reading, layout: us)
        #expect(!copy.lessons.isEmpty)
        #expect(!copy.lessons[0].keys.isEmpty)
        #expect(copy.lessons.allSatisfy { !$0.steps.isEmpty })
        #expect(CourseVerifier.checkKeys(copy, layout: us).isEmpty)
    }

    // MARK: - Time

    @Test func timeEstimatesAssumeThirtyWordsAMinute() {
        #expect(TypingTime.minutes(characters: 300) == 2)
        #expect(TypingTime.minutes(text: String(repeating: "abcde", count: 30)) == 1)
        #expect(TypingTime.roundedMinutes(0.2) == 1 && TypingTime.roundedMinutes(0) == 0 && TypingTime.roundedMinutes(2.6) == 3)
        let course = CustomCourse(title: "t", lessons: [
            CustomLesson(title: "1", steps: [.textDrill(String(repeating: "x", count: 450)), .instructions(text: "Read me.")]),
        ])
        #expect(course.estimatedMinutes(lesson: 0, step: 0) == 3)
        #expect(course.estimatedMinutes(lesson: 0, step: 1) == 0.5)
        #expect(course.estimatedMinutes(lesson: 0) == 3.5)
    }

    // MARK: - Progress and goals

    @Test func courseProgressCountsOnlyUsableSteps() {
        let store = DataStore(fileURL: nil)
        // The empty text drill can't be run, so it neither counts nor holds the course back.
        let lesson = CustomLesson(title: "1", steps: [.textDrill("sad lads"), .textDrill(""), .textDrill("a lass")])
        let course = CustomCourse(title: "c", lessons: [lesson])
        store.saveCustomCourse(course)
        #expect(store.progress(of: course) == 0 && !store.hasStarted(course))
        store.markComplete(lesson.steps[0], in: lesson, of: course)
        #expect(store.progress(of: course) == 0.5 && store.hasStarted(course))
        store.markComplete(lesson.steps[2], in: lesson, of: course)
        #expect(store.progress(of: course) == 1 && store.nextStep(in: course) == nil)
        #expect(store.progress(of: CustomCourse(title: "empty", lessons: [CustomLesson(title: "1")])) == 0)
    }

    @Test func lessonsAreCompleteWhenEveryStepIs() {
        let store = DataStore(fileURL: nil)
        let lesson = CustomLesson(title: "1", keys: "f j", steps: [.keyIntro(keys: "f j"), .keyDrill(keys: "fj"), .check()])
        let course = CustomCourse(title: "c", lessons: [lesson], targetSpeed: 10, targetAccuracy: 90)
        store.saveCustomCourse(course)
        #expect(store.nextStep(in: course)?.lesson == 0 && store.nextStep(in: course)?.step == 0)
        store.markComplete(lesson.steps[0], in: lesson, of: course)
        store.markComplete(lesson.steps[1], in: lesson, of: course)
        #expect(!store.isComplete(lesson, of: course))
        #expect(store.completedSteps(in: lesson, of: course) == 2)
        #expect(store.nextStep(in: course)?.lesson == 0 && store.nextStep(in: course)?.step == 2)
        store.markComplete(lesson.steps[2], in: lesson, of: course)
        #expect(store.isComplete(lesson, of: course))
        #expect(store.nextStep(in: course)?.lesson == nil)
        store.resetProgress(of: course)
        #expect(store.completedSteps(in: lesson, of: course) == 0)
    }

    @Test func goalsApplyToTheCheckOrElseToEveryDrill() {
        let withCheck = CustomLesson(title: "1", steps: [.textDrill("abc"), .check("abc")], targetSpeed: 12, targetAccuracy: 92)
        let without = CustomLesson(title: "2", steps: [.instructions(text: "x"), .textDrill("abc")])
        var course = CustomCourse(title: "c", lessons: [withCheck, without])
        #expect(course.goals(lesson: 0)?.speed == 12 && course.goals(lesson: 0)?.accuracy == 92)
        #expect(course.goals(lesson: 1)?.speed == nil)
        #expect(!course.isScored(lesson: 0, step: 0) && course.isScored(lesson: 0, step: 1))
        #expect(!course.isScored(lesson: 1, step: 1))
        course.targetSpeed = 20
        course.targetAccuracy = 95
        #expect(course.goals(lesson: 1)?.speed == 20 && course.goals(lesson: 1)?.accuracy == 95)
        #expect(!course.isScored(lesson: 1, step: 0) && course.isScored(lesson: 1, step: 1))
        #expect(course.minutes(lesson: 1) == CustomCourse.defaultLessonMinutes)
    }
}
