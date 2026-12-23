import Combine
import TypingTutorCore
import Observation
import SwiftUI

/// One speed test: its words, the typing, and once it ends, the result.
@Observable
final class SpeedTestRun {
    let options: SpeedTestOptions
    let language: TypingLanguage
    let text: String
    let session: TypingSession
    var trace = SpeedTrace()
    /// Set when the test ends.
    var result: SpeedTestResult?

    init(options: SpeedTestOptions, language: TypingLanguage, text: String? = nil) {
        self.options = options
        self.language = language
        let text = text ?? SpeedTestText.make(options, language: language.content)
        self.text = text
        session = TypingSession(text: text, wrapWidth: 56, timeLimit: options.timeLimit, spaceSkipsWord: true)
    }

    var key: String { options.key(language: language.rawValue) }

    /// Words finished so far: the spaces typed, plus the last word once the text is done.
    var wordsTyped: Int {
        let typed = session.target[..<session.position]
        return typed.filter { $0 == " " }.count + (session.position == session.target.count ? 1 : 0)
    }
}

/// A finished speed test.
struct SpeedTestResult {
    let record: SessionRecord
    let samples: [SpeedSample]
    let consistency: Double?
    /// The best for this test before this one; nil when this is the first.
    let previousBest: SessionRecord?
    /// False when too little was typed to keep (under 10 keys or 2 seconds).
    let saved: Bool
    let keysToWatch: [String]
    let characters: SpeedCharacters

    var isNewBest: Bool {
        saved && (previousBest.map { record.metrics.netWPM > $0.metrics.netWPM } ?? true)
    }
}

/// The Speed Test page: random common words ready to type, the clock starting with the first key. Tab starts a
/// new test at any time; the result shows speed, accuracy, a per-second chart and an image to share.
struct SpeedTestView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    @Local private var run: SpeedTestRun?
    @Local private var now = Date()
    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Speed Test",
                       subtitle: "Common words, a quick test. The clock starts with your first key.") {
                Label(settings.typingLanguage.name, systemImage: "character.bubble")
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.textSecondary)
                    .help("The typing language, set in Settings › Language.")
            }
            SpeedTestOptionsBar(dimmed: isTyping)
            if let run {
                if let result = run.result {
                    SpeedTestResultView(run: run, result: result, onNewTest: { newTest() },
                                        onRepeat: { newTest(sameWords: true) })
                        .transition(.opacity)
                } else {
                    typingPanel(run)
                    SpeedTestBests(options: run.options, language: run.language)
                    Spacer(minLength: 0)
                }
            } else {
                Spacer()
            }
        }
        .padding(24)
        .animation(.easeInOut(duration: 0.2), value: run?.result != nil)
        .onAppear { if run == nil || run?.language != settings.typingLanguage { newTest() } }
        .onChange(of: settings.speedTest) { _, _ in newTest() }
        .onChange(of: settings.typingLanguage) { _, _ in newTest() }
        .onReceive(ticker) { date in
            guard let run, run.result == nil else { return }
            now = date
            if run.session.tick(at: date) { finish(run) }
        }
    }

    private var isTyping: Bool {
        guard let run else { return false }
        return run.session.isStarted && run.result == nil
    }

    // MARK: - Typing

    private func typingPanel(_ run: SpeedTestRun) -> some View {
        let session = run.session
        return VStack(spacing: 18) {
            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text(verbatim: counter(run))
                    .font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(theme.accent)
                    .contentTransition(.numericText())
                    .accessibilityLabel(run.options.kind == .time ? Text("Seconds left") : Text("Words typed"))
                    .accessibilityValue(Text(verbatim: counter(run)))
                if session.isStarted {
                    let m = session.metrics(at: now)
                    Text(verbatim: "\(m.keystrokes >= 3 ? settings.formatSpeed(m.netWPM) : "–") \(settings.speedUnit.label)")
                        .font(.system(size: 17, weight: .medium, design: .rounded)).monospacedDigit()
                        .foregroundStyle(theme.palette.textSecondary)
                }
                Spacer()
            }
            ZStack {
                TypingTextView(session: session, fontSize: settings.textSize, visibleLines: 3)
                KeyCapture(onEvent: { handle($0, run) }, onTab: { newTest() })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, minHeight: settings.textSize * 5)
            Text(session.isStarted ? LocalizedStringKey("Tab: new test")
                 : LocalizedStringKey("Start typing when you're ready: the clock starts with your first key. Tab: new words."))
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.textSecondary)
                .frame(maxWidth: .infinity)
        }
        .panel(padding: 28)
    }

    /// Seconds left in a timed test, or words typed of the total.
    private func counter(_ run: SpeedTestRun) -> String {
        let options = run.options
        if let limit = options.timeLimit {
            let left = max(0, limit - run.session.elapsed(at: now))
            return "\(Int(left.rounded(.up)))"
        }
        return "\(run.wordsTyped)/\(options.length)"
    }

    private func handle(_ event: InputEvent, _ run: SpeedTestRun) {
        guard run.result == nil else { return }
        let session = run.session
        let before = session.keystrokes
        session.handle(event)
        now = Date()
        if session.keystrokes > before {
            run.trace.key(at: session.keyTimes.last ?? 0, correct: session.lastInput.correct, correctTotal: session.correctCount)
            Sounds.keyClick(enabled: settings.keyClick)
        } else if case .backspace = event, session.isStarted {
            run.trace.backspace(at: session.elapsed(at: now), correctTotal: session.correctCount)
        }
        if session.isFinished { finish(run) }
    }

    // MARK: - Starting and ending

    /// A new test with the current choices; `sameWords` keeps the words of the test just taken.
    private func newTest(sameWords: Bool = false) {
        let keep = sameWords && run?.options == settings.speedTest && run?.language == settings.typingLanguage
        run = SpeedTestRun(options: settings.speedTest, language: settings.typingLanguage, text: keep ? run?.text : nil)
        now = Date()
    }

    private func finish(_ run: SpeedTestRun) {
        guard run.result == nil else { return }
        let session = run.session
        session.finish()
        let m = session.metrics()
        let samples = run.trace.samples(duration: m.duration)
        var record = SessionRecord(date: Date(), kind: .test,
                                   title: TestTitle.make(String(localized: "Speed Test, \(run.options.title)")),
                                   metrics: m,
                                   missedKeys: Feedback.keysToWatch(session.keyStats),
                                   missedPairs: Feedback.pairsToWatch(session.bigramStats))
        record.speedTest = run.key
        let previous = store.speedTestBest(run.key)
        let saved = m.keystrokes >= 10 && m.duration >= 2
        if saved {
            store.record(record, keyStats: session.keyStats, bigramStats: session.bigramStats)
            Sounds.done(enabled: settings.sounds)
        }
        run.result = SpeedTestResult(record: record, samples: samples, consistency: SpeedTrace.consistency(samples),
                                     previousBest: previous, saved: saved,
                                     keysToWatch: Feedback.keysToWatch(session.keyStats),
                                     characters: SpeedCharacters(session))
    }
}

