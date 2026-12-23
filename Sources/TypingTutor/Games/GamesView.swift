import Combine
import TypingTutorCore
import SwiftUI

enum GameKind: String, CaseIterable, Identifiable {
    case bubbles = "Bubble Pop"
    case wordRain = "Word Rain"
    case stones = "Stepping Stones"
    case alphabet = "Alphabet Race"
    case balloons = "Balloon Race"
    case kites = "Kite Festival"
    var id: String { rawValue }

    /// The raw value is stored (last game played), so the shown name is separate.
    var title: String {
        switch self {
        case .bubbles: return String(localized: "Bubble Pop")
        case .wordRain: return String(localized: "Word Rain")
        case .stones: return String(localized: "Stepping Stones")
        case .alphabet: return String(localized: "Alphabet Race")
        case .balloons: return String(localized: "Balloon Race")
        case .kites: return String(localized: "Kite Festival")
        }
    }
}

/// Games screen: a switcher plus the selected game.
struct GamesView: View {
    @AppStorage("lastGame") private var selected: GameKind = .bubbles

    var body: some View {
        let switcher = AnyView(GameSwitcher(selected: $selected))
        switch selected {
        case .bubbles: BubblePopView(switcher: switcher)
        case .wordRain: WordRainView(switcher: switcher)
        case .stones: SteppingStonesView(switcher: switcher)
        case .alphabet: AlphabetRaceView(switcher: switcher)
        case .balloons: BalloonRaceView(switcher: switcher)
        case .kites: KiteFestivalView(switcher: switcher)
        }
    }
}

/// "Change game" beside the game's name: a dropdown of every game, the current one ticked. (A row of six segments
/// crowded the page title, like the old course tabs on the Lessons page.)
struct GameSwitcher: View {
    @Binding var selected: GameKind

    var body: some View {
        Menu {
            Picker("Game", selection: $selected) {
                ForEach(GameKind.allCases) { game in
                    Label(game.title, systemImage: game.symbol).tag(game)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label("Change game", systemImage: "chevron.down.circle")
        }
        .menuStyle(.button)
        .buttonStyle(AccentButtonStyle(prominent: false))
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Change game")
    }
}

extension GameKind {
    var symbol: String {
        switch self {
        case .bubbles: return "circle.hexagongrid"
        case .wordRain: return "cloud.rain"
        case .stones: return "figure.walk"
        case .alphabet: return "textformat.abc"
        case .balloons: return "balloon"
        case .kites: return "wind"
        }
    }
}

struct BubblePopView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var game = BubbleGame()
    @Local private var charSet: BubbleGame.CharacterSet = .lowercase
    @Local private var saved = false
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Bubble Pop", about: "Type the letter in a bubble to pop it before it floats away. Six escapes and the game is over.") {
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
        .onReceive(ticker) { now in
            game.tick(now)
            if game.state == .over && !saved {
                saved = true
                if game.score > 0 {
                    store.addGameScore(GameScore(date: Date(), game: BubbleGame.gameID, score: game.score, level: game.level))
                }
            }
        }
    }

    private var playfield: some View {
        ZStack {
            BubbleField(game: game)
                .blur(radius: game.isPaused ? 6 : 0)

            if game.state == .playing {
                KeyCapture(onEvent: { event in
                    if game.isPaused {
                        if event.isSpace { game.resume() }
                        return
                    }
                    if case .character(let c) = event { Sounds.keyClick(enabled: settings.keyClick); game.type(c) }
                }, onEscape: { game.stop() })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if game.isPaused { PausedCard { game.resume() } }
            } else {
                startCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var startCard: some View {
        VStack(spacing: 14) {
            if game.state == .over {
                Text("Game over").font(.system(size: 24, weight: .bold))
                Text("Score \(game.score) · Level \(game.level) · \(game.popped) bubbles popped")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Image(systemName: "circle.hexagongrid.fill").font(.system(size: 36)).foregroundStyle(theme.accent)
                Text("Ready to pop?").font(.system(size: 24, weight: .bold))
                Text("Type the letter in a bubble to pop it before it floats away. Six escapes and the game is over.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
                Text("Orange bubbles move faster and score triple.").font(.system(size: 14))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Picker("Letters", selection: $charSet) {
                ForEach(BubbleGame.CharacterSet.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 300)
            Button(game.state == .over ? "Play again" : "Start") {
                saved = false
                game.start(layout: model.layout, set: charSet)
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
            stat("Score", "\(game.score)")
            stat("Level", "\(game.level)")
            VStack(alignment: .leading, spacing: 6) {
                Text("Escaped").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 5) {
                    ForEach(0..<BubbleGame.maxMisses, id: \.self) { i in
                        Circle()
                            .fill(i < game.misses ? theme.palette.error : theme.palette.grid)
                            .frame(width: 14, height: 14)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.misses) of \(BubbleGame.maxMisses) escaped")
            }
            Divider().overlay(theme.palette.panelStroke)
            TopScoresList(game: BubbleGame.gameID)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel(padding: 18)
    }

    private func stat(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 28, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
        }
    }
}

/// The Bubble Pop playfield: rising bubbles and score pops. Shared by the game page and lesson rounds.
struct BubbleField: View {
    @Environment(\.theme) private var theme
    let game: BubbleGame

    var body: some View {
        let bubbleColor = theme.accent
        let bonusColor = FingerColors.base(.middle, dark: theme.palette.isDark)
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let radius = min(size.width, size.height) * 0.055
                for b in game.bubbles {
                    let x = b.x * size.width + sin(t * 1.6 + b.wobble) * radius * 0.35
                    let y = b.y * size.height
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    let color = b.bonus ? bonusColor : bubbleColor
                    context.fill(Circle().path(in: rect),
                                 with: .radialGradient(Gradient(colors: [color.opacity(0.55), color]),
                                                       center: CGPoint(x: x - radius * 0.35, y: y - radius * 0.35),
                                                       startRadius: 0, endRadius: radius * 1.3))
                    let shine = CGRect(x: x - radius * 0.55, y: y - radius * 0.6, width: radius * 0.45, height: radius * 0.3)
                    context.fill(Ellipse().path(in: shine), with: .color(.white.opacity(0.55)))
                    context.draw(Text(String(b.character))
                                    .font(.system(size: radius * 0.95, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white),
                                 at: CGPoint(x: x, y: y))
                }
                for pop in game.pops {
                    let age = timeline.date.timeIntervalSince(pop.date)
                    let p = CGPoint(x: pop.x * size.width, y: pop.y * size.height - age * 60)
                    context.opacity = max(0, 1 - age / 0.6)
                    context.draw(Text("+\(pop.points)").font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(theme.palette.textPrimary), at: p)
                    context.opacity = 1
                }
            }
        }
        .background(
            LinearGradient(colors: [theme.accent.opacity(theme.palette.isDark ? 0.18 : 0.10), theme.palette.panel],
                           startPoint: .top, endPoint: .bottom)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
    }
}
