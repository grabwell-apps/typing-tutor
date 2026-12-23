import Foundation
import Testing
@testable import TypingTutorCore

struct ActivityReportTests {
    func metrics(_ seconds: TimeInterval, wpm: Double, accuracy: Double = 95) -> SessionMetrics {
        var m = SessionMetrics.empty
        m.duration = seconds
        m.netWPM = wpm
        m.accuracy = accuracy
        m.keystrokes = 200
        return m
    }

    @Test func coursesShowProgressAndUsage() {
        let store = DataStore(fileURL: nil)
        let course = Course.touch
        for kind in course.exercises { store.markComplete(ExerciseRef(course: .touch, lesson: 0, kind: kind)) }
        store.markComplete(ExerciseRef(course: .touch, lesson: 1, kind: course.exercises[0]))
        store.record(SessionRecord(date: Date(), kind: .lesson, title: "a", metrics: metrics(120, wpm: 20), course: .touch), keyStats: [:])
        store.record(SessionRecord(date: Date(), kind: .lesson, title: "b", metrics: metrics(60, wpm: 30), course: .touch), keyStats: [:])
        // Older than the period: counts for "last studied" order but not for usage.
        store.record(SessionRecord(date: Date(timeIntervalSinceNow: -40 * 86_400), kind: .test, title: "t",
                                   metrics: metrics(60, wpm: 50)), keyStats: [:])

        let rows = store.activityReports(since: Date(timeIntervalSinceNow: -7 * 86_400))
        #expect(rows.map(\.activity) == [.course(.touch), .kind(.test)])
        let touch = rows[0]
        #expect(touch.lessonsDone == 1)
        #expect(touch.lessonCount == course.lessons.count)
        #expect(touch.sessions == 2)
        #expect(touch.seconds == 180)
        #expect(touch.averageNetWPM == 25)
        #expect(touch.bestNetWPM == 30)
        let tests = rows[1]
        #expect(tests.progress == nil)
        #expect(tests.sessions == 0)
        #expect(tests.averageNetWPM == nil)
        #expect(tests.lastStudied != nil)

        #expect(store.activityReports().first { $0.activity == .kind(.test) }?.sessions == 1)
    }

    @Test func ownCoursesAndUnstartedCourses() {
        let store = DataStore(fileURL: nil)
        #expect(store.activityReports().isEmpty)
        let own = CustomCourse(title: "Mine", lessons: [CustomLesson(title: "1", text: "abc"), CustomLesson(title: "2", text: "def")])
        store.saveCustomCourse(own)
        #expect(store.activityReports().isEmpty)
        store.markComplete(own.lessons[0], of: own)
        store.record(SessionRecord(date: Date(), kind: .lesson, title: "1", metrics: metrics(90, wpm: 40), customCourse: own.id),
                     keyStats: [:])
        let rows = store.activityReports()
        #expect(rows.map(\.activity) == [.custom(own.id)])
        #expect(rows[0].progress == 0.5)
        #expect(rows[0].sessions == 1)
    }
}
