import Combine
import TypingTutorCore
import SwiftUI

/// Kite Festival: kites drift across the sky carrying words. Type a word and press Space to catch its kite.
struct KiteFestivalView: View {
    var switcher: AnyView
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var game = KiteFestivalGame()
    @Local private var saved = false
    @Local private var seenSerial = 0
    /// Recent catches and storm escapes, animated for a moment.
    @Local private var flashes: [Flash] = []
    private let ticker = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    struct Flash: Identifiable {
        let id = UUID()
        let event: KiteFestivalGame.Event
        let date: Date
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GameHeader(title: "Kite Festival",
                       about: "Type a kite's word and press Space to catch it. Don't let the storm kites get away.") {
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
            if game.eventSerial != seenSerial {
                seenSerial = game.eventSerial
                if let event = game.lastEvent {
                    flashes.append(Flash(event: event, date: now))
                    switch event {
                    case .stormEscaped, .noMatch: Sounds.error(enabled: settings.sounds)
                    case .caught, .escaped: break
                    }
                }
            }
            if flashes.contains(where: { now.timeIntervalSince($0.date) > 1 }) {
                flashes.removeAll { now.timeIntervalSince($0.date) > 1 }
            }
            if game.isOver && !saved {
                saved = true
                if game.score > 0 {
                    store.addGameScore(GameScore(date: Date(), game: KiteFestivalGame.gameID, score: game.score, level: game.level))
                }
            }
        }
    }

    private func start() {
        saved = false
        flashes = []
        let layout = model.layout
        let language = settings.typingLanguage
        let words = language.words.filter { word in word.typingUnits.allSatisfy(layout.canType) }
        game.start(words: words.isEmpty ? language.stoneWords : words)
        seenSerial = game.eventSerial
    }

    // MARK: - Playfield

