import TypingTutorCore
import SwiftUI

extension AppModel {
    /// Marks a course step done. Returns true when that finished its lesson: every step is done now, and wasn't before.
    @discardableResult
    func markStepComplete(_ ref: ExerciseRef, store: DataStore) -> Bool {
        let steps = Course.with(ref.course).exercises.count
        let before = store.completedCount(course: ref.course, lesson: ref.lesson)
        store.markComplete(ref)
        return before < steps && store.completedCount(course: ref.course, lesson: ref.lesson) == steps
    }

    /// Steps of a course lesson not done yet.
    func stepsLeft(course: CourseID, lesson: Int, store: DataStore) -> Int {
        max(0, Course.with(course).exercises.count - store.completedCount(course: course, lesson: lesson))
    }

    /// A Custom Review drill of a result's keys to watch, with words that use them.
    func reviewKeysToWatch(_ keys: [String], settings: AppSettings) {
        let characters = Feedback.reviewKeys(keys)
        guard !characters.isEmpty else { return }
        startReview(keys: characters, wordsToo: true, length: reviewOptions.length, theme: reviewOptions.wordTheme,
                    language: settings.typingLanguage)
    }

    /// The kind tip to lower the goal level, after a lesson, when recent lessons keep missing the accuracy goal.
    func lowerGoalTip(store: DataStore, settings: AppSettings) -> String? {
        Feedback.lowerGoalTip(recentAccuracies: Feedback.recentLessonAccuracies(store.data.sessions), goal: settings.goal)
    }
}
