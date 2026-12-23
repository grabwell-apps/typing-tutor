import TypingTutorCore
import SwiftUI

struct ResultsView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let run: RunContext
    @Local private var certificateRecord: SessionRecord?

    var body: some View {
        content
            .sheet(item: $certificateRecord) { CertificateSheet(record: $0) }
    }

    @ViewBuilder private var content: some View {
        if run.hidesResults, run.record != nil {
            hiddenResults
        } else if let record = run.record {
            let m = record.metrics
            // Fits the page without scrolling: banner and tiles across, then the coach's note with the time savings
            // (after a test) or the tips (after a lesson) beside it.
            VStack(spacing: 12) {
                banner(record)
                if run.finishedEarly {
                    Label("Finished early: your speed and accuracy were well above target, so this drill counts as done.",
                          systemImage: "sparkles")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.palette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .panel(padding: 12)
                }

                if m.isTooShort {
                    Text("That was too short to score. Type a little longer to get your results.")
                        .font(.system(size: 15))
                        .foregroundStyle(theme.palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .panel()
                } else {
                    ResultScoreCards(metrics: m, goalAccuracy: goalAccuracy)
                    coachingRow(metrics: m)
                }

                actions
            }
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    /// "Lesson complete" when this run finished the lesson's last step; otherwise how the check or test went.
    @ViewBuilder private func banner(_ record: SessionRecord) -> some View {
        if record.stoppedAt != nil {
            InterruptedBanner(stoppedAt: record.stoppedAt)
        } else if run.completedLesson, let course = run.course, let lesson = run.lesson {
            let c = Course.with(course)
            LessonCompleteBanner(keys: c.newCharacters(lesson: lesson, layout: model.layout, language: settings.typingLanguage),
                                 hasNext: lesson + 1 < c.lessons.count)
        } else if run.completedLesson, let own = model.customLesson(of: run, store: store) {
            LessonCompleteBanner(keys: own.course.lessonKeys(own.lesson),
                                 hasNext: own.course.lessons.indices.contains {
                                     $0 > own.lesson && own.course.firstUsableStep(lesson: $0) != nil
                                 })
        } else if let passed = record.passed {
            if run.kind == .test {
                TestPassBanner(passed: passed, failureText: passed ? nil : failureText)
            } else {
                checkBanner(passed: passed)
            }
        }
    }

    private func checkBanner(passed: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: passed ? "checkmark.seal.fill" : "arrow.counterclockwise.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(passed ? theme.palette.success : theme.palette.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text(passed ? "Lesson check passed" : "Not quite there yet")
                    .font(.system(size: 17, weight: .semibold))
                Text(verbatim: passed ? passedCheckText : failureText)
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
        }
        .foregroundStyle(theme.palette.textPrimary)
        .panel(padding: 16)
    }

    /// A lesson counts as complete once all its steps are done, so a passed check says what's left.
    private var passedCheckText: String {
        guard let course = run.course, let lesson = run.lesson else {
            return String(localized: "This lesson is complete. On to the next one!")
        }
        let left = model.stepsLeft(course: course, lesson: lesson, store: store)
        let hasNext = lesson + 1 < Course.with(course).lessons.count
        if left == 0 {
            return hasNext ? String(localized: "This lesson is complete. On to the next one!")
                           : String(localized: "This lesson is complete.")
        }
        return hasNext ? String(localized: "The next lesson is open. Steps left in this lesson: \(left).")
                       : String(localized: "Steps left in this lesson: \(left).")
    }

    /// "Don't show results": the test is saved, and only that is said.
    private var hiddenResults: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle").font(.system(size: 40)).foregroundStyle(theme.accent)
                Text("Test finished").font(.system(size: 22, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                Text("The result is saved in Statistics. It isn't shown here because this test was set not to show results.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 460)
            }
            .frame(maxWidth: .infinity)
            .panel(padding: 28)
            HStack {
                Spacer()
                Button("Close") { model.endRun() }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .frame(maxWidth: 860)
        .frame(maxWidth: .infinity)
    }

    /// Says which rules the lesson check missed.
    private var failureText: String {
        let accuracy = Int(run.requiredAccuracy ?? 0)
        let netSpeed = "\(settings.formatSpeed(run.requiredSpeed ?? 0)) \(settings.speedUnit.label)"
        let speed = run.passMarkUsesGrossSpeed ? String(localized: "\(netSpeed) gross speed") : netSpeed
        let need = run.requiresEvenRhythm
            ? String(localized: "You need \(accuracy)% accuracy and \(speed), with an even rhythm.")
            : String(localized: "You need \(accuracy)% accuracy and \(speed).")
        let missed = run.checkResult?.missed ?? []
        if missed == [.rhythm] {
            return String(localized: "Speed and accuracy were fine, but the rhythm was uneven. Aim for the same pace on every key, even if it's a little slower.")
        }
        if missed.contains(.tooShort) { return need + " " + String(localized: "This run was too short to check.") }
        return need + " " + String(localized: "Try once more at a calm pace.")
    }

    /// For a course of the user's own: the lesson's accuracy goal, or nil inside when it has none. Nil outside
    /// for everything else, which uses the goal level from Settings.
    private var goalAccuracy: Double?? {
        guard let own = model.customLesson(of: run, store: store) else { return nil }
        return .some(own.course.goals(lesson: own.lesson)?.accuracy)
    }

    static func duration(minutes: Double) -> String {
        TimeSavingsCard.duration(minutes: minutes)
    }

    /// The coach's note, which follows a failed check; keys and pairs to watch. Beside it: the time savings after a
    /// test, or the lower-goal tip after a lesson.
    private func coachingRow(metrics m: SessionMetrics) -> some View {
        let keys = Feedback.keysToWatch(run.session.keyStats)
        let pairs = Feedback.pairsToWatch(run.session.bigramStats)
        // A course of the user's own sets its goals in the course, so Settings' goal level doesn't apply.
        let ownCourse = run.customCourseID != nil
        let canRaiseGoal = !ownCourse && settings.goal != .expert && run.record?.passed != false
        let goal = (goalAccuracy ?? nil) ?? settings.goal.accuracy
        let note = run.interruptedAt != nil
            ? Feedback.interruptedNote(m, stoppedAt: run.interruptedAt, goal: goal)
            : Feedback.comment(accuracy: m.accuracy, goal: goal, netWPM: m.netWPM,
                               check: run.checkResult, canRaiseGoal: canRaiseGoal)
        let tips = run.kind == .lesson && !ownCourse ? [model.lowerGoalTip(store: store, settings: settings)].compactMap { $0 } : []
        let openSettings: () -> Void = {
            model.endRun()
            model.route = .settings
        }
        return HStack(alignment: .top, spacing: 14) {
            CoachNoteCard(note: note, keys: keys, pairs: pairs,
                          reviewKeys: { model.reviewKeysToWatch(keys, settings: settings) })
            if run.kind == .test {
                if TimeSavingsCard.hasEstimate(m, settings: settings) {
                    TimeSavingsCard(metrics: m).frame(width: 360)
                }
            } else if !tips.isEmpty {
                CoachTipsCard(tips: tips, openSettings: openSettings).frame(width: 360)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button("Close") { model.endRun() }
                .buttonStyle(AccentButtonStyle(prominent: false))
            Spacer()
            if run.kind == .test, let record = run.record, !record.metrics.isTooShort, record.stoppedAt == nil {
                Button {
                    certificateRecord = record
                } label: {
                    Label("Certificate", systemImage: "rosette")
                }
                .buttonStyle(AccentButtonStyle(prominent: false))
            }
            Button("Try again") { model.retry() }
                .buttonStyle(AccentButtonStyle(prominent: false))
                .keyboardShortcut("r", modifiers: [.command])
            if let next = model.customNext(after: run, store: store) {
                Button(next.label) { model.startCustomNext(next, after: run, store: store, settings: settings) }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
            if let id = run.bookID, let page = run.bookPage, let book = Book.with(id: id), let next = book.page(after: page) {
                Button(next.chapter == page.chapter ? "Next page" : "Next chapter") {
                    model.startBookPage(book, next)
                }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
            if let course = run.course, let next = model.nextExercise(after: run), run.record?.passed != false {
                Button("Next: \(Course.with(course).title(for: next.kind))") {
                    model.startLesson(course, next.lesson, next.kind, settings: settings, store: store)
                }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

struct KeyCap: View {
    @Environment(\.theme) private var theme
    let text: String
    var highlighted = false

    var body: some View {
        (text == " " ? Text("space") : Text(verbatim: text))
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .frame(minWidth: 30, minHeight: 30)
            .padding(.horizontal, 4)
            .foregroundStyle(highlighted ? Color.white : theme.palette.keyText)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(highlighted ? theme.accent : theme.palette.key))
            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(highlighted ? theme.accent : theme.palette.keyStroke))
    }
}
