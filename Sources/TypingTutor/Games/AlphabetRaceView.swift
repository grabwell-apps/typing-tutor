import TypingTutorCore
import SwiftUI

/// Alphabet Race: pop the letter bubbles in alphabetical order, as fast as you can.
struct AlphabetRaceView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var race: AlphabetRace?
    @Local private var playing = false
    @Local private var saved = false
    @Local private var popTimes: [Int: Date] = [:]
    @Local private var wrongAt: Date?
    @Local private var lastTime: TimeInterval?
    @Local private var askingToLeave = false
    /// The race was paused for the question (not by the player), so staying resumes it.
    @Local private var resumeAfterQuestion = false
    @AppStorage("alphabetBackward") private var backward = false

    private var direction: AlphabetRace.Direction { backward ? .backward : .forward }
    private var scoreID: String { AlphabetRace.scoreID(direction: direction, language: settings.typingLanguage) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Alphabet Race",
                       about: "Type the alphabet in order as fast as you can. Each wrong key adds a second.") {
                HStack(spacing: 12) {
                    if playing {
                        PauseButton(isPaused: isPaused, action: togglePause)
                        Button("End race", action: requestLeave).buttonStyle(AccentButtonStyle(prominent: false))
                    } else {
                        switcher
                    }
                }
            }
            HStack(alignment: .top, spacing: 16) {
                playfield
                sidePanel.frame(width: 240)
            }
        }
        .padding(24)
        .leaveConfirmation(isPresented: $askingToLeave, onLeave: {
            playing = false
            model.followPendingRoute()
        }, onStay: {
            model.pendingRoute = nil
            if resumeAfterQuestion { race?.resume(at: Date()) }
        })
        .asksBeforeLeaving(model, request: requestLeave)
    }

    private var isPaused: Bool { race?.isPaused == true }

    private func togglePause() {
        if isPaused { race?.resume(at: Date()) } else { race?.pause(at: Date()) }
    }

    /// Ending a race once the clock runs asks first, since its time won't be kept.
    private func requestLeave() {
        guard playing, race?.startedAt != nil, race?.isFinished == false else {
            playing = false
            model.followPendingRoute()
            return
        }
        resumeAfterQuestion = !isPaused
        race?.pause(at: Date())
        askingToLeave = true
    }

    private func start() {
        let letters = AlphabetRace.alphabet(for: settings.typingLanguage, layout: model.layout)
        race = AlphabetRace(letters: letters, direction: direction)
        popTimes = [:]
        wrongAt = nil
        saved = false
        lastTime = nil
        playing = true
    }

    private func handle(_ event: InputEvent) {
        if isPaused {
            if event.isSpace, !askingToLeave { race?.resume(at: Date()) }
            return
        }
        guard playing, var current = race, case .character(let c) = event else { return }
        Sounds.keyClick(enabled: settings.keyClick)
        let now = Date()
        let index = current.next
        switch current.press(c, at: now) {
        case .correct:
            popTimes[index] = now
        case .wrong:
            wrongAt = now
            Sounds.error(enabled: settings.sounds)
        case .ignored:
            break
        }
        race = current
        if current.isFinished && !saved {
            saved = true
            playing = false
            lastTime = current.time(at: now)
            Sounds.done(enabled: settings.sounds)
            store.addGameScore(GameScore(date: now, game: scoreID, score: current.scoreCentiseconds(at: now), level: current.mistakes))
        }
    }

    // MARK: - Playfield

    private var playfield: some View {
        ZStack {
            TimelineView(.animation) { timeline in
                Canvas { context, size in draw(in: &context, size: size, now: timeline.date) }
            }
            .background(theme.accent.opacity(theme.palette.isDark ? 0.16 : 0.07))
            .blur(radius: playing && isPaused ? 8 : 0)

            if playing {
                KeyCapture(onEvent: handle, onEscape: requestLeave)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if isPaused { PausedCard { race?.resume(at: Date()) } }
            } else {
                card
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, now: Date) {
        guard let race else { return }
        let p = theme.palette
        let inset: CGFloat = 46
        let radius: CGFloat = min(34, size.width / 22)
        // A brief shake after a wrong key.
        let shake: CGFloat = wrongAt.map { now.timeIntervalSince($0) < 0.25 ? CGFloat(sin(now.timeIntervalSince($0) * 80) * 6) : 0 } ?? 0
        for (i, letter) in race.letters.enumerated() {
            let pos = race.positions[i]
            let center = CGPoint(x: inset + pos.x * (size.width - inset * 2) + shake,
                                 y: inset + pos.y * (size.height - inset * 2))
            if let popped = popTimes[i] {
                // A ring that widens and fades where the bubble was.
                let age = now.timeIntervalSince(popped)
                guard age < 0.45 else { continue }
                let r = radius * (1 + age * 1.6)
                context.stroke(Circle().path(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                               with: .color(theme.accent.opacity(0.6 * (1 - age / 0.45))), lineWidth: 3)
                continue
            }
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            let finger = model.layout.location(of: letter).flatMap { PhysicalKeyboard.key(forCode: $0.code)?.finger.kind }
            let fill = finger.map { FingerColors.base($0, dark: p.isDark) } ?? p.raised
            context.fill(Circle().path(in: rect), with: .color(settings.fingerColors ? fill.opacity(0.55) : p.raised))
            context.stroke(Circle().path(in: rect), with: .color(Color.white.opacity(0.7)), lineWidth: 2)
            context.draw(Text(String(letter)).font(.system(size: radius * 0.95, weight: .semibold, design: .rounded))
                            .foregroundColor(p.textPrimary),
                         at: center)
        }
    }

    private var card: some View {
        VStack(spacing: 14) {
            if let lastTime, let race, race.isFinished {
                Text("Finished in \(String(format: "%.2f", lastTime)) s").font(.system(size: 26, weight: .bold))
                Text(race.mistakes == 0 ? String(localized: "No mistakes. Clean run!")
                                        : String(localized: "\(race.mistakes) wrong keys added \(race.mistakes) s."))
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Image(systemName: "textformat.abc").font(.system(size: 40)).foregroundStyle(theme.accent)
                (backward ? Text("Type every letter from z to a") : Text("Type every letter from a to z"))
                    .font(.system(size: 20, weight: .semibold))
                Text("Type the alphabet in order as fast as you can. Each wrong key adds a second.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 380)
                Text("The clock starts with your first letter. Keep your fingers on the home row and reach for each key.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 380)
            }
            Picker("Direction", selection: $backward) {
                Text("a to z").tag(false)
                Text("z to a").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)
            Button(race?.isFinished == true ? "Race again" : "Start") { start() }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(28)
        .background(theme.palette.panel.opacity(0.95), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Side panel

    private var sidePanel: some View {
        TimelineView(.periodic(from: .now, by: 0.05)) { timeline in
            VStack(alignment: .leading, spacing: 12) {
                stat("Time", String(format: "%.2f s", race?.time(at: timeline.date) ?? 0))
                stat("Next letter", race?.nextLetter.map { String($0) } ?? "–")
                stat("Wrong keys", "\(race?.mistakes ?? 0)")
                Divider().overlay(theme.palette.panelStroke)
                TopScoresList(game: scoreID, title: "Best times", emptyText: "No times yet.", order: .lowestFirst,
                              format: { String(format: "%.2f s", Double($0) / 100) })
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .panel(padding: 18)
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
        }
    }
}
