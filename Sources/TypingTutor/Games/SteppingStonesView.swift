import Combine
import TypingTutorCore
import SwiftUI

/// Stepping Stones: type a word on a stone in the next row to hop across the river.
struct SteppingStonesView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var game = SteppingStonesGame()
    @Local private var saved = false
    /// Eased positions, so the river scrolls and the frog glides instead of jumping.
    @Local private var shownRow: Double = 0
    @Local private var shownLane: Double = 1
    @Local private var flash: (event: SteppingStonesGame.Event, date: Date)?
    @Local private var seenSerial = 0
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Stepping Stones",
                       about: "Type a word on a stone in the next row to hop onto it. Your stone slowly sinks, so keep moving.") {
                HStack(spacing: 12) {
                    if game.state == .playing {
                        PauseButton(isPaused: game.isPaused) { game.isPaused ? game.resume() : game.pause() }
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
            shownRow += (Double(game.row) - shownRow) * 0.18
            shownLane += (Double(game.lane) - shownLane) * 0.22
            if game.eventSerial != seenSerial {
                seenSerial = game.eventSerial
                if let event = game.lastEvent {
                    flash = (event, now)
                    switch event {
                    case .splash, .miss: Sounds.error(enabled: settings.sounds)
                    case .hop: break
                    }
                }
            }
            if game.isOver && !saved {
                saved = true
                if game.state == .won { Sounds.done(enabled: settings.sounds) }
                if game.score > 0 {
                    store.addGameScore(GameScore(date: Date(), game: SteppingStonesGame.gameID, score: game.score, level: game.row))
                }
            }
        }
    }

    private func start() {
        saved = false
        shownRow = 0
        shownLane = 1
        flash = nil
        let layout = model.layout
        let language = settings.typingLanguage
        let words = language.words.filter { word in word.typingUnits.allSatisfy(layout.canType) }
        game.start(words: words.isEmpty ? language.stoneWords : words)
        seenSerial = game.eventSerial
    }

    // MARK: - Playfield

    private var playfield: some View {
        ZStack(alignment: .top) {
            TimelineView(.animation) { timeline in
                Canvas { context, size in draw(in: &context, size: size, now: timeline.date) }
            }
            .background(
                LinearGradient(colors: [theme.accent.opacity(theme.palette.isDark ? 0.30 : 0.20),
                                        theme.accent.opacity(theme.palette.isDark ? 0.14 : 0.08)],
                               startPoint: .top, endPoint: .bottom)
            )
            .blur(radius: game.isPaused ? 6 : 0)

            inputBar
                .padding(.top, 14)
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
                card.frame(maxHeight: .infinity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, now: Date) {
        let p = theme.palette
        let accent = theme.accent
        let golden = FingerColors.base(.pinky, dark: p.isDark)
        let t = now.timeIntervalSinceReferenceDate
        let spacing = size.height / 4.4
        let baseY = size.height - spacing * 0.75
        func y(_ row: Double) -> CGFloat { baseY - (row - shownRow) * spacing }
        func x(_ lane: Double) -> CGFloat { (lane + 0.5) / Double(SteppingStonesGame.lanes) * size.width }

        // Gentle waves.
        for i in 0..<14 {
            let wy = CGFloat(i) / 14 * size.height + CGFloat((t * 12).truncatingRemainder(dividingBy: Double(size.height / 14)))
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: wy))
            for sx in stride(from: 0, through: size.width, by: 12) {
                wave.addLine(to: CGPoint(x: sx, y: wy + sin((sx / 38) + t * 1.4 + Double(i)) * 3))
            }
            context.stroke(wave, with: .color(Color.white.opacity(p.isDark ? 0.05 : 0.22)), lineWidth: 1.2)
        }

        // Banks.
        let bankColor = Color(red: 0.86, green: 0.78, blue: 0.60).opacity(p.isDark ? 0.55 : 0.85)
        let nearTop = y(0) - spacing * 0.2
        if nearTop < size.height {
            context.fill(Path(CGRect(x: 0, y: nearTop, width: size.width, height: size.height - nearTop + 40)), with: .color(bankColor))
        }
        let farBottom = y(Double(SteppingStonesGame.rowsToCross) + 1) + spacing * 0.35
        if farBottom > 0 {
            context.fill(Path(CGRect(x: 0, y: -40, width: size.width, height: farBottom + 40)), with: .color(bankColor))
            context.draw(Text("Far bank").font(.system(size: 15, weight: .semibold)).foregroundColor(p.textPrimary.opacity(0.7)),
                         at: CGPoint(x: size.width / 2, y: farBottom - spacing * 0.3))
        }

        // Stones, from the row underfoot to three rows ahead.
        let first = max(1, game.row - 1)
        let last = min(SteppingStonesGame.rowsToCross, game.row + 4)
        if first <= last {
            for r in first...last {
                let rowY = y(Double(r))
                guard rowY > -spacing, rowY < size.height + spacing, r < game.rows.count else { continue }
                for stone in game.rows[r] {
                    let isNext = r == game.row + 1
                    let underfoot = r == game.row && stone.lane == game.lane
                    if r <= game.row && !underfoot { continue } // stones left behind have drifted off
                    let fontSize: CGFloat = isNext ? 19 : 16
                    let width = CGFloat(stone.word.count) * fontSize * 0.62 + 40
                    var rect = CGRect(x: x(Double(stone.lane)) - width / 2, y: rowY - 23, width: width, height: 46)
                    var opacity = isNext || underfoot ? 1.0 : 0.6
                    if underfoot, let left = game.sinkLeft {
                        // Sinking: the stone shrinks a little and fades as its time runs out.
                        let fraction = max(0, left / game.sinkTotal)
                        rect = rect.insetBy(dx: (1 - fraction) * 10, dy: (1 - fraction) * 6)
                        opacity = 0.45 + 0.55 * fraction
                    }
                    context.opacity = opacity
                    let shape = RoundedRectangle(cornerRadius: 20, style: .continuous).path(in: rect)
                    let stoneFill = stone.golden ? golden.opacity(0.35) : Color(white: p.isDark ? 0.42 : 0.80)
                    context.fill(shape, with: .color(stoneFill))
                    let targeted = isNext && !game.input.isEmpty && stone.word.typingHasPrefix(game.input)
                    context.stroke(shape, with: .color(targeted ? accent : (stone.golden ? golden : Color.black.opacity(0.18))),
                                   lineWidth: targeted ? 3 : 1.5)
                    if !underfoot {
                        let typed = targeted ? String(stone.word.prefix(game.input.count)) : ""
                        let rest = String(stone.word.dropFirst(typed.count))
                        let label = Text(typed).foregroundColor(accent).fontWeight(.bold) + Text(rest).foregroundColor(p.textPrimary)
                        context.draw(label.font(.system(size: fontSize, weight: .medium, design: .monospaced)),
                                     at: CGPoint(x: rect.midX, y: rect.midY))
                    }
                    context.opacity = 1
                }
            }
        }

        // The frog, on its stone or on the near bank.
        let frogCenter = CGPoint(x: x(shownLane), y: baseY - 2)
        if let left = game.sinkLeft, game.state == .playing {
            // Time left on this stone, as a ring.
            let fraction = max(0, left / game.sinkTotal)
            var ring = Path()
            ring.addArc(center: frogCenter, radius: 27, startAngle: .degrees(-90),
                        endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
            context.stroke(ring, with: .color(fraction < 0.3 ? p.error : accent), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
        let body = CGRect(x: frogCenter.x - 18, y: frogCenter.y - 15, width: 36, height: 30)
        context.fill(Ellipse().path(in: body), with: .color(Color(red: 0.30, green: 0.68, blue: 0.36)))
        for dx in [-9.0, 9.0] {
            let eye = CGRect(x: frogCenter.x + dx - 6, y: frogCenter.y - 21, width: 12, height: 12)
            context.fill(Circle().path(in: eye), with: .color(.white))
            context.fill(Circle().path(in: eye.insetBy(dx: 3.5, dy: 3.5).offsetBy(dx: 0, dy: -1)), with: .color(.black))
        }

        // Hop points and splashes.
        if let flash {
            let age = now.timeIntervalSince(flash.date)
            if age < 0.9 {
                context.opacity = max(0, 1 - age / 0.9)
                let point = CGPoint(x: frogCenter.x, y: frogCenter.y - 40 - age * 40)
                switch flash.event {
                case .hop(let points):
                    context.draw(Text("+\(points)").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundColor(accent), at: point)
                case .splash:
                    var ripple = Path()
                    ripple.addEllipse(in: CGRect(x: frogCenter.x - 30 - age * 40, y: frogCenter.y - 8 - age * 10,
                                                 width: 60 + age * 80, height: 16 + age * 20))
                    context.stroke(ripple, with: .color(.white), lineWidth: 2)
                    context.draw(Text("Splash!").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(p.error), at: point)
                case .miss:
                    context.draw(Text("Not on a stone").font(.system(size: 14, weight: .semibold)).foregroundColor(p.error), at: point)
                }
                context.opacity = 1
            }
        }
    }

    private var inputBar: some View {
        let ok = game.inputMatches
        return HStack(spacing: 8) {
            Image(systemName: "keyboard").foregroundStyle(theme.palette.textSecondary)
            (game.input.isEmpty ? Text("Type a word from the next row…") : Text(verbatim: game.input))
                .font(game.input.isEmpty ? .system(size: 15) : .system(size: 20, weight: .medium, design: .monospaced))
                .foregroundStyle(game.input.isEmpty ? theme.palette.untyped : (ok ? theme.palette.textPrimary : theme.palette.error))
                .frame(minWidth: 220, alignment: .leading)
            if !ok {
                Text("no match: press Space").font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(theme.palette.raised, in: Capsule())
        .overlay(Capsule().strokeBorder(ok ? theme.palette.panelStroke : theme.palette.error, lineWidth: ok ? 1 : 2))
    }

    // MARK: - Cards and panel

    private var card: some View {
        VStack(spacing: 14) {
            switch game.state {
            case .won:
                Image(systemName: "flag.checkered").font(.system(size: 34)).foregroundStyle(theme.accent)
                Text("You made it across!").font(.system(size: 24, weight: .bold))
                Text("Score \(game.score) · \(game.livesLeft) of \(SteppingStonesGame.lives) lives left · \(Int(game.elapsed)) s")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            case .lost:
                Text(game.livesLeft == 0 ? "Splash! Out of lives" : "Game over").font(.system(size: 24, weight: .bold))
                Text("Score \(game.score) · Reached row \(game.row) of \(SteppingStonesGame.rowsToCross)")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            case .ready, .playing:
                Image(systemName: "water.waves").font(.system(size: 36)).foregroundStyle(theme.accent)
                Text("Cross the river").font(.system(size: 24, weight: .bold))
                Text("Pick any stone in the next row and type its word to hop. Golden stones score triple. Quick hops earn a bonus; if your stone sinks, you lose a life.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
            Button(game.state == .ready ? "Start" : "Play again", action: start)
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
            stat("Row", "\(game.row) / \(SteppingStonesGame.rowsToCross)")
            // The final speed stays up after a win or a loss; only before the first game is there none.
            stat("Speed", game.state != .ready && game.wpm > 0 ? String(localized: "\(Int(game.wpm.rounded())) WPM") : "–")
            VStack(alignment: .leading, spacing: 6) {
                Text("Lives").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 6) {
                    ForEach(0..<SteppingStonesGame.lives, id: \.self) { i in
                        Image(systemName: i < game.livesLeft ? "heart.fill" : "heart")
                            .foregroundStyle(i < game.livesLeft ? theme.palette.error : theme.palette.grid)
                    }
                }
                .font(.system(size: 18))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.livesLeft) of \(SteppingStonesGame.lives) lives left")
            }
            Divider().overlay(theme.palette.panelStroke)
            TopScoresList(game: SteppingStonesGame.gameID)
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
