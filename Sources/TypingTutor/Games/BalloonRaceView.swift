import TypingTutorCore
import SwiftUI

/// Balloon Race: type a passage against three pacer balloons set around your own recent speed.
struct BalloonRaceView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var session: TypingSession?
    @Local private var pacers: [Double] = []
    @Local private var result: (place: Int, metrics: SessionMetrics)?
    @Local private var playing = false
    @Local private var askingToLeave = false
    /// The race was paused for the question (not by the player), so staying resumes it.
    @Local private var resumeAfterQuestion = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Balloon Race",
                       about: "Type the passage to fly your balloon to the finish. Three pacers fly at speeds set around your own.") {
                HStack(spacing: 12) {
                    if playing {
                        PauseButton(isPaused: isPaused, action: togglePause)
                        Button("End race", action: requestLeave).buttonStyle(AccentButtonStyle(prominent: false))
                    } else {
                        switcher
                    }
                }
            }
            VStack(spacing: 14) {
                sky
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
                ZStack {
                    if let session, playing {
                        TypingTextView(session: session, fontSize: min(settings.textSize, 24), visibleLines: 3)
                            .frame(maxWidth: .infinity)
                            .padding(18)
                            .blur(radius: session.isPaused ? 9 : 0)
                        KeyCapture(onEvent: handle, onEscape: requestLeave)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if session.isPaused {
                            PausedCard { session.resume() }
                                .scaleEffect(0.85)
                        }
                    } else {
                        card
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .panel(padding: 0)
            }
        }
        .padding(24)
        .leaveConfirmation(isPresented: $askingToLeave, onLeave: endRace, onStay: {
            model.pendingRoute = nil
            if resumeAfterQuestion { session?.resume() }
        })
        .asksBeforeLeaving(model, request: requestLeave)
    }

    private var isPaused: Bool { session?.isPaused == true }

    private func togglePause() {
        guard let session else { return }
        if session.isPaused { session.resume() } else { session.pause() }
    }

    private func endRace() {
        playing = false
        session = nil
        model.followPendingRoute()
    }

    /// Ending a race once typing has started asks first, since it won't be kept.
    private func requestLeave() {
        guard playing, let session, session.isStarted, !session.isFinished else {
            endRace()
            return
        }
        resumeAfterQuestion = !session.isPaused
        session.pause()
        askingToLeave = true
    }

    private func start() {
        let typical = BalloonRace.typicalSpeed(store.data.sessions)
        pacers = BalloonRace.pacerSpeeds(around: typical)
        let text = BalloonRace.passage(language: settings.typingLanguage, layout: model.layout)
        session = TypingSession(text: text, wrapWidth: 52)
        result = nil
        playing = true
    }

    private func handle(_ event: InputEvent) {
        guard let session, playing else { return }
        if session.isPaused {
            if event.isSpace, !askingToLeave { session.resume() }
            return
        }
        if case .character = event { Sounds.keyClick(enabled: settings.keyClick) }
        session.handle(event)
        if session.isFinished {
            playing = false
            let metrics = session.metrics()
            let place = BalloonRace.place(playerTime: metrics.duration, pacers: pacers, characters: session.target.count)
            result = (place, metrics)
            if place == 1 { Sounds.done(enabled: settings.sounds) }
            if !metrics.isTooShort {
                store.addGameScore(GameScore(date: Date(), game: BalloonRace.gameID, score: Int(metrics.netWPM.rounded()), level: place))
            }
        }
    }

    // MARK: - Sky

    private var sky: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in draw(in: &context, size: size, now: timeline.date) }
        }
        .background(LinearGradient(colors: [theme.accent.opacity(theme.palette.isDark ? 0.35 : 0.22),
                                            theme.accent.opacity(theme.palette.isDark ? 0.12 : 0.05)],
                                   startPoint: .top, endPoint: .bottom))
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, now: Date) {
        let p = theme.palette
        let t = now.timeIntervalSinceReferenceDate
        let left: CGFloat = 70, right: CGFloat = size.width - 60
        // Drifting clouds.
        for i in 0..<5 {
            let speed = 8.0 + Double(i) * 3
            let x = CGFloat((t * speed + Double(i) * 230).truncatingRemainder(dividingBy: Double(size.width + 200))) - 100
            let y = CGFloat(30 + (i * 53) % Int(max(size.height - 60, 1)))
            for (dx, dy, r) in [(0.0, 0.0, 22.0), (24.0, -8.0, 26.0), (50.0, 0.0, 20.0)] {
                let rect = CGRect(x: x + dx - r, y: y + dy - r, width: r * 2, height: r * 2)
                context.fill(Circle().path(in: rect), with: .color(Color.white.opacity(p.isDark ? 0.08 : 0.55)))
            }
        }
        // Finish line.
        var finish = Path()
        finish.move(to: CGPoint(x: right, y: 16))
        finish.addLine(to: CGPoint(x: right, y: size.height - 16))
        context.stroke(finish, with: .color(p.textPrimary.opacity(0.35)), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
        context.draw(Text("Finish").font(.system(size: 12, weight: .semibold)).foregroundColor(p.textSecondary),
                     at: CGPoint(x: right, y: 10))

        // Lanes: the player first, then the pacers. Pacers fly on typing time, so they wait during a pause.
        let elapsed = session?.elapsed(at: now) ?? 0
        let characters = session?.target.count ?? 1
        var balloons: [(label: String, progress: Double, color: Color, isPlayer: Bool)] = [
            (String(localized: "You"), session?.progress ?? 0, theme.accent, true),
        ]
        let names = [String(localized: "Easy"), String(localized: "Steady"), String(localized: "Quick")]
        let colors = [FingerColors.base(.ring, dark: p.isDark), FingerColors.base(.middle, dark: p.isDark),
                      FingerColors.base(.pinky, dark: p.isDark)]
        for (i, wpm) in pacers.enumerated() {
            let progress = BalloonRace.pacerProgress(wpm: wpm, elapsed: elapsed, characters: characters)
            balloons.append(("\(names[i % 3]) · \(Int(wpm))", progress, colors[i % 3], false))
        }
        let laneHeight = (size.height - 30) / CGFloat(max(balloons.count, 1))
        for (i, balloon) in balloons.enumerated() {
            let y = 30 + laneHeight * (CGFloat(i) + 0.5)
            let x = left + (right - left) * balloon.progress
            let bob = CGFloat(sin(t * 2 + Double(i))) * 3
            let center = CGPoint(x: x, y: y - 8 + bob)
            // String and basket.
            var line = Path()
            line.move(to: CGPoint(x: center.x, y: center.y + 18))
            line.addLine(to: CGPoint(x: center.x, y: center.y + 28))
            context.stroke(line, with: .color(p.textPrimary.opacity(0.5)), lineWidth: 1.2)
            context.fill(Path(CGRect(x: center.x - 5, y: center.y + 28, width: 10, height: 7)), with: .color(Color.brown.opacity(0.8)))
            let rect = CGRect(x: center.x - 15, y: center.y - 20, width: 30, height: 38)
            context.fill(Ellipse().path(in: rect), with: .color(balloon.color))
            if balloon.isPlayer {
                context.stroke(Ellipse().path(in: rect.insetBy(dx: -3, dy: -3)), with: .color(p.textPrimary), lineWidth: 2)
            }
            context.draw(Text(balloon.label).font(.system(size: 12, weight: balloon.isPlayer ? .bold : .medium))
                            .foregroundColor(p.textPrimary),
                         at: CGPoint(x: 34, y: y), anchor: .center)
        }
    }

    private var card: some View {
        VStack(spacing: 12) {
            if let result {
                let ordinal = [String(localized: "1st"), String(localized: "2nd"), String(localized: "3rd"), String(localized: "4th")]
                Text(result.place == 1 ? String(localized: "You won the race!")
                                       : String(localized: "You finished \(ordinal[min(result.place, 4) - 1])"))
                    .font(.system(size: 22, weight: .bold))
                Text("\(settings.formatSpeed(result.metrics.netWPM)) \(settings.speedUnit.label) · \(String(format: "%.0f", result.metrics.accuracy))% accuracy")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Text("Pacers fly at \(pacerText) WPM").font(.system(size: 17, weight: .semibold))
                Text("Type the passage to fly your balloon to the finish. Three pacers fly at speeds set around your own.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                Text("Their speeds follow your recent sessions, so the race stays close as you improve.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            }
            Button(result == nil ? "Start race" : "Race again") { start() }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(24)
    }

    private var pacerText: String {
        BalloonRace.pacerSpeeds(around: BalloonRace.typicalSpeed(store.data.sessions)).map { String(Int($0)) }
            .joined(separator: " · ")
    }
}
