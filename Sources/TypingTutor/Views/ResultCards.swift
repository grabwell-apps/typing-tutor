import TypingTutorCore
import SwiftUI

// Pieces of a result, shared by the results screen after a run and by saved tests (Completed tests).

/// Net speed, accuracy and rhythm tiles, and the details under them: one row of 8 where it fits, else two rows of 4.
struct ResultScoreCards: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let metrics: SessionMetrics
    /// The accuracy goal to show when it isn't Settings' goal level: `.some(nil)` for a lesson with no goals.
    var goalAccuracy: Double?? = nil

    var body: some View {
        let m = metrics
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                ResultTile(title: "Net speed", value: settings.formatSpeed(m.netWPM), unit: settings.speedUnit.label,
                           note: Feedback.speedRating(netWPM: m.netWPM))
                ResultTile(title: "Accuracy", value: String(format: "%.1f", m.accuracy), unit: "%",
                           note: accuracyNote)
                ResultTile(title: "Rhythm", value: m.rhythm == .unknown ? "–" : String(format: "%.0f", m.rhythmScore),
                           unit: m.rhythm == .unknown ? "" : "/100", note: m.rhythm.label)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) {
                    ForEach(0..<8, id: \.self) { detail($0, m) }
                    Spacer(minLength: 0)
                }
                Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 10) {
                    GridRow { ForEach(0..<4, id: \.self) { detail($0, m) } }
                    GridRow { ForEach(4..<8, id: \.self) { detail($0, m) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .panel(padding: 14)
        }
    }

    private var accuracyNote: String {
        let goal: Double? = goalAccuracy ?? (settings.goal.hasGoals ? settings.goal.accuracy : nil)
        return goal.map { String(localized: "Goal \(Int($0))%") } ?? String(localized: "No goal set")
    }

    /// The details in reading order: gross speed, time, keystrokes, errors, left uncorrected, Backspace,
    /// efficiency, score.
    @ViewBuilder private func detail(_ index: Int, _ m: SessionMetrics) -> some View {
        switch index {
        case 0: ResultDetail("Gross speed", "\(settings.formatSpeed(m.grossWPM)) \(settings.speedUnit.label)")
        case 1: ResultDetail("Time", String(format: "%d:%02d", Int(m.duration) / 60, Int(m.duration) % 60))
        case 2: ResultDetail("Keystrokes", "\(m.keystrokes)")
        case 3: ResultDetail("Errors", "\(m.errors)")
        case 4: ResultDetail("Left uncorrected", "\(m.uncorrectedErrors)")
        case 5: ResultDetail("Backspace", "\(m.backspaces)")
        case 6:
            ResultDetail("Efficiency", String(format: "%.0f%%", m.efficiency))
                .help("Share of all keys pressed, Backspace included, that ended up as correct text.")
        default:
            ResultDetail("Score", "\(m.score)")
                .help("Net speed × accuracy × efficiency × 10.")
        }
    }
}

/// One large figure with its title and a short note.
struct ResultTile: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let value: String
    let unit: String
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: value).font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(verbatim: unit).font(.system(size: 16, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
            }
            .foregroundStyle(theme.palette.textPrimary)
            Text(verbatim: note).font(.system(size: 13)).foregroundStyle(theme.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }
}

/// A small title over a figure, for the details row.
struct ResultDetail: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let value: String

    init(_ title: LocalizedStringKey, _ value: String) {
        self.title = title
        self.value = value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(verbatim: value).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(theme.palette.textPrimary)
        }
    }
}

