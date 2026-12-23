import Charts
import TypingTutorCore
import SwiftUI

struct StatisticsView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    @Environment(\.colorScheme) private var scheme

    enum Range: String, CaseIterable, Identifiable {
        case week = "7 days", month = "30 days", year = "12 months", all = "All time"
        var id: String { rawValue }

        var title: String {
            switch self {
            case .week: return String(localized: "7 days")
            case .month: return String(localized: "30 days")
            case .year: return String(localized: "12 months")
            case .all: return String(localized: "All time")
            }
        }

        /// For report headers: "Last 7 days".
        var periodTitle: String {
            switch self {
            case .week: return String(localized: "Last 7 days")
            case .month: return String(localized: "Last 30 days")
            case .year: return String(localized: "Last 12 months")
            case .all: return String(localized: "All time")
            }
        }
        var days: Int? {
            switch self {
            case .week: return 7
            case .month: return 30
            case .year: return 365
            case .all: return nil
            }
        }
    }

    @Local private var range: Range = .month
    @Local private var keyView: KeyView = .misses
    /// The section shown, remembered between visits.
    @AppStorage("statisticsPage") private var page: Page = .overview

    enum KeyView: Hashable { case misses, speed }

    /// The page's sections. Each fits the window at its minimum size; only the history list scrolls.
    enum Page: String, CaseIterable, Identifiable {
        case overview, activity, keys, history
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .overview: return "Overview"
            case .activity: return "Activity"
            case .keys: return "Keys & pairs"
            case .history: return "History"
            }
        }
    }

    private var sessions: [SessionRecord] {
        let scored = store.data.sessions.filter { !$0.metrics.isTooShort && $0.kind != .game }
        guard let since else { return scored }
        return scored.filter { $0.date >= since }
    }

    /// Start of the chosen period; nil for all time.
    private var since: Date? {
        range.days.map { Calendar.current.date(byAdding: .day, value: -$0, to: Date()) ?? .distantPast }
    }

    private var activities: [ActivityReport] { store.activityReports(since: since, language: settings.typingLanguage) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Statistics", subtitle: "Your progress over time.") {
                Picker("Range", selection: $range) {
                    ForEach(Range.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 360)
                Menu {
                    Button("Save sessions as CSV…") { StatisticsExporter.saveCSV(sessions, name: profiles.current.name) }
                    Button("Save report as PDF…") { StatisticsExporter.savePDF(report) }
                    Divider()
                    Button("Print report…") { StatisticsExporter.print(report) }
                } label: {
                    Label("Export", systemImage: "square.and.arrow.up")
                }
                .menuStyle(.button)
                .fixedSize()
                .disabled(sessions.isEmpty)
            }

            Picker("Statistics section", selection: $page) {
                ForEach(Page.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Group {
                switch page {
                case .overview: overview
                case .activity: activityPanel
                case .keys: keysAndPairs
                case .history: recentTable
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(24)
    }

    // MARK: - Overview

    /// Tiles, the starting-test note, skill level and the two trend charts, which take the height left over.
    private var overview: some View {
        VStack(alignment: .leading, spacing: 14) {
            tiles

            startingTestNote

            skillPanel

            if sessions.count >= 2 {
                HStack(alignment: .top, spacing: 16) {
                    TrendChart(title: "Net speed (\(settings.speedUnit.label))", records: sessions,
                               value: { settings.speedUnit.value(fromWPM: $0.metrics.netWPM) },
                               format: { String(format: "%.0f %@", $0, settings.speedUnit.label) },
                               yDomain: nil, chartHeight: 280, minChartHeight: 120)
                    TrendChart(title: "Accuracy (%)", records: sessions,
                               value: { $0.metrics.accuracy },
                               format: { String(format: "%.1f%%", $0) },
                               yDomain: max(0, (sessions.map(\.metrics.accuracy).min() ?? 80) - 3)...100,
                               chartHeight: 280, minChartHeight: 120)
                }
            } else {
                Text(sessions.isEmpty ? "No practice in this period yet. Finish an exercise or a typing test to see your trends."
                     : "One more session and your trend charts will appear here.")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panel()
            }
        }
    }

    private var report: StatisticsReportView {
        StatisticsReportView(name: profiles.current.name, periodTitle: range.periodTitle,
                             sessions: sessions,
                             difficultKeys: store.difficultKeys().map(\.key),
                             difficultPairs: store.difficultBigrams().map(\.pair),
                             activities: activities,
                             unit: settings.speedUnit, theme: settings.theme(for: .light))
    }

    // MARK: - Courses and activities

    private var activityPanel: some View {
        let rows = activities
        return VStack(alignment: .leading, spacing: 10) {
            Text("Courses and activities").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            if rows.isEmpty {
                Text("Start a course and your progress in each one shows up here.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            } else {
                // Many courses: the table scrolls inside the panel instead of the page growing.
                ViewThatFits(in: .vertical) {
                    activityGrid(rows)
                    ScrollView(.vertical) { activityGrid(rows) }
                }
                Text("Sessions, time, speed and accuracy cover the chosen period; course progress is for all time.")
                    .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }

    private func activityGrid(_ rows: [ActivityReport]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
            GridRow {
                Text("Activity"); Text("Progress"); Text("Sessions"); Text("Time"); Text("Net speed"); Text("Accuracy")
                Text("Last studied")
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.palette.textSecondary)
            Divider().overlay(theme.palette.panelStroke)
            ForEach(rows) { row in
                GridRow {
                    Text(row.title).lineLimit(1)
                    progressCell(row)
                    Text("\(row.sessions)").monospacedDigit()
                    Text(row.seconds >= 60 ? DurationText.minutes(row.seconds / 60) : "–").monospacedDigit()
                    Text(row.averageNetWPM.map { "\(settings.formatSpeed($0)) \(settings.speedUnit.label)" } ?? "–")
                        .monospacedDigit()
                    Text(row.averageAccuracy.map { String(format: "%.1f%%", $0) } ?? "–").monospacedDigit()
                    Group {
                        if let last = row.lastStudied {
                            Text(last, format: .dateTime.month().day())
                        } else {
                            Text("–")
                        }
                    }
                    .foregroundStyle(theme.palette.textSecondary)
                }
                .font(.system(size: 13))
                .foregroundStyle(theme.palette.textPrimary)
                .help(row.bestNetWPM.map { String(localized: "Best: \(settings.formatSpeed($0)) \(settings.speedUnit.label)") } ?? "")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func progressCell(_ row: ActivityReport) -> some View {
        if let progress = row.progress, let done = row.lessonsDone, let count = row.lessonCount {
            HStack(spacing: 8) {
                ProgressView(value: progress).tint(theme.accent).frame(width: 80)
                Text("\(done) of \(count) lessons").font(.system(size: 12)).monospacedDigit()
                    .foregroundStyle(theme.palette.textSecondary)
            }
        } else {
            Text("–").foregroundStyle(theme.palette.textSecondary)
        }
    }

    // MARK: - Keys and letter pairs

    /// The keyboard takes the height the two lists below it leave.
    private var keysAndPairs: some View {
        let speeds = KeySpeed.all(store.data.keyStats)
        return VStack(alignment: .leading, spacing: 14) {
            keysPanel(speeds)
            HStack(alignment: .top, spacing: 14) {
                slowKeysPanel(speeds)
                pairsPanel
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func keysPanel(_ speeds: [KeySpeed]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(keyView == .misses ? "Miss rate by key (all time)" : "Key speed (all time)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Picker("Show", selection: $keyView) {
                    Text("Miss rate").tag(KeyView.misses)
                    Text("Key speed").tag(KeyView.speed)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            Group {
                if keyView == .misses {
                    KeyboardView(layout: model.layout, mode: .heatmap(store.data.keyStats), maxWidth: 760)
                } else {
                    KeyboardView(layout: model.layout,
                                 mode: .speed(Dictionary(speeds.map { ($0.key, $0.relative) }, uniquingKeysWith: { a, _ in a })),
                                 maxWidth: 760)
                }
            }
            .frame(minHeight: 110)
            .frame(maxWidth: .infinity)
            if keyView == .misses {
                HeatmapLegend()
            } else {
                SpeedLegend(usual: KeySpeed.usualSeconds(store.data.keyStats))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }

    private func slowKeysPanel(_ speeds: [KeySpeed]) -> some View {
        let slow = Array(speeds.filter { $0.relative >= KeySpeed.slowFactor }.prefix(8))
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Keys that take longest").font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                Spacer()
                let letters = slow.compactMap { $0.key.count == 1 ? $0.key.first : nil }
                if !letters.isEmpty {
                    Button("Practise these") { model.startReview(keys: letters, wordsToo: true, language: settings.typingLanguage) }
                        .buttonStyle(AccentButtonStyle(prominent: false))
                }
            }
            .padding(.bottom, 6)
            if speeds.isEmpty {
                Text("Key times show up here after a few exercises.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            } else if slow.isEmpty {
                Text("No key stands out: every key takes about your usual time.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            } else {
                let maxTime = max(slow.map(\.seconds).max() ?? 0.1, 0.1)
                ForEach(slow, id: \.key) { item in
                    HStack(spacing: 12) {
                        SmallKeyCap(text: item.key).frame(width: 52, alignment: .leading)
                        GeometryReader { geo in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(theme.accent)
                                .frame(width: max(4, geo.size.width * item.seconds / maxTime))
                        }
                        .frame(height: 12)
                        Text("\(Int((item.seconds * 1000).rounded())) ms")
                            .font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(theme.palette.textPrimary)
                            .frame(width: 70, alignment: .trailing)
                        Text("\(String(format: "%.1f", item.relative))× usual")
                            .font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(theme.palette.textSecondary)
                            .frame(width: 80, alignment: .trailing)
                    }
                    .help("\(item.key): \(item.presses) timed presses")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) // both lists as tall as the taller
        .panel(padding: 16)
    }

    private var pairsPanel: some View {
        let pairs = store.difficultBigrams(limit: 8)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Letter pairs you miss most (all time)").font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true) // wraps beside the button instead of cutting off
                    .layoutPriority(1)
                Spacer()
                if !pairs.isEmpty {
                    Button("Practise these") { model.startReview(keys: [], wordsToo: false, pairs: pairs.map(\.pair),
                                                                     language: settings.typingLanguage) }
                        .buttonStyle(AccentButtonStyle(prominent: false))
                }
            }
            .padding(.bottom, 6)
            if pairs.isEmpty {
                Text("No letter pair stands out yet. Pairs show up here after a few lessons.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            } else {
                let maxRate = max(pairs.map(\.stat.missRate).max() ?? 0.01, 0.01)
                ForEach(pairs, id: \.pair) { item in
                    HStack(spacing: 12) {
                        SmallKeyCap(text: item.pair).frame(width: 52, alignment: .leading)
                        GeometryReader { geo in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(theme.accent)
                                .frame(width: max(4, geo.size.width * item.stat.missRate / maxRate))
                        }
                        .frame(height: 12)
                        Text("\(Int((item.stat.missRate * 100).rounded()))% missed")
                            .font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(theme.palette.textPrimary)
                            .frame(width: 90, alignment: .trailing)
                        Text("\(item.stat.attempts) tries")
                            .font(.system(size: 12)).monospacedDigit()
                            .foregroundStyle(theme.palette.textSecondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .help("\(item.pair): \(item.stat.misses) of \(item.stat.attempts) missed")
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) // both lists as tall as the taller
        .panel(padding: 16)
    }

    // MARK: - Tiles

    private var tiles: some View {
        let s = sessions
        let avgNet = s.isEmpty ? nil : s.map(\.metrics.netWPM).reduce(0, +) / Double(s.count)
        let best = s.map(\.metrics.netWPM).max()
        let avgAcc = s.isEmpty ? nil : s.map(\.metrics.accuracy).reduce(0, +) / Double(s.count)
        let seconds = s.map(\.metrics.duration).reduce(0, +)
        return HStack(spacing: 14) {
            StatTile(title: "Average speed", value: avgNet.map { settings.formatSpeed($0) } ?? "–", unit: settings.speedUnit.label)
            StatTile(title: "Best speed", value: best.map { settings.formatSpeed($0) } ?? "–", unit: settings.speedUnit.label)
            StatTile(title: "Average accuracy", value: avgAcc.map { String(format: "%.1f", $0) } ?? "–", unit: "%")
            StatTile(title: "Practice time", value: formatDuration(seconds), unit: "")
            StatTile(title: "Sessions", value: "\(s.count)", unit: "")
        }
    }

    @ViewBuilder private var startingTestNote: some View {
        if let p = store.progressSinceStartingTest() {
            let unit = settings.speedUnit.label
            let change = settings.speedUnit.value(fromWPM: p.netWPM) - settings.speedUnit.value(fromWPM: p.start.metrics.netWPM)
            Label {
                Text("Starting test on \(p.start.date.formatted(date: .abbreviated, time: .omitted)): \(settings.formatSpeed(p.start.metrics.netWPM)) \(unit) at \(String(format: "%.1f", p.start.metrics.accuracy))%. Your last \(p.sessions) sessions: \(settings.formatSpeed(p.netWPM)) \(unit) at \(String(format: "%.1f", p.accuracy))% (\(change >= 0 ? "+" : "")\(String(format: "%.0f", change)) \(unit)).")
                    .font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: change >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle")
                    .foregroundStyle(theme.accent)
            }
            .foregroundStyle(theme.palette.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel()
        }
    }

    // MARK: - Skill

    @ViewBuilder private var skillPanel: some View {
        if let rating = SkillRating.rate(sessions) {
            let unit = settings.speedUnit.label
            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Skill level").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                    Text(rating.level.title).font(.system(size: 26, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                    SkillSteps(level: rating.level)
                }
                .frame(width: 210, alignment: .leading)
                VStack(alignment: .leading, spacing: 6) {
                    Text("From your last \(rating.sessionsRated) sessions in this period: \(settings.formatSpeed(rating.netWPM)) \(unit) (median) at \(String(format: "%.1f", rating.accuracy))% accuracy.")
                        .font(.system(size: 13)).foregroundStyle(theme.palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let next = rating.level.next {
                        Text("\(next.title) needs \(settings.formatSpeed(next.requirement.wpm)) \(unit) and \(Int(next.requirement.accuracy))% accuracy.")
                            .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    } else {
                        Text("The top level. Keep it up!").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 24) {
                    figure("Efficiency", String(format: "%.0f%%", rating.efficiency),
                           help: "Share of all keys pressed, Backspace included, that ended up as correct text.")
                    figure("Average score", "\(rating.score)", help: "Net speed × accuracy × efficiency × 10, averaged.")
                }
            }
            .panel(padding: 18)
        } else if !sessions.isEmpty {
            Text("Your skill level appears after \(SkillRating.minimumSessions) sessions in this period.")
                .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .panel(padding: 14)
        }
    }

    private func figure(_ title: LocalizedStringKey, _ value: String, help: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            Text(value).font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(theme.palette.textPrimary)
        }
        .help(help)
    }

    private func formatDuration(_ seconds: Double) -> String {
        DurationText.minutes(seconds / 60)
    }

    // MARK: - Table

    /// Every session in the chosen period, newest first. The heading row stays put; the rows scroll.
    private var recentTable: some View {
        let rows = Array(sessions.reversed())
        return VStack(alignment: .leading, spacing: 10) {
            Text("Recent sessions").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            historyRow(date: Text("Date"), activity: Text("Activity"), speed: Text("Net speed"),
                       accuracy: Text("Accuracy"), rhythm: Text("Rhythm"), result: Text("Result"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.palette.textSecondary)
                .padding(.trailing, 12)
            Divider().overlay(theme.palette.panelStroke)
            if rows.isEmpty {
                Text("Nothing here yet.").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            } else {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(rows) { r in
                            historyRow(date: Text(r.date, format: .dateTime.month().day().hour().minute()),
                                       activity: Text(r.title),
                                       speed: Text("\(settings.formatSpeed(r.metrics.netWPM)) \(settings.speedUnit.label)"),
                                       accuracy: Text(String(format: "%.1f%%", r.metrics.accuracy)),
                                       rhythm: Text(r.metrics.rhythm.label),
                                       result: resultLabel(r))
                                .font(.system(size: 13))
                                .foregroundStyle(theme.palette.textPrimary)
                        }
                    }
                    .padding(.trailing, 12) // room for the scroll bar
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel()
    }

    /// One row of the history table; the heading uses the same column widths.
    private func historyRow<ResultCell: View>(date: Text, activity: Text, speed: Text, accuracy: Text, rhythm: Text,
                                              result: ResultCell) -> some View {
        HStack(spacing: 18) {
            date.lineLimit(1).frame(width: 130, alignment: .leading)
            activity.lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            speed.monospacedDigit().lineLimit(1).frame(width: 90, alignment: .leading)
            accuracy.monospacedDigit().lineLimit(1).frame(width: 80, alignment: .leading)
            rhythm.lineLimit(1).frame(width: 100, alignment: .leading)
            result.lineLimit(1).frame(width: 110, alignment: .leading)
        }
    }

    @ViewBuilder private func resultLabel(_ r: SessionRecord) -> some View {
        switch r.passed {
        case .some(true): Label("Passed", systemImage: "checkmark.circle.fill").foregroundStyle(theme.palette.success)
        case .some(false): Label("Retry", systemImage: "arrow.counterclockwise").foregroundStyle(theme.palette.warning)
        case .none: Text(r.kind.label).foregroundStyle(theme.palette.textSecondary)
        }
    }
}

struct StatTile: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let value: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(theme.palette.textPrimary)
                if !unit.isEmpty {
                    Text(unit).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }
}

/// One measure over time: a single accent line (no legend), recessive grid, hover crosshair + tooltip.
struct TrendChart: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let records: [SessionRecord]
    let value: (SessionRecord) -> Double
    let format: (Double) -> String
    let yDomain: ClosedRange<Double>?
    var chartHeight: CGFloat = 220
    /// When set, the chart shrinks down to this height to fit the space it's given, and grows up to `chartHeight`.
    var minChartHeight: CGFloat? = nil

    @Local private var hoverDate: Date?

    private var selected: SessionRecord? {
        guard let hoverDate else { return nil }
        return records.min { abs($0.date.timeIntervalSince(hoverDate)) < abs($1.date.timeIntervalSince(hoverDate)) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            chart
                .frame(minHeight: minChartHeight ?? chartHeight, maxHeight: chartHeight)
        }
        .frame(maxWidth: .infinity)
        .panel()
    }

    /// Axis labels for the time the chart covers: times within one day, day and time across a couple of
    /// days, dates beyond that (otherwise every label of a one-day chart reads the same date).
    private var axisDateFormat: Date.FormatStyle {
        let dates = records.map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return .dateTime.month().day() }
        let span = last.timeIntervalSince(first)
        if Calendar.current.isDate(first, inSameDayAs: last) { return .dateTime.hour().minute() }
        if span < 3 * 86_400 { return .dateTime.weekday(.abbreviated).hour() }
        return .dateTime.month().day()
    }

    @ViewBuilder private var chart: some View {
        let base = Chart {
            ForEach(records) { r in
                LineMark(x: .value("Date", r.date), y: .value(title, value(r)))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(theme.accent)
                PointMark(x: .value("Date", r.date), y: .value(title, value(r)))
                    .symbolSize(selected?.id == r.id ? 110 : 50)
                    .foregroundStyle(theme.accent)
            }
            if let s = selected {
                RuleMark(x: .value("Date", s.date))
                    .foregroundStyle(theme.palette.textSecondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, spacing: 6, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(format(value(s))).font(.system(size: 13, weight: .semibold))
                            Text(s.title).font(.system(size: 11)).lineLimit(1)
                            Text(s.date, format: .dateTime.month().day().hour().minute()).font(.system(size: 11))
                                .foregroundStyle(theme.palette.textSecondary)
                        }
                        .foregroundStyle(theme.palette.textPrimary)
                        .padding(8)
                        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.palette.panelStroke))
                    }
            }
        }
        .chartXSelection(value: $hoverDate)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                AxisGridLine().foregroundStyle(theme.palette.grid)
                AxisValueLabel(format: axisDateFormat).foregroundStyle(theme.palette.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(theme.palette.grid)
                AxisValueLabel().foregroundStyle(theme.palette.textSecondary)
            }
        }
        if let yDomain {
            base.chartYScale(domain: yDomain)
        } else {
            base
        }
    }
}

/// A compact key cap for the statistics lists, so eight rows fit beside each other under the keyboard.
private struct SmallKeyCap: View {
    @Environment(\.theme) private var theme
    let text: String

    var body: some View {
        (text == " " ? Text("space") : Text(verbatim: text))
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .frame(minWidth: 24, minHeight: 22)
            .padding(.horizontal, 4)
            .foregroundStyle(theme.palette.keyText)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(theme.palette.key))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(theme.palette.keyStroke))
    }
}

/// Five bars for the five skill levels, filled up to the current one.
struct SkillSteps: View {
    @Environment(\.theme) private var theme
    let level: SkillLevel

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SkillLevel.allCases, id: \.self) { step in
                Capsule()
                    .fill(step <= level ? theme.accent : theme.palette.panelStroke)
                    .frame(width: 34, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Level \(level.rawValue + 1) of \(SkillLevel.allCases.count)")
    }
}
