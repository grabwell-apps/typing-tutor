import Combine
import TypingTutorCore
import SwiftUI

/// A timed Bubble Pop round: the game step that ends each junior lesson (only the keys learned so far),
/// or a Custom Review game (the keys being reviewed). Escaped bubbles don't end the round; finishing
/// the round completes a lesson step.
struct LessonGameView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let run: RunContext

    @Local private var game = BubbleGame()
    @Local private var handledEnd = false
    @Local private var askingToLeave = false
    /// The round was paused for the question (not by the player), so staying resumes it.
    @Local private var resumeAfterQuestion = false
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 16) {
            header
            HStack(alignment: .top, spacing: 16) {
                ZStack {
                    BubbleField(game: game)
                        .blur(radius: game.isPaused ? 6 : 0)
                    if game.state == .playing {
                        KeyCapture(onEvent: { event in
                            if game.isPaused {
                                if event.isSpace, !askingToLeave { game.resume() }
                                return
                            }
                            if case .character(let c) = event { Sounds.keyClick(enabled: settings.keyClick); game.type(c) }
                        }, onEscape: { game.stop() })
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if game.isPaused { PausedCard { game.resume() } }
                    } else {
                        card
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                sidePanel.frame(width: 220)
            }
        }
        .padding(24)
        .onReceive(ticker) { now in
            game.tick(now)
            if game.state == .over && !handledEnd {
                handledEnd = true
                if game.finishedRound { model.completeGame(run, store: store, settings: settings) }
            }
        }
        .leaveConfirmation(isPresented: $askingToLeave, onLeave: { model.endRun() }, onStay: {
            model.pendingRoute = nil
            if resumeAfterQuestion { game.resume() }
        })
        .asksBeforeLeaving(model, request: requestClose)
    }

    /// Leaving mid-round asks first; before the round starts or after it ends, the × just closes.
    private func requestClose() {
        guard game.state == .playing else {
            model.endRun()
            return
        }
        resumeAfterQuestion = !game.isPaused
        game.pause()
        askingToLeave = true
    }

    private var isLessonStep: Bool { run.course != nil }

    private var roundLength: String {
        DurationText.seconds(run.gameSeconds, wide: true)
    }

    private func start() {
        handledEnd = false
        game.start(characters: run.gameCharacters, timeLimit: run.gameSeconds)
    }

    // MARK: - Header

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
            .keyboardShortcut(game.state == .playing ? nil : .cancelAction)
            .help("Close (Esc)")

            VStack(alignment: .leading, spacing: 2) {
                Text(run.title).font(.system(size: 20, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                Text(run.subtitle).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            if let course = run.course, let lesson = run.lesson {
                ExerciseSteps(course: Course.with(course), lesson: lesson, current: .game)
            }
        }
    }

    // MARK: - Cards

    @ViewBuilder private var card: some View {
        VStack(spacing: 14) {
            switch game.state {
            case .ready:
                Image(systemName: "circle.hexagongrid.fill").font(.system(size: 36)).foregroundStyle(theme.accent)
                Text("Bubble Pop").font(.system(size: 24, weight: .bold))
                Text(isLessonStep
                     ? "Pop as many bubbles as you can in \(roundLength). Only keys you've learned appear, and this lesson's new keys come up most."
                     : "Pop as many bubbles as you can in \(roundLength). The keys you're reviewing come up most.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
                Button("Start", action: start)
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            case .over where game.finishedRound:
                Image(systemName: "party.popper.fill").font(.system(size: 34)).foregroundStyle(theme.accent)
                Text("Time's up!").font(.system(size: 24, weight: .bold))
                Text("Bubbles popped: \(game.popped) · Score \(game.score)")
                    .font(.system(size: 15, weight: .medium))
                Text(cheer).font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 10) {
                    Button("Play again", action: start).buttonStyle(AccentButtonStyle(prominent: false))
                    if !isLessonStep {
                        Button("Done") { model.endRun() }
                            .buttonStyle(AccentButtonStyle())
                            .keyboardShortcut(.defaultAction)
                    } else if let next = model.nextExercise(after: run), let course = run.course {
                        Button(next.lesson == run.lesson ? "Next: \(Course.with(course).title(for: next.kind))" : "Next lesson") {
                            model.selectedLesson = next.lesson
                            model.startLesson(course, next.lesson, next.kind, settings: settings, store: store)
                        }
                        .buttonStyle(AccentButtonStyle())
                        .keyboardShortcut(.defaultAction)
                    } else {
                        Button("Back to lessons") { model.endRun() }
                            .buttonStyle(AccentButtonStyle())
                            .keyboardShortcut(.defaultAction)
                    }
                }
            case .over, .playing:
                Text("Round stopped").font(.system(size: 24, weight: .bold))
                Text(isLessonStep ? "Play the full minute to finish this step." : "Esc stopped the round early.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 10) {
                    Button(isLessonStep ? "Back to lessons" : "Done") { model.endRun() }
                        .buttonStyle(AccentButtonStyle(prominent: false))
                    Button("Play again", action: start)
                        .buttonStyle(AccentButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(28)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
    }

    private var cheer: String {
        switch game.popped {
        case 45...: return String(localized: "Lightning fingers! Those keys are yours now.")
        case 25...: return String(localized: "Great popping. Your fingers know where to go.")
        default: return String(localized: "Nice work. Every round makes your fingers quicker.")
        }
    }

    // MARK: - Side panel

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            stat("Time left", timeText)
            stat("Popped", "\(game.popped)")
            stat("Score", "\(game.score)")
            VStack(alignment: .leading, spacing: 2) {
                Text("Escaped").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                Text("\(game.misses)").font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(theme.palette.textPrimary)
            }
            Divider().overlay(theme.palette.panelStroke)
            if game.state == .playing {
                PauseButton(isPaused: game.isPaused) { game.togglePause() }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Keys in this round").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                Text(roundKeys)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel(padding: 18)
    }

    private var timeText: String {
        let left = Int((game.timeLeft ?? run.gameSeconds).rounded(.up))
        return String(format: "%d:%02d", left / 60, left % 60)
    }

    /// Each round character once, in a stable order.
    private var roundKeys: String {
        var seen = Set<Character>()
        return run.gameCharacters.filter { seen.insert($0).inserted }.sorted().map(String.init).joined(separator: " ")
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
                .contentTransition(.numericText())
        }
    }
}