/// Timed or counted, the length, and the extras. Changing any of them starts a new test.
struct SpeedTestOptionsBar: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    /// Faded while a test is being typed (still usable: a change starts a new test).
    var dimmed = false

    var body: some View {
        let options = settings.speedTest
        HStack(spacing: 6) {
            ForEach(SpeedTestKind.allCases, id: \.self) { kind in
                SpeedChip(selected: options.kind == kind, label: kind == .time ? Text("Time") : Text("Words"),
                          systemImage: kind == .time ? "clock" : "textformat.abc") {
                    settings.speedTest = SpeedTestOptions(kind: kind, punctuation: options.punctuation, numbers: options.numbers)
                }
            }
            separator
            ForEach(options.kind.lengths, id: \.self) { length in
                SpeedChip(selected: options.length == length, label: Text(verbatim: "\(length)")) {
                    var o = options
                    o.length = length
                    settings.speedTest = o
                }
                .help(options.kind == .time ? Text("\(length) seconds") : Text("\(length) words"))
            }
            separator
            let hasMarks = SpeedTestText.hasPunctuation(settings.typingLanguage.content)
            SpeedChip(selected: options.punctuation && hasMarks, label: Text("Punctuation"), systemImage: "textformat") {
                var o = options
                o.punctuation.toggle()
                settings.speedTest = o
            }
            .disabled(!hasMarks)
            .help(hasMarks ? Text("Capitals, commas and full stops among the words.")
                  : Text("This typing language writes its words without sentence marks."))
            SpeedChip(selected: options.numbers, label: Text("Numbers"), systemImage: "number") {
                var o = options
                o.numbers.toggle()
                settings.speedTest = o
            }
            .help("Numbers now and then among the words.")
            Spacer(minLength: 0)
        }
        .opacity(dimmed ? 0.4 : 1)
        .animation(.easeInOut(duration: 0.2), value: dimmed)
    }

    private var separator: some View {
        Rectangle().fill(theme.palette.panelStroke).frame(width: 1, height: 20).padding(.horizontal, 6)
    }
}

/// A small capsule button that shows whether it's chosen.
struct SpeedChip: View {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    let selected: Bool
    let label: Text
    var systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 11, weight: .semibold)) }
                label.font(.system(size: 13, weight: .medium)).monospacedDigit()
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .foregroundStyle(selected ? Color.white : theme.palette.textPrimary)
            .background(selected ? theme.accent : theme.palette.raised, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? theme.accent : theme.palette.panelStroke))
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The personal best for each length of the chosen kind, with the same extras and typing language.
struct SpeedTestBests: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let options: SpeedTestOptions
    let language: TypingLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your personal bests").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
            HStack(spacing: 12) {
                ForEach(options.kind.lengths, id: \.self) { length in
                    let best = store.speedTestBest(key(length: length))
                    VStack(alignment: .leading, spacing: 2) {
                        (options.kind == .time ? Text("\(length) seconds") : Text("\(length) words"))
                            .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        if let best {
                            Text(verbatim: "\(settings.formatSpeed(best.metrics.netWPM)) \(settings.speedUnit.label)")
                                .font(.system(size: 20, weight: .semibold, design: .rounded)).monospacedDigit()
                                .foregroundStyle(theme.palette.textPrimary)
                            Text(verbatim: String(format: "%.0f%%", best.metrics.accuracy) + " · "
                                 + best.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        } else {
                            Text(verbatim: "–").font(.system(size: 20, weight: .semibold, design: .rounded))
                                .foregroundStyle(theme.palette.textSecondary)
                            Text("Not taken yet").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(length == options.length ? theme.accent.opacity(0.08) : theme.palette.raised,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(length == options.length ? theme.accent.opacity(0.5) : theme.palette.panelStroke))
                }
            }
            if options.punctuation || options.numbers {
                Text("Bests with punctuation or numbers are kept apart from plain words.")
                    .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            }
        }
        .panel(padding: 16)
    }

    private func key(length: Int) -> String {
        var o = options
        o.length = length
        return o.key(language: language.rawValue)
    }
}
