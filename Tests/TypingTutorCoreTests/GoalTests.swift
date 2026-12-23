import Foundation
import Testing
@testable import TypingTutorCore

struct GoalTests {
    @Test func levelsGetHarderInOrder() {
        let levels = GoalLevel.allCases.filter(\.hasGoals)
        #expect(levels.count == 5)
        for (easier, harder) in zip(levels, levels.dropFirst()) {
            #expect(easier.accuracy < harder.accuracy)
            #expect(easier.speedFactor < harder.speedFactor)
        }
        // Settings saved before the new levels still load.
        #expect(GoalLevel(rawValue: "relaxed") == .relaxed && GoalLevel(rawValue: "demanding") == .demanding)
        #expect(Set(GoalLevel.allCases.map(\.summary)).count == GoalLevel.allCases.count)
    }

    @Test func checkRulesFollowTheGoal() throws {
        let standard = try #require(Course.touch.checkRules(lesson: 4, goal: .standard))
        #expect(standard.accuracy == 94 && standard.speed == Course.touch.requiredSpeed(lesson: 4))
        let expert = try #require(Course.touch.checkRules(lesson: 4, goal: .expert))
        #expect(expert.speed > standard.speed && expert.accuracy == 98)
        #expect(Course.touch.checkRules(lesson: 4, goal: .none) == nil)
        // The junior course caps accuracy whatever the goal.
        let junior = try #require(Course.junior.checkRules(lesson: 0, goal: .expert))
        #expect(junior.accuracy <= JuniorCourse.maxRequiredAccuracy)
    }
}

struct TimeStudiedTests {
    func metrics(_ seconds: TimeInterval) -> SessionMetrics {
        var m = SessionMetrics.empty
        m.duration = seconds
        return m
    }

    @Test func timeIsAddedUpPerCourse() {
        let store = DataStore(fileURL: nil)
        store.record(SessionRecord(date: Date(), kind: .lesson, title: "x", metrics: metrics(120), course: .speed), keyStats: [:])
        store.record(SessionRecord(date: Date(), kind: .lesson, title: "y", metrics: metrics(30), course: .speed), keyStats: [:])
        // An older record without a course is placed by its lesson title.
        store.record(SessionRecord(date: Date(), kind: .lesson, title: Course.touch.lessonTitle(2), metrics: metrics(60)), keyStats: [:])
        store.record(SessionRecord(date: Date(), kind: .test, title: "Typing Test: x", metrics: metrics(300)), keyStats: [:])
        #expect(store.timeStudied(course: .speed) == 150)
        #expect(store.timeStudied(course: .touch) == 60)
        #expect(store.timeStudied(course: .numpad) == 0)
    }
}
