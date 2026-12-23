import Foundation
import Testing
@testable import TypingTutorCore

/// Time left in a course or lesson, and time studied per lesson.
struct StudyTimeTests {
    func metrics(_ seconds: TimeInterval) -> SessionMetrics {
        var m = SessionMetrics.empty
        m.duration = seconds
        return m
    }

    @Test func timeLeftFollowsTheExercisesNotDone() {
        #expect(StudyTime.minutesLeft(estimate: 90, done: 0, total: 6) == 90)
        #expect(StudyTime.minutesLeft(estimate: 90, done: 3, total: 6) == 45)
        #expect(StudyTime.minutesLeft(estimate: 90, done: 6, total: 6) == 0)
    }

    @Test func timeStudiedCountsBeforeAnExerciseIsDone() {
        // 8 of about 15 minutes studied, nothing finished yet: 7 left, not 15.
        #expect(StudyTime.minutesLeft(estimate: 15, done: 0, total: 6, studied: 8) == 7)
        // Done exercises still cap it: half done, little time spent.
        #expect(StudyTime.minutesLeft(estimate: 90, done: 3, total: 6, studied: 10) == 45)
        // Well over the estimate but not finished: a quarter of the undone share, never zero.
        #expect(StudyTime.minutesLeft(estimate: 90, done: 3, total: 6, studied: 200) == 11.25)
        #expect(StudyTime.minutesLeft(estimate: 90, done: 6, total: 6, studied: 200) == 0)
    }

    @Test func timeLeftIsClamped() {
        // More done than there are (older data) is still zero, never negative.
        #expect(StudyTime.minutesLeft(estimate: 90, done: 8, total: 6) == 0)
        #expect(StudyTime.minutesLeft(estimate: 90, done: -2, total: 6) == 90)
        #expect(StudyTime.minutesLeft(estimate: 90, done: 0, total: 0) == 0)
        #expect(StudyTime.minutesLeft(estimate: -5, done: 0, total: 6) == 0)
    }

    @Test func timeIsAddedUpPerLesson() {
        let store = DataStore(fileURL: nil)
        let touch = Course.touch
        store.record(SessionRecord(date: Date(), kind: .lesson, title: touch.lessonTitle(2), metrics: metrics(120), course: .touch),
                     keyStats: [:])
        store.record(SessionRecord(date: Date(), kind: .lesson, title: touch.lessonTitle(3), metrics: metrics(60), course: .touch),
                     keyStats: [:])
        // An older record without a course is placed by its lesson title.
        store.record(SessionRecord(date: Date(), kind: .lesson, title: touch.lessonTitle(2), metrics: metrics(30)), keyStats: [:])
        // Another course's session doesn't count, even with the same title.
        store.record(SessionRecord(date: Date(), kind: .lesson, title: touch.lessonTitle(2), metrics: metrics(500), course: .speed),
                     keyStats: [:])
        #expect(store.timeStudied(course: .touch, lesson: 2) == 150)
        #expect(store.timeStudied(course: .touch, lesson: 3) == 60)
        #expect(store.timeStudied(course: .touch, lesson: 0) == 0)
        #expect(store.timeStudied(course: .touch, lesson: 999) == 0)
    }

    @Test func exercisesDoneCountsTheWholeCourse() {
        let store = DataStore(fileURL: nil)
        let course = Course.touch
        let before = store.exercisesDone(course: .touch)
        #expect(before.done == 0)
        #expect(before.total == course.lessons.count * course.exercises.count)
        for kind in course.exercises { store.markComplete(ExerciseRef(course: .touch, lesson: 0, kind: kind)) }
        store.markComplete(ExerciseRef(course: .touch, lesson: 1, kind: course.exercises[0]))
        #expect(store.exercisesDone(course: .touch).done == course.exercises.count + 1)
        #expect(store.exercisesDone(course: .speed).done == 0)
    }
}