    private var playfield: some View {
        let dark = theme.palette.isDark
        return ZStack(alignment: .bottom) {
            TimelineView(.animation) { timeline in
                Canvas { context, size in draw(in: &context, size: size, now: timeline.date) }
            }
            .background(
                LinearGradient(colors: dark
                               ? [Color(red: 0.08, green: 0.13, blue: 0.27), Color(red: 0.16, green: 0.22, blue: 0.38)]
                               : [Color(red: 0.47, green: 0.73, blue: 0.96), Color(red: 0.82, green: 0.92, blue: 0.99)],
                               startPoint: .top, endPoint: .bottom)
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
                card.frame(maxHeight: .infinity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The sky band each height flies in: from just under the top to above the grass and the typing bar.
    private func laneY(_ lane: Int, size: CGSize) -> CGFloat {
        let top: CGFloat = 20
        let bottom = size.height - 120
        return top + (CGFloat(lane) + 0.5) * (bottom - top) / CGFloat(KiteFestivalGame.lanes)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, now: Date) {
        let p = theme.palette
        let accent = theme.accent
        let golden = FingerColors.base(.pinky, dark: p.isDark)
        let storm = Color(red: 0.20, green: 0.22, blue: 0.30)
        let kinds: [FingerKind] = [.index, .middle, .ring, .thumb]
        let colours = kinds.map { FingerColors.base($0, dark: p.isDark) }
        let t = now.timeIntervalSinceReferenceDate

        // Clouds, drifting the same way as the kites but slower.
        for i in 0..<4 {
            let speed = 6.0 + Double(i) * 2.5
            let span = Double(size.width + 260)
            let x = CGFloat(span - (t * speed + Double(i) * 310).truncatingRemainder(dividingBy: span)) - 130
            let y = CGFloat(40 + (i * 97) % Int(max(size.height - 200, 1)))
            for (dx, dy, r) in [(0.0, 0.0, 20.0), (24.0, -9.0, 26.0), (52.0, 0.0, 19.0)] {
                let rect = CGRect(x: x + dx - r, y: y + dy - r, width: r * 2, height: r * 2)
                context.fill(Circle().path(in: rect), with: .color(Color.white.opacity(p.isDark ? 0.07 : 0.6)))
            }
        }

        // Grass along the bottom.
        let grassTop = size.height - 46
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: size.height))
        hill.addLine(to: CGPoint(x: 0, y: grassTop + 10))
        for sx in stride(from: 0, through: size.width, by: 20) {
            hill.addLine(to: CGPoint(x: sx, y: grassTop + sin(sx / 90) * 8))
        }
        // The steps stop short of the edge unless the width is a multiple of 20: finish the curve at the edge.
        hill.addLine(to: CGPoint(x: size.width, y: grassTop + sin(size.width / 90) * 8))
        hill.addLine(to: CGPoint(x: size.width, y: size.height))
        hill.closeSubpath()
        context.fill(hill, with: .color(Color(red: 0.36, green: 0.66, blue: 0.34).opacity(p.isDark ? 0.55 : 0.9)))

        // Kites.
        let input = game.input
        for kite in game.kites {
            let bob = CGFloat(sin(t * 1.5 + Double(kite.id))) * 5
            let cx = CGFloat(kite.x) * size.width
            let laneMid = laneY(kite.lane, size: size)
            let cy = laneMid - 16 + bob
            let fill: Color = switch kite.kind {
            case .plain: colours[kite.id % colours.count]
            case .golden: golden
            case .storm: storm
            }
            let catchable = kite.x <= KiteFestivalGame.catchableX
            context.opacity = catchable ? 1 : 0.75

            // Tail, streaming out behind (to the right), with little bows.
            var tail = Path()
            var bows: [CGPoint] = []
            let tailStart = CGPoint(x: cx, y: cy + 24)
            tail.move(to: tailStart)
            for k in 1...12 {
                let point = CGPoint(x: cx + CGFloat(k) * 4.5,
                                    y: tailStart.y + CGFloat(k) * 2.6 + CGFloat(sin(t * 4 + Double(k) * 0.8 + Double(kite.id))) * 3)
                tail.addLine(to: point)
                if k % 4 == 0 { bows.append(point) }
            }
            context.stroke(tail, with: .color(p.textPrimary.opacity(0.45)), lineWidth: 1.2)
            for bow in bows {
                var tie = Path()
                tie.move(to: bow)
                tie.addLine(to: CGPoint(x: bow.x - 5, y: bow.y - 4))
                tie.addLine(to: CGPoint(x: bow.x - 5, y: bow.y + 4))
                tie.closeSubpath()
                tie.move(to: bow)
                tie.addLine(to: CGPoint(x: bow.x + 5, y: bow.y - 4))
                tie.addLine(to: CGPoint(x: bow.x + 5, y: bow.y + 4))
                tie.closeSubpath()
                context.fill(tie, with: .color(kite.kind == .storm ? p.error : fill.opacity(0.85)))
            }

            // The kite: a diamond with its two spars.
            let top = CGPoint(x: cx, y: cy - 24), bottom = CGPoint(x: cx, y: cy + 24)
            let left = CGPoint(x: cx - 18, y: cy - 5), right = CGPoint(x: cx + 18, y: cy - 5)
            var diamond = Path()
            diamond.move(to: top)
            diamond.addLine(to: right)
            diamond.addLine(to: bottom)
            diamond.addLine(to: left)
            diamond.closeSubpath()
            context.fill(diamond, with: .color(fill))
            var spars = Path()
            spars.move(to: top)
            spars.addLine(to: bottom)
            spars.move(to: left)
            spars.addLine(to: right)
            context.stroke(spars, with: .color(Color.white.opacity(0.55)), lineWidth: 1.2)
            context.stroke(diamond, with: .color(Color.black.opacity(0.2)), lineWidth: 1)
            if kite.kind == .storm {
                // A small lightning mark.
                var bolt = Path()
                bolt.move(to: CGPoint(x: cx + 3, y: cy - 16))
                bolt.addLine(to: CGPoint(x: cx - 5, y: cy - 1))
                bolt.addLine(to: CGPoint(x: cx, y: cy - 1))
                bolt.addLine(to: CGPoint(x: cx - 3, y: cy + 13))
                bolt.addLine(to: CGPoint(x: cx + 6, y: cy - 4))
                bolt.addLine(to: CGPoint(x: cx + 1, y: cy - 4))
                bolt.closeSubpath()
                context.fill(bolt, with: .color(Color(red: 1.0, green: 0.85, blue: 0.25)))
            } else if kite.kind == .golden {
                let shine = CGRect(x: cx - 4, y: cy - 14, width: 8, height: 8)
                context.fill(Circle().path(in: shine), with: .color(Color.white.opacity(0.7)))
            }

            // The word, on a tag under the kite.
            let fontSize: CGFloat = 18
            let width = CGFloat(kite.word.count) * fontSize * 0.62 + 24
            let tag = CGRect(x: cx - width / 2, y: laneMid + 14, width: width, height: 30)
            let tagShape = Capsule().path(in: tag)
            let targeted = catchable && !input.isEmpty && kite.word.typingHasPrefix(input)
            context.fill(tagShape, with: .color(p.panel.opacity(0.94)))
            let edge: Color = targeted ? accent : (kite.kind == .storm ? p.error : (kite.kind == .golden ? golden : p.panelStroke))
            context.stroke(tagShape, with: .color(edge), lineWidth: targeted || kite.kind != .plain ? 2.5 : 1.5)
            let typed = targeted ? String(kite.word.prefix(input.count)) : ""
            let rest = String(kite.word.dropFirst(typed.count))
            let label = Text(typed).foregroundColor(accent).fontWeight(.bold) + Text(rest).foregroundColor(p.textPrimary)
            context.draw(label.font(.system(size: fontSize, weight: .medium, design: .monospaced)),
                         at: CGPoint(x: tag.midX, y: tag.midY))
            context.opacity = 1
        }

        // Catches float up as points; a storm kite that gets away flashes the left edge.
        for flash in flashes {
            let age = now.timeIntervalSince(flash.date)
            guard age < 0.9 else { continue }
            let fade = max(0, 1 - age / 0.9)
            switch flash.event {
            case .caught(let points, let x, let lane):
                let center = CGPoint(x: CGFloat(x) * size.width, y: laneY(lane, size: size) - 16)
                let r = 20 + age * 50
                context.stroke(Circle().path(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                               with: .color(accent.opacity(0.6 * fade)), lineWidth: 2)
                context.opacity = fade
                context.draw(Text("+\(points)").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundColor(accent),
                             at: CGPoint(x: center.x, y: center.y - 30 - age * 40))
                context.opacity = 1
            case .stormEscaped(let lane):
                let y = laneY(lane, size: size) - 16
                context.fill(Path(CGRect(x: 0, y: 0, width: 8, height: size.height)), with: .color(p.error.opacity(0.7 * fade)))
                context.opacity = fade
                context.draw(Text(Image(systemName: "bolt.fill")).font(.system(size: 26, weight: .bold)).foregroundColor(p.error),
                             at: CGPoint(x: 30, y: y))
                context.opacity = 1
            case .noMatch, .escaped:
                break
            }
        }
    }

    private var inputBar: some View {
        let ok = game.inputMatches
        return HStack(spacing: 8) {
            Image(systemName: "keyboard").foregroundStyle(theme.palette.textSecondary)
            (game.input.isEmpty ? Text("Type a kite's word, then press Space…") : Text(verbatim: game.input))
                .font(game.input.isEmpty ? .system(size: 15) : .system(size: 20, weight: .medium, design: .monospaced))
                .foregroundStyle(game.input.isEmpty ? theme.palette.untyped : (ok ? theme.palette.textPrimary : theme.palette.error))
                .frame(minWidth: 240, alignment: .leading)
            if !ok {
                Text("no match: press Space").font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(theme.palette.raised, in: Capsule())
        .overlay(Capsule().strokeBorder(ok ? theme.palette.panelStroke : theme.palette.error, lineWidth: ok ? 1 : 2))
    }

    // MARK: - Card and panel

    private var card: some View {
        VStack(spacing: 14) {
            if game.state == .over {
                Text("Game over").font(.system(size: 24, weight: .bold))
                Text("Score \(game.score) · Level \(game.level) · \(game.caught) kites caught")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Image(systemName: "wind").font(.system(size: 36)).foregroundStyle(theme.accent)
                Text("Kite Festival").font(.system(size: 24, weight: .bold))
                Text("Type a kite's word, then press Space to catch it. Golden kites score triple. Catch every storm kite: if six get away, the game is over.")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 360)
            }
            Button(game.state == .over ? "Play again" : "Start", action: start)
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
            VStack(alignment: .leading, spacing: 2) {
                Text("Catch streak").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                Text("\(game.streak)").font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(theme.palette.textPrimary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Storm kites missed").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 5) {
                    ForEach(0..<KiteFestivalGame.maxMisses, id: \.self) { i in
                        Circle()
                            .fill(i < game.misses ? theme.palette.error : theme.palette.grid)
                            .frame(width: 14, height: 14)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.misses) of \(KiteFestivalGame.maxMisses) storm kites missed")
            }
            Divider().overlay(theme.palette.panelStroke)
            TopScoresList(game: KiteFestivalGame.gameID)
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