/// The coach's note, any extra tips, and the keys and letter pairs to watch, with a button to review the keys.
/// It fills the height it's given, so it lines up with a card beside it: put both in an `HStack` with
/// `.fixedSize(horizontal: false, vertical: true)` so the row keeps its natural height.
struct CoachNoteCard: View {
    @Environment(\.theme) private var theme
    let note: String
    var tips: [String] = []
    let keys: [String]
    let pairs: [String]
    /// Starts a Custom Review of `keys`; no button when nil.
    var reviewKeys: (() -> Void)?
    /// Opens Settings, offered with the tips; no button when nil.
    var openSettings: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // The review button sits on the heading line, so the keys row stays one line in a half-width card.
            HStack(spacing: 12) {
                Label("Coach's note", systemImage: "lightbulb")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
                Spacer(minLength: 12)
                if let reviewKeys, !keys.isEmpty, !Feedback.reviewKeys(keys).isEmpty {
                    Button(action: reviewKeys) {
                        Label("Review these keys", systemImage: "scope")
                    }
                    .buttonStyle(AccentButtonStyle(prominent: false))
                    .help("Start a Custom Review drill of these keys")
                }
            }
            Text(verbatim: note)
                .font(.system(size: 15))
                .foregroundStyle(theme.palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(tips, id: \.self) { tip in
                CoachTipRow(tip: tip, openSettings: openSettings)
            }
            if !keys.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        keysLabel
                        keyCaps(keys)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        keysLabel
                        HStack(spacing: 8) { keyCaps(keys) }
                    }
                }
            }
            if !pairs.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        pairsLabel
                        keyCaps(pairs)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        pairsLabel
                        HStack(spacing: 8) { keyCaps(pairs) }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel(padding: 16)
    }

    private var keysLabel: some View {
        Text("Keys to watch:").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
    }

    private var pairsLabel: some View {
        Text("Letter pairs to watch:").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
    }

    private func keyCaps(_ items: [String]) -> some View {
        ForEach(items, id: \.self) { KeyCap(text: $0) }
    }
}

/// One coach's tip, with a button to open Settings when one is offered.
private struct CoachTipRow: View {
    @Environment(\.theme) private var theme
    let tip: String
    var openSettings: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Label { Text(verbatim: tip) } icon: { Image(systemName: "slider.horizontal.3") }
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let openSettings {
                Button("Open Settings", action: openSettings)
                    .buttonStyle(AccentButtonStyle(prominent: false))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// The coach's tips in a card of their own, for the column beside the coach's note after a lesson
/// (where a test shows the time savings). The button sits under each tip to suit the narrow column.
struct CoachTipsCard: View {
    @Environment(\.theme) private var theme
    let tips: [String]
    var openSettings: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(tips, id: \.self) { tip in
                VStack(alignment: .leading, spacing: 10) {
                    Label { Text(verbatim: tip) } icon: { Image(systemName: "slider.horizontal.3") }
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let openSettings {
                        Button("Open Settings", action: openSettings)
                            .buttonStyle(AccentButtonStyle(prominent: false))
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel(padding: 16)
    }
}

/// How much time a faster speed would save, for the amount of typing the user does each day.
/// Laid out for a column about 360 wide; it fills the height it's given, like `CoachNoteCard`.
struct TimeSavingsCard: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let metrics: SessionMetrics

    /// False when there's no estimate to show (the card is then empty).
    static func hasEstimate(_ metrics: SessionMetrics, settings: AppSettings) -> Bool {
        TimeSavings.estimate(currentWPM: metrics.netWPM, gain: 10, dailyMinutes: Double(settings.dailyTypingMinutes)) != nil
    }

    var body: some View {
        @Bindable var settings = settings
        if let s = TimeSavings.estimate(currentWPM: metrics.netWPM, gain: 10, dailyMinutes: Double(settings.dailyTypingMinutes)) {
            let unit = settings.speedUnit.label
            let title = Label("Time you could save", systemImage: "clock.arrow.circlepath")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(theme.palette.textSecondary)
            let picker = Picker("I type about", selection: $settings.dailyTypingMinutes) {
                ForEach([15, 30, 60, 120, 240], id: \.self) { minutes in
                    Text("\(DurationText.minutes(Double(minutes))) a day").tag(minutes)
                }
            }
            .frame(width: 230)
            let perDay = ResultDetail("Per day", Self.duration(minutes: s.minutesPerDay))
            let perWeek = ResultDetail("Per week", Self.duration(minutes: s.hoursPerWeek * 60))
            let perYear = ResultDetail("Per year", String(localized: "\(s.workingDaysPerYear.formatted(.number.precision(.fractionLength(1)))) working days"))
            VStack(alignment: .leading, spacing: 10) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        title
                        Spacer()
                        picker
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        title
                        picker
                    }
                }
                Text("At \(settings.formatSpeed(s.targetWPM)) \(unit) instead of \(settings.formatSpeed(s.currentWPM)) \(unit), the same typing would take \(Self.duration(minutes: s.dailyMinutes - s.minutesPerDay)) instead of \(Self.duration(minutes: s.dailyMinutes)) a day.")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 24) {
                        perDay
                        perWeek
                        perYear
                        Spacer(minLength: 0)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 24) {
                            perDay
                            perWeek
                        }
                        perYear
                    }
                }
                Text("Estimate: a 5-day week and 230 working days of 8 hours a year.")
                    .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .panel(padding: 16)
        }
    }

    static func duration(minutes: Double) -> String {
        DurationText.minutes(minutes)
    }
}

