import TypingTutorCore
import Observation
import SwiftUI

/// Where a run sits in one of the user's own courses, and what it shows before (or instead of) typing.
@Observable
final class CustomStepRun {
    /// A page to read: an instructions step, or a key introduction's text before its keys.
    struct Page {
        var title: String
        var text: String
        var picture: Data?
        /// Key introduction: "Press Space to continue" instead of a Continue button only.
        var pressSpace: Bool
    }

    let courseID: UUID
    let lessonID: UUID
    let stepID: UUID
    let lessonIndex: Int
    let stepIndex: Int
    let stepCount: Int
    let kind: CustomStep.Kind
    /// Previewing one step from the editor: no "Next".
    let singleStep: Bool
    /// The extra lines typed after mistakes in a key drill.
    let isMistakePractice: Bool
    /// Shown instead of the typing area while set.
    var page: Page?
    /// Set once Continue is used, so a second press (button and key together) does nothing.
    var continued = false

    init(course: CustomCourse, lesson: Int, step: Int, singleStep: Bool, isMistakePractice: Bool = false) {
        courseID = course.id
        lessonID = course.lessons[lesson].id
        stepID = course.lessons[lesson].steps[step].id
        lessonIndex = lesson
        stepIndex = step
        stepCount = course.lessons[lesson].steps.count
        kind = course.lessons[lesson].steps[step].kind
        self.singleStep = singleStep
        self.isMistakePractice = isMistakePractice
    }

    var showsPage: Bool { page != nil }
}

/// What comes after a step of the user's own course.
struct CustomNext {
    enum Target {
        /// The key drill's groups with mistakes, typed again.
        case mistakes(text: String)
        case step(lesson: Int, step: Int)
    }

    let label: String
    let target: Target
}

extension AppModel {
    // MARK: - Starting

    /// Runs a lesson of one of the user's courses from `step` (its first usable step at or after it). A preview
    /// records nothing and marks nothing done; `singleStep` runs just that step.
    func startCustomStep(_ course: CustomCourse, lesson: Int, step: Int = 0, preview: Bool = false,
                         singleStep: Bool = false, settings: AppSettings) {
        guard let first = singleStep ? (course.isUsable(lesson: lesson, step: step) ? step : nil)
                                     : course.firstUsableStep(lesson: lesson, from: step) else { return }
        let language = (course.language ?? settings.typingLanguage).resolved
        begin { [unowned self] in
            self.customStepContext(course, lesson: lesson, step: first, preview: preview, singleStep: singleStep,
                                   language: language, settings: settings)
        }
    }

    /// Carries on in a course: the first step not done yet, or the first lesson.
    func continueCustomCourse(_ course: CustomCourse, store: DataStore, settings: AppSettings) {
        if let next = store.nextStep(in: course) {
            startCustomStep(course, lesson: next.lesson, step: next.step, settings: settings)
        } else if let lesson = course.lessons.indices.first(where: { course.firstUsableStep(lesson: $0) != nil }) {
            startCustomStep(course, lesson: lesson, settings: settings)
        }
    }

    private func customStepContext(_ course: CustomCourse, lesson index: Int, step stepIndex: Int, preview: Bool,
                                   singleStep: Bool, language: TypingLanguage, settings: AppSettings) -> RunContext {
        let lesson = course.lessons[index]
        let step = lesson.steps[stepIndex]
        let info = CustomStepRun(course: course, lesson: index, step: stepIndex, singleStep: singleStep)
        let scored = course.isScored(lesson: index, step: stepIndex)
        let goals = scored ? course.goals(lesson: index) : nil
        let text = course.text(lesson: index, step: stepIndex, layout: layout, language: language)
        let context = RunContext(kind: .lesson, title: "\(course.title): \(lesson.title)",
                                 subtitle: AppModel.customSubtitle(step: step, index: stepIndex, count: lesson.steps.count,
                                                               preview: preview),
                                 session: TypingSession(text: text, wrapWidth: step.kind == .check ? 48 : 60),
                                 requiredAccuracy: goals?.accuracy, requiredSpeed: goals?.speed)
        context.requiresEvenRhythm = goals != nil && settings.rhythmInChecks
        context.customCourseID = course.id
        context.isPreview = preview
        context.customStep = info
        switch step.kind {
        case .instructions:
            info.page = CustomStepRun.Page(title: step.title, text: step.text, picture: step.picture, pressSpace: false)
        case .keyIntro:
            let keyboard = layout
            context.introKeys = step.keyCharacters.filter { keyboard.canType($0) }
            let intro = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if step.spaceFirst, !intro.isEmpty {
                info.page = CustomStepRun.Page(title: step.title, text: intro, picture: nil, pressSpace: true)
            }
        case .keyDrill, .textDrill, .check:
            break
        }
        return context
    }

