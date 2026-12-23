import Combine
import TypingTutorCore
import SwiftUI

/// The typing screen used by lessons, tests and reviews.
struct RunView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let run: RunContext

    @Local private var flash: (code: UInt16, correct: Bool)?
    @Local private var lastKeyCode: UInt16?
    /// An accent key is down and waits for the letter.
    @Local private var composing = false
    @Local private var now = Date()
    /// When the last key was pressed (or the exercise opened), for delayed key hints.
    @Local private var lastKeyAt = Date()
    @Local private var lastKeyWrong = false
    /// "Leave this exercise?" is showing.
    @Local private var askingToLeave = false
    /// "Stop this test?" is showing (a typing test closed partway).
    @Local private var askingToStopTest = false
    /// The run was paused for the question (not by the learner), so "Keep typing" resumes it.
    @Local private var resumeAfterQuestion = false
    private let ticker = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            header
            if run.record != nil {
                ResultsView(run: run)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if let step = run.customStep, step.showsPage {
                CustomStepPage(run: run, step: step)
            } else {
                typingArea
            }
        }
        .padding(24)
        .onReceive(ticker) { date in
            now = date
            if run.session.tick(at: date) { model.complete(run, store: store, settings: settings) }
        }
        .animation(.easeInOut(duration: 0.25), value: run.record != nil)
        .animation(.easeInOut(duration: 0.2), value: run.session.isPaused)
        .leaveConfirmation(isPresented: $askingToLeave, onLeave: { model.endRun() }, onStay: {
            model.pendingRoute = nil
            if resumeAfterQuestion { resume() }
        })
        .alert("Stop this test?", isPresented: $askingToStopTest) {
            Button("Stop and see results") {
                model.pendingRoute = nil
                model.interruptTest(run, store: store, settings: settings)
            }
            Button("Leave without saving", role: .destructive) { model.endRun() }
            Button("Keep typing", role: .cancel) {
                model.pendingRoute = nil
                if resumeAfterQuestion { resume() }
            }
        } message: {
            Text("A stopped test is kept in your completed tests as interrupted. It doesn't count in your statistics.")
        }
        .asksBeforeLeaving(model, request: requestClose)
    }

    // MARK: - Pause and leave

    /// Closing partway through asks first: what was typed would be lost. Before the first key or after the end it
    /// just closes.
    private func requestClose() {
        let session = run.session
        guard run.record == nil, session.isStarted, !session.isFinished else {
            model.endRun()
            return
        }
        resumeAfterQuestion = !session.isPaused
        session.pause()
        if run.kind == .test, !run.isPreview { askingToStopTest = true } else { askingToLeave = true }
    }

    private var canPause: Bool {
        run.record == nil && run.session.isStarted && !run.session.isFinished
    }

    private func togglePause() {
        if run.session.isPaused { resume() } else if canPause { run.session.pause() }
    }

    private func resume() {
        run.session.resume()
        lastKeyAt = Date()
        now = lastKeyAt
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Button {
                requestClose()
            } label: {
                Label("Close", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 30, height: 30)
                    .background(theme.palette.raised, in: Circle())
                    .overlay(Circle().strokeBorder(theme.palette.panelStroke))
            }
            .buttonStyle(.plain)
            .foregroundStyle(theme.palette.textSecondary)
            .help("Close (Esc)")

            VStack(alignment: .leading, spacing: 2) {
                Text(run.title).font(.system(size: 20, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                Text(run.subtitle).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            if let course = run.course, let lesson = run.lesson, let kind = run.exercise {
                ExerciseSteps(course: Course.with(course), lesson: lesson, current: kind)
            }
            if let step = run.customStep { CustomStepDots(run: run, step: step) }
        }
    }

    /// The typing row's least height: the text panel or the progress panel, whichever is taller.
    private var typingRowMinHeight: CGFloat { max(settings.textSize * 8 + 56, 370) }

    /// The keyboard takes what the typing row leaves, so at the smallest window size it shrinks instead of pushing
    /// the screen past the window's edges.
    private var typingArea: some View {
        GeometryReader { geo in
            typingStack(keyboardHeight: max(160, geo.size.height - typingRowMinHeight - 16))
        }
    }

    private func typingStack(keyboardHeight: CGFloat) -> some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                ZStack(alignment: .topLeading) {
                    if run.introActive {
                        KeyIntroCard(run: run, layout: model.layout, onSkip: { run.introStep = run.introKeys.count })
                    } else {
                        TypingTextView(session: run.session, fontSize: settings.textSize)
                            .padding(.vertical, 8)
                            .blur(radius: run.session.isPaused ? 9 : 0)
                    }
                    KeyCapture(
                        onEvent: { event in
                            if run.session.isPaused {
                                // Paused: only Space does anything, and it resumes.
                                if event.isSpace, !askingToLeave { resume() }
                                return
                            }
                            run.introActive ? handleIntro(event) : handle(event)
                        },
                        onKeyDown: { lastKeyCode = $0 },
                        onEscape: { requestClose() },
                        onComposing: { composing = $0 }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if run.session.isPaused {
                        PausedCard(onResume: resume)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: settings.textSize * 8, alignment: .topLeading)
                .panel(padding: 28)
                .overlay(alignment: .bottom) {
                    if run.session.isPaused {
                        EmptyView()
                    } else if canFinishEarly {
                        finishEarlyBanner.padding(.bottom, 12)
                    } else if run.usedNumberRow && run.record == nil {
                        Label("Use the number pad on the right of the keyboard: this course trains the keypad.",
                              systemImage: "number.square")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.palette.textSecondary)
                            .padding(.bottom, 14)
                    } else if !run.session.isStarted && !run.introActive {
                        VStack(spacing: 3) {
                            if let plannedTime {
                                Text(verbatim: plannedTime).font(.system(size: 13, weight: .medium))
                            }
                            Text(run.session.allowBackspace ? "Start typing when you're ready: the clock starts with your first key."
                                 : "Start typing when you're ready. Backspace is turned off for this test.")
                        }
                        .font(.system(size: 13))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(theme.palette.textSecondary)
                        .padding(.bottom, 14)
                    }
                }

                LiveStatsPanel(run: run, now: now, canPause: canPause, onTogglePause: togglePause)
                    .frame(width: 210)
            }
            if settings.showKeyboard {
                VStack(spacing: 10) {
                    if run.usesKeypad {
                        NumpadView(layout: model.layout, mode: .guide(next: guideCharacter, flash: flash), maxWidth: 230)
                        KeypadFingerHint(layout: model.layout, next: guideCharacter)
                    } else {
                        KeyboardView(layout: model.layout, mode: .guide(next: guideCharacter, flash: flash), composing: composing)
                        FingerHint(layout: model.layout, next: guideCharacter, composing: composing)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: max(0, keyboardHeight - 36))
                .panel(padding: 18)
            }
        }
    }

    /// The key the on-screen keyboard points at: the intro key, or the next character to type once the
    /// key-hint delay has passed.
    private var guideCharacter: Character? {
        if run.introActive { return run.introKeys[run.introStep] }
        let waited = now.timeIntervalSince(lastKeyAt)
        return settings.keyHintDelay.showsHint(secondsSinceLastKey: waited, lastKeyWasWrong: lastKeyWrong)
            ? run.session.expected : nil
    }

    private func handleIntro(_ event: InputEvent) {
        guard case .character(let c) = event, run.introActive else { return }
        let correct = c == run.introKeys[run.introStep]
        Sounds.keyClick(enabled: settings.keyClick)
        if let code = lastKeyCode {
            flash = (code, correct)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { flash = nil }
        }
        if correct {
            run.introMiss = nil
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { run.introStep += 1 }
        } else {
            run.introMiss = c
            Sounds.error(enabled: settings.sounds)
        }
    }

    // MARK: - Planned time

    /// "About 3 min at your usual speed", from the text's length and the user's recent speed; nil for timed runs,
    /// whose length is the time limit.
    private var plannedTime: String? {
        let session = run.session
        guard session.timeLimit == nil, !session.target.isEmpty else { return nil }
        let speed = max(8, BalloonRace.typicalSpeed(store.data.sessions))
        let minutes = Double(session.target.count) / 5 / speed
        if minutes < 1 { return String(localized: "Under a minute at your usual speed.") }
        let time = DurationText.minutes(minutes, wide: true)
        return mayFinishEarly ? String(localized: "About \(time) at your usual speed, less if you do well.")
            : String(localized: "About \(time) at your usual speed.")
    }

    /// Drills that offer "Finish now" once well above target.
    private var mayFinishEarly: Bool {
        settings.adaptiveLength && run.kind == .lesson && !run.isExam && run.exercise != .keyIntro
    }

    // MARK: - Adaptive length

    /// Offer to end a drill early once half of it is done with speed and accuracy well above target.
    private var canFinishEarly: Bool {
        guard settings.adaptiveLength, run.kind == .lesson, !run.isExam, run.exercise != .keyIntro,
              run.record == nil else { return false }
        let session = run.session
        let m = session.metrics(at: now)
        guard session.progress >= 0.5, m.keystrokes >= 40 else { return false }
        let speedTarget = run.course.flatMap { course in run.lesson.map { Course.with(course).requiredSpeed(lesson: $0) * settings.goal.speedFactor } } ?? 15
        let accuracyGoal = run.course.map { Course.with($0).requiredAccuracy(goal: settings.goal.accuracy) } ?? settings.goal.accuracy
        return m.accuracy >= min(99.5, accuracyGoal + 3) && m.netWPM >= speedTarget * 1.3
    }

    private var finishEarlyBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles").foregroundStyle(theme.accent)
            Text("Excellent: you're well above target. You can finish this drill now.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.palette.textPrimary)
            Button("Finish now") { model.finishEarly(run, store: store, settings: settings) }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.return, modifiers: .command)
                .help("Finish now (⌘Return)")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(theme.palette.raised, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.accent.opacity(0.5)))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func handle(_ event: InputEvent) {
        let session = run.session
        if run.usesKeypad, case .character(let c) = event, c.isNumber, let code = lastKeyCode,
           NumericKeypad.key(forCode: code) == nil {
            run.usedNumberRow = true
        }
        session.handle(event)
        lastKeyAt = Date()
        now = lastKeyAt
        if case .character = event { lastKeyWrong = !session.lastInput.correct }
        if case .character = event { Sounds.keyClick(enabled: settings.keyClick) }
        if case .character = event, let code = lastKeyCode {
            let correct = session.lastInput.correct
            if !correct { Sounds.error(enabled: settings.sounds) }
            flash = (code, correct)
            let id = session.lastInput.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                if session.lastInput.id == id { flash = nil }
            }
        }
        if session.isFinished { model.complete(run, store: store, settings: settings) }
    }
}