/// A test's pass or fail against its pass mark.
/// A test stopped before its end: how far it got, and that it doesn't count in statistics.
struct InterruptedBanner: View {
    @Environment(\.theme) private var theme
    /// How much of the text had been typed (0–1), when known.
    let stoppedAt: Double?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "stop.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(theme.palette.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text("Test interrupted").font(.system(size: 17, weight: .semibold))
                Group {
                    if let stoppedAt {
                        Text("Stopped at \(Int((stoppedAt * 100).rounded()))% of the text. Kept in your completed tests, but not counted in your statistics.")
                    } else {
                        Text("Stopped before the end. Kept in your completed tests, but not counted in your statistics.")
                    }
                }
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .foregroundStyle(theme.palette.textPrimary)
        .panel(padding: 16)
    }
}

extension Feedback {
    /// The coach's note for a stopped test.
    static func interruptedNote(_ m: SessionMetrics, stoppedAt: Double?, goal: Double) -> String {
        interruptedComment(accuracy: m.accuracy, goal: goal, progress: stoppedAt ?? 1, tooShort: m.isTooShort)
    }
}

struct TestPassBanner: View {
    @Environment(\.theme) private var theme
    let passed: Bool
    /// Why it failed, when known (straight after the test).
    var failureText: String?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: passed ? "checkmark.seal.fill" : "arrow.counterclockwise.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(passed ? theme.palette.success : theme.palette.warning)
            VStack(alignment: .leading, spacing: 2) {
                Text(passed ? "Test passed" : "Below the pass mark")
                    .font(.system(size: 17, weight: .semibold))
                Group {
                    if passed {
                        Text("You reached the pass mark for speed and accuracy.")
                    } else if let failureText {
                        Text(verbatim: failureText)
                    } else {
                        Text("This test didn't reach its pass mark.")
                    }
                }
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
        }
        .foregroundStyle(theme.palette.textPrimary)
        .panel(padding: 16)
    }
}

/// Shown when a run finishes the last remaining step of a lesson: the lesson is complete, with the keys it trained.
struct LessonCompleteBanner: View {
    @Environment(\.theme) private var theme
    let keys: [Character]
    /// True when a next lesson exists.
    let hasNext: Bool

    var body: some View {
        // The trained keys sit beside the message, so the banner stays short on the results page.
        HStack(alignment: .top, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "star.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(theme.palette.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lesson complete").font(.system(size: 17, weight: .semibold))
                    Text("You've done every step of this lesson.")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.textSecondary)
                    if hasNext {
                        Text("On to the next one!").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    }
                }
            }
            Spacer(minLength: 0)
            if !keys.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Keys trained in this lesson").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 38), spacing: 6, alignment: .leading)],
                              alignment: .leading, spacing: 6) {
                        ForEach(Array(keys.enumerated()), id: \.offset) { KeyCap(text: String($0.element)) }
                    }
                }
                .frame(maxWidth: 320)
                .layoutPriority(1)
            }
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.success.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.success.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }
}
