import Foundation

extension CustomCourse {
    /// An editable copy of a built-in course, as it is on `layout` in `language`: each lesson becomes a lesson whose
    /// steps are an instructions page (the lesson's summary), a key introduction, a key drill, the drills as texts and
    /// the lesson check. Texts are generated once, now, and can then be edited. Games are left out.
    ///
    /// Courses that don't introduce keys (Speed Building, Quick Boost, Reading) assume every key is known: their first
    /// lesson lists the keys their texts use, so "Check keys" finds nothing to report.
    public static func copy(of id: CourseID, layout: KeyboardLayoutMap, language: TypingLanguage = .english,
                            goal: GoalLevel = .standard, seed: UInt64 = 1) -> CustomCourse {
        let course = Course.with(id)
        let introduces = course.exercises.contains(.keyIntro)
        var lessons: [CustomLesson] = []
        for (i, plan) in course.lessons.enumerated() {
            let newChars = course.newCharacters(lesson: i, layout: layout, language: language)
                .filter { !$0.isWhitespace && layout.canTypeKeys($0) }
            let keyList = newChars.map(String.init).joined(separator: " ")
            var steps: [CustomStep] = []
            if !plan.summary.isEmpty { steps.append(.instructions(title: plan.title, text: plan.summary)) }
            for (k, kind) in course.exercises.enumerated() {
                let textSeed = seed &+ UInt64(i) &* 1_000 &+ UInt64(k)
                func generated() -> String {
                    CustomLesson.normalised(course.text(for: kind, lesson: i, layout: layout, seed: textSeed, language: language))
                }
                let title = course.title(for: kind)
                switch kind {
                case .keyIntro:
                    guard !newChars.isEmpty else { continue }
                    var step = CustomStep.keyIntro(keys: keyList)
                    step.title = title
                    steps.append(step)
                case .keyDrill:
                    if introduces && !newChars.isEmpty {
                        var step = CustomStep.keyDrill(keys: keyList, groupSize: min(4, max(2, newChars.count)), repeats: 2,
                                                       mistakeRepeats: 1)
                        step.title = title
                        steps.append(step)
                    } else {
                        let text = generated()
                        if !text.isEmpty { steps.append(.textDrill(text, title: title)) }
                    }
                case .wordDrill, .sentenceDrill, .paragraphDrill:
                    let text = generated()
                    if !text.isEmpty { steps.append(.textDrill(text, title: title)) }
                case .exam:
                    let text = generated()
                    if !text.isEmpty { steps.append(.check(text, title: title)) }
                case .game:
                    continue
                }
            }
            let rules = course.checkRules(lesson: i, goal: goal)
            lessons.append(CustomLesson(title: plan.title, keys: introduces ? keyList : "", steps: steps,
                                        targetSpeed: rules?.speed, targetAccuracy: rules?.accuracy,
                                        notes: String(localized: "From \(course.title), lesson \(i + 1).")))
        }
        if !introduces, !lessons.isEmpty {
            // Every key the copied texts use, so later lessons count as introduced too.
            var seen = Set<Character>()
            let used = lessons.flatMap { $0.steps.filter { $0.kind.isTyped }.map(\.text) }.joined()
                .filter { !$0.isWhitespace && seen.insert($0).inserted }
            lessons[0].keys = used.sorted().map(String.init).joined(separator: " ")
        }
        let keyboard = layout.id.isEmpty ? nil : CourseLayout(id: layout.id, name: layout.name)
        return CustomCourse(title: String(localized: "\(course.tabTitle) (my copy)"), summary: course.summary,
                            keyboard: keyboard, language: language, lessonMinutes: CustomCourse.defaultLessonMinutes,
                            lessons: lessons)
    }
}
