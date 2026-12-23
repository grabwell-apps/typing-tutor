import Combine
import TypingTutorCore
import SwiftUI

struct WordRainView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var game = WordRainGame()
    @Local private var saved = false
    @Local private var now = Date()
    /// Minutes per round; 0 is no limit, so a round ends only when five words land.
    @AppStorage("wordRainMinutes") private var minutes = 0
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Word Rain",
                       about: "Type each word before it lands. Space clears your typing. Five landings and the game is over.") {
                HStack(spacing: 12) {
                    if game.state == .playing {
                        PauseButton(isPaused: game.isPaused) { game.togglePause() }
                        Button("End game") { game.stop() }.buttonStyle(AccentButtonStyle(prominent: false))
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
        .onReceive(ticker) { date in
            now = date
            game.tick(date)
            if game.state == .over && !saved {
                saved = true
                if game.score > 0 {
                    store.addGameScore(GameScore(date: Date(), game: WordRainGame.gameID, score: game.score, level: game.level))
                }
            }
        }
    }

    private var playfield: some View {
        let accent = theme.accent
        let golden = FingerColors.base(.pinky, dark: theme.palette.isDark)
        let p = theme.palette
        return ZStack(alignment: .bottom) {
            Canvas { context, size in
                let groundY = size.height - 70
                let fontSize: CGFloat = 20
                let charWidth = fontSize * 0.62
                for drop in game.drops {
                    let width = CGFloat(drop.word.count) * charWidth + 26
                    let center = CGPoint(x: drop.x * size.width, y: drop.y * groundY)
                    let rect = CGRect(x: center.x - width / 2, y: center.y - 18, width: width, height: 36)
                    let pill = Capsule().path(in: rect)
                    let targeted = !game.input.isEmpty && drop.word.typingHasPrefix(game.input)
                    context.fill(pill, with: .color(drop.golden ? golden.opacity(0.25) : p.panel))
                    context.stroke(pill, with: .color(targeted ? accent : (drop.golden ? golden : p.panelStroke)),
                                   lineWidth: targeted ? 2.5 : 1.5)
                    // Typed part of a targeted word in the accent colour, the rest in normal ink.
                    let typed = targeted ? String(drop.word.prefix(game.input.count)) : ""
                    let rest = String(drop.word.dropFirst(typed.count))
                    let label = Text(typed).foregroundColor(accent).fontWeight(.bold)
                        + Text(rest).foregroundColor(p.textPrimary)
                    context.draw(label.font(.system(size: fontSize, weight: .medium, design: .monospaced)), at: center)
                }
                for burst in game.bursts {
                    let age = Date().timeIntervalSince(burst.date)
                    context.opacity = max(0, 1 - age / 0.7)
                    let point = CGPoint(x: burst.x * size.width, y: burst.y * groundY - age * 50)
                    context.draw(Text("+\(burst.points)").font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundColor(accent), at: point)
                    context.opacity = 1
                }
                // Ground.
                let ground = Path(CGRect(x: 0, y: groundY + 18, width: size.width, height: 2))
                context.fill(ground, with: .color(p.panelStroke))
            }
            .background(
                LinearGradient(colors: [accent.opacity(p.isDark ? 0.16 : 0.08), p.panel], startPoint: .top, endPoint: .bottom)
            )
            .blur(radius: game.isPaused ? 6 : 0)

            inputBar
                .padding(.bottom, 14)
                .opacity(game.state == .playing ? 1 : 0)

            if game.state == .playing {
                KeyCapture(onEvent: { event in
                    if game.isPaused {
                        if event.isSpace { game.resume() }
                        return
                    }
                    if case .character = event { Sounds.keyClick(enabled: settings.keyClick) }
                    game.handle(event)
                }, onEscape: { game.stop() })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if game.isPaused { PausedCard { game.resume() }.frame(maxHeight: .infinity) }
            } else {
                startCard.frame(maxHeight: .infinity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var inputBar: some View {
        let ok = game.inputMatches
        return HStack(spacing: 8) {
            Image(systemName: "keyboard").foregroundStyle(theme.palette.textSecondary)
            (game.input.isEmpty ? Text("Start typing a word…") : Text(verbatim: game.input))
                .font(game.input.isEmpty ? .system(size: 15) : .system(size: 20, weight: .medium, design: .monospaced))
                .foregroundStyle(game.input.isEmpty ? theme.palette.untyped : (ok ? theme.palette.textPrimary : theme.palette.error))
                .frame(minWidth: 200, alignment: .leading)
            if !ok {
                Text("no match: press Space").font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(theme.palette.raised, in: Capsule())
        .overlay(Capsule().strokeBorder(ok ? theme.palette.panelStroke : theme.palette.error, lineWidth: ok ? 1 : 2))
    }

    private var startCard: some View {
        VStack(spacing: 14) {
            if game.state == .over {
                Text(game.timeUp ? "Time's up!" : "Game over").font(.system(size: 24, weight: .bold))
                Text("Score \(game.score) · Level \(game.level) · \(game.cleared) words cleared")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Image(systemName: "cloud.rain.fill").font(.system(size: 36)).foregroundStyle(theme.accent)
                Text("Ready for the rain?").font(.system(size: 24, weight: .bold))
                Text("Type each word before it lands. Space clears your typing. Five landings and the game is over.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
                Text("Golden words fall faster and score triple. Words get longer as you level up.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
            Picker("Time limit", selection: $minutes) {
                ForEach(WordRainGame.minuteChoices, id: \.self) { m in
                    Text(m == 0 ? String(localized: "No limit") : String(localized: "\(m) min")).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 340)
            .help("With a time limit the round also ends when time is up")
            Button(game.state == .over ? "Play again" : "Start") {
                saved = false
                game.start(layout: model.layout, language: settings.typingLanguage,
                           timeLimit: minutes > 0 ? TimeInterval(minutes * 60) : nil)
            }
            .buttonStyle(AccentButtonStyle())
            .keyboardShortcut(.defaultAction)
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(28)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let left = shownTimeLeft {
                stat("Time left", clock(left))
            }
            stat("Score", "\(game.score)")
            stat("Level", "\(game.level)")
            stat("Speed", game.state != .ready ? String(localized: "\(Int(game.wpm.rounded())) WPM") : "–")
            VStack(alignment: .leading, spacing: 6) {
                Text("Landed").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 5) {
                    ForEach(0..<WordRainGame.shields, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(i < game.landed ? theme.palette.error : theme.palette.grid)
                            .frame(width: 22, height: 10)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.landed) of \(WordRainGame.shields) landed")
            }
            Divider().overlay(theme.palette.panelStroke)
            TopScoresList(game: WordRainGame.gameID)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel(padding: 18)
    }

    /// Before a round, the chosen length; during and after one, that round's time left. Nil without a limit.
    private var shownTimeLeft: TimeInterval? {
        if game.state == .ready { return minutes > 0 ? TimeInterval(minutes * 60) : nil }
        return game.timeLeft
    }

    private func clock(_ seconds: TimeInterval) -> String {
        let left = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", left / 60, left % 60)
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
        }
    }
}