    /// "Step 2 of 5 · Key drill", with "Preview" first in a preview.
    static func customSubtitle(step: CustomStep, index: Int, count: Int, preview: Bool, mistakes: Bool = false) -> String {
        var parts = [String(localized: "Step \(index + 1) of \(count)"), mistakes ? String(localized: "Practise mistakes") : step.kind.title]
        if preview { parts.insert(String(localized: "Preview"), at: 0) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Finishing

    /// Called from `complete(_:store:settings:)` once a scored run is recorded: marks the step done. A lesson check
    /// only counts once passed; previews and mistake practice mark nothing.
    func completeCustomStep(_ run: RunContext, passed: Bool?, store: DataStore) {
        guard !run.isPreview, passed != false, let info = run.customStep, !info.isMistakePractice else { return }
        run.completedLesson = markCustomStep(info, store: store)
    }

    /// Marks the step done; true when that completes its lesson.
    @discardableResult
    private func markCustomStep(_ info: CustomStepRun, store: DataStore) -> Bool {
        guard let course = store.data.customCourses.first(where: { $0.id == info.courseID }),
              let lesson = course.lessons.first(where: { $0.id == info.lessonID }),
              let step = lesson.steps.first(where: { $0.id == info.stepID }) else { return false }
        let before = store.isComplete(lesson, of: course)
        store.markComplete(step, in: lesson, of: course)
        return !before && store.isComplete(lesson, of: course)
    }

    /// The course and lesson index of a run from one of the user's courses.
    func customLesson(of run: RunContext, store: DataStore) -> (course: CustomCourse, lesson: Int)? {
        guard let info = run.customStep,
              let course = store.data.customCourses.first(where: { $0.id == info.courseID }),
              let index = course.lessons.firstIndex(where: { $0.id == info.lessonID }) else { return nil }
        return (course, index)
    }

    /// Continue on a page. A key introduction's text gives way to its keys; an instructions step counts as done
    /// and leads to what comes next (or closes, at the end).
    func continueCustomPage(_ run: RunContext, store: DataStore, settings: AppSettings) {
        guard let info = run.customStep, info.page != nil, !info.continued else { return }
        if info.kind == .keyIntro {
            withAnimation(.easeInOut(duration: 0.2)) { info.page = nil }
            return
        }
        info.continued = true
        if !run.isPreview { markCustomStep(info, store: store) }
        if let next = customNext(after: run, store: store) {
            startCustomNext(next, after: run, store: store, settings: settings)
        } else {
            endRun()
        }
    }

    // MARK: - What comes next

    /// The button after a step: practise the key drill's mistakes, the next step, or the next lesson. Nil at the
    /// end of the course, after a failed check (Try again instead), at the end of a previewed lesson, and after a
    /// previewed single step.
    func customNext(after run: RunContext, store: DataStore) -> CustomNext? {
        guard let info = run.customStep, !info.singleStep, run.record?.passed != false,
              let course = store.data.customCourses.first(where: { $0.id == info.courseID }),
              let lessonIndex = course.lessons.firstIndex(where: { $0.id == info.lessonID }) else { return nil }
        let lesson = course.lessons[lessonIndex]
        let stepIndex = lesson.steps.firstIndex { $0.id == info.stepID } ?? info.stepIndex

        if info.kind == .keyDrill, !info.isMistakePractice, lesson.steps.indices.contains(stepIndex) {
            let step = lesson.steps[stepIndex]
            let missed = Set(step.keyCharacters.filter { (run.session.keyStats[String($0)]?.misses ?? 0) > 0 })
            let text = CustomDrill.mistakeDrill(keys: step.keyCharacters.filter { layout.canTypeKeys($0) },
                                                groupSize: step.groupSize, missed: missed, times: step.mistakeRepeats)
            if !text.isEmpty {
                return CustomNext(label: String(localized: "Next: Practise mistakes"), target: .mistakes(text: text))
            }
        }
        if let next = course.firstUsableStep(lesson: lessonIndex, from: stepIndex + 1) {
            return CustomNext(label: String(localized: "Next: \(lesson.steps[next].displayTitle)"),
                              target: .step(lesson: lessonIndex, step: next))
        }
        guard !run.isPreview else { return nil }
        for later in course.lessons.indices where later > lessonIndex {
            if let first = course.firstUsableStep(lesson: later) {
                return CustomNext(label: String(localized: "Next lesson"), target: .step(lesson: later, step: first))
            }
        }
        return nil
    }

    func startCustomNext(_ next: CustomNext, after run: RunContext, store: DataStore, settings: AppSettings) {
        guard let info = run.customStep,
              let course = store.data.customCourses.first(where: { $0.id == info.courseID }) else { return }
        let preview = run.isPreview
        switch next.target {
        case .step(let lesson, let step):
            startCustomStep(course, lesson: lesson, step: step, preview: preview, settings: settings)
        case .mistakes(let text):
            guard let lessonIndex = course.lessons.firstIndex(where: { $0.id == info.lessonID }),
                  let stepIndex = course.lessons[lessonIndex].steps.firstIndex(where: { $0.id == info.stepID }) else { return }
            let lesson = course.lessons[lessonIndex]
            let step = lesson.steps[stepIndex]
            begin {
                let context = RunContext(kind: .lesson, title: "\(course.title): \(lesson.title)",
                                         subtitle: AppModel.customSubtitle(step: step, index: stepIndex, count: lesson.steps.count,
                                                                       preview: preview, mistakes: true),
                                         session: TypingSession(text: text, wrapWidth: 60))
                context.customCourseID = course.id
                context.isPreview = preview
                context.customStep = CustomStepRun(course: course, lesson: lessonIndex, step: stepIndex, singleStep: false,
                                                   isMistakePractice: true)
                return context
            }
        }
    }
}