/// One dot per exercise, showing where this exercise sits in its lesson.
struct ExerciseSteps: View {
    @Environment(\.theme) private var theme
    @Environment(DataStore.self) private var store
    let course: Course
    let lesson: Int
    let current: ExerciseKind

    var body: some View {
        HStack(spacing: 6) {
            ForEach(course.exercises, id: \.self) { kind in
                let done = store.isComplete(ExerciseRef(course: course.id, lesson: lesson, kind: kind))
                Capsule()
                    .fill(kind == current ? theme.accent : (done ? theme.accent.opacity(0.45) : theme.palette.grid))
                    .frame(width: kind == current ? 26 : 14, height: 8)
                    .help(course.title(for: kind))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Exercise \((course.exercises.firstIndex(of: current) ?? 0) + 1) of \(course.exercises.count)")
    }
}

/// Live numbers while typing, in the spirit of a progress side panel.
struct LiveStatsPanel: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let run: RunContext
    let now: Date
    var canPause = false
    var onTogglePause: () -> Void = {}

    var body: some View {
        let session = run.session
        let m = session.metrics(at: now)
        VStack(alignment: .leading, spacing: 16) {
            Text("Your progress").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
            stat(title: "Time", value: timeText(session: session))
            if !run.hidesResults {
                stat(title: "Speed (\(settings.speedUnit.label))", value: m.keystrokes >= 3 ? settings.formatSpeed(m.netWPM) : "–")
                stat(title: "Accuracy", value: m.keystrokes > 0 ? String(format: "%.0f%%", m.accuracy) : "–")
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Completed").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                ProgressView(value: session.progress)
                    .tint(theme.accent)
            }
            PauseButton(isPaused: session.isPaused, action: onTogglePause)
                .disabled(!session.isPaused && !canPause)
            if let acc = run.requiredAccuracy, let speed = run.requiredSpeed {
                Divider().overlay(theme.palette.panelStroke)
                VStack(alignment: .leading, spacing: 4) {
                    Text("To pass").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                    Text("\(Int(acc))% accuracy").font(.system(size: 13))
                    Text("\(settings.formatSpeed(speed)) \(settings.speedUnit.label)").font(.system(size: 13))
                    if run.requiresEvenRhythm { Text("An even rhythm").font(.system(size: 13)) }
                }
                .foregroundStyle(theme.palette.textPrimary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel(padding: 18)
    }

    private func timeText(session: TypingSession) -> String {
        if let limit = session.timeLimit {
            let left = max(0, limit - session.elapsed(at: now))
            return String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)
        }
        let t = session.elapsed(at: now)
        return String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
    }

    private func stat(title: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
                .contentTransition(.numericText())
        }
    }
}
