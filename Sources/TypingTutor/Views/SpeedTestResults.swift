import AppKit
import Charts
import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// The end of a speed test: speed and accuracy large, the personal best, a per-second chart, the details, and an
/// image of the result to paste into a chat or save.
struct SpeedTestResultView: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    @Environment(ProfileDirectory.self) private var profiles
    let run: SpeedTestRun
    let result: SpeedTestResult
    let onNewTest: () -> Void
    let onRepeat: () -> Void

    @Local private var certificateRecord: SessionRecord?
    @Local private var copied = false

    private var m: SessionMetrics { result.record.metrics }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    headline.frame(width: 250)
                    SpeedChart(samples: result.samples)
                        .frame(maxWidth: .infinity)
                        .panel(padding: 16)
                }
                .fixedSize(horizontal: false, vertical: true)
                details
                actions
            }
        }
        .scrollIndicators(.automatic)
        // Tab or Return starts a new test, as while typing.
        .background(KeyCapture(onEvent: { if $0 == .character("\n") { onNewTest() } }, onTab: onNewTest).opacity(0))
        .sheet(item: $certificateRecord) { CertificateSheet(record: $0) }
    }

    // MARK: - Headline

    private var headline: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Speed").font(.system(size: 13, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: settings.formatSpeed(m.netWPM))
                        .font(.system(size: 64, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(theme.accent)
                    Text(verbatim: settings.speedUnit.label)
                        .font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("Accuracy").font(.system(size: 13, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
                Text(verbatim: String(format: "%.1f%%", m.accuracy))
                    .font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(theme.palette.textPrimary)
            }
            bestNote
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel(padding: 18)
    }

    @ViewBuilder private var bestNote: some View {
        if !result.saved {
            Label("Too short to save: type at least 10 keys.", systemImage: "info.circle")
                .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
        } else if result.isNewBest {
            Label(result.previousBest == nil ? LocalizedStringKey("Your first result for this test")
                  : LocalizedStringKey("New personal best"), systemImage: "trophy.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.accent)
            if let previous = result.previousBest {
                Text("Up from \(settings.formatSpeed(previous.metrics.netWPM)) \(settings.speedUnit.label)")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
        } else if let best = result.previousBest {
            Text("Your best: \(settings.formatSpeed(best.metrics.netWPM)) \(settings.speedUnit.label)")
                .font(.system(size: 13, weight: .medium)).foregroundStyle(theme.palette.textSecondary)
        }
    }

    // MARK: - Details

    private var details: some View {
        let chars = result.characters
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 26) {
                ForEach(0..<6, id: \.self) { detail($0, chars) }
                Spacer(minLength: 0)
            }
            Grid(alignment: .leading, horizontalSpacing: 26, verticalSpacing: 10) {
                GridRow { ForEach(0..<3, id: \.self) { detail($0, chars) } }
                GridRow { ForEach(3..<6, id: \.self) { detail($0, chars) } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .panel(padding: 14)
    }

    /// Test, raw speed, consistency, characters, time, keys to watch.
    @ViewBuilder private func detail(_ index: Int, _ chars: SpeedCharacters) -> some View {
        switch index {
        case 0: ResultDetail("Test", run.options.title)
        case 1:
            ResultDetail("Raw speed", "\(settings.formatSpeed(m.grossWPM)) \(settings.speedUnit.label)")
                .help("Every key pressed, right or wrong, as speed.")
        case 2:
            ResultDetail("Consistency", result.consistency.map { String(format: "%.0f%%", $0) } ?? "–")
                .help("How even your speed stayed from second to second.")
        case 3:
            ResultDetail("Characters", "\(chars.correct) / \(chars.wrong) / \(chars.extra) / \(chars.missed)")
                .help("Correct / wrong / extra / missed. Extra letters were typed where a space was due; missed ones were skipped with Space.")
        case 4: ResultDetail("Time", DurationText.seconds(m.duration))
        default:
            ResultDetail("Keys to watch", result.keysToWatch.isEmpty ? "–"
                         : result.keysToWatch.prefix(5).map { $0 == " " ? "␣" : $0 }.joined(separator: " "))
        }
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: 10) {
            Button(action: onNewTest) { Label("New test", systemImage: "arrow.clockwise") }
                .buttonStyle(AccentButtonStyle())
                .help("New test (Tab or Return)")
            Button(action: onRepeat) { Label("Same words again", systemImage: "repeat") }
                .buttonStyle(AccentButtonStyle(prominent: false))
            Spacer()
            if result.saved {
                Button(action: copyImage) {
                    Label(copied ? LocalizedStringKey("Copied") : LocalizedStringKey("Copy result image"),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(AccentButtonStyle(prominent: false))
                .help("Copies a picture of your result, ready to paste into a chat or an email.")
                Button(action: saveImage) { Label("Save image…", systemImage: "square.and.arrow.down") }
                    .buttonStyle(AccentButtonStyle(prominent: false))
                Button { certificateRecord = result.record } label: { Label("Certificate", systemImage: "rosette") }
                    .buttonStyle(AccentButtonStyle(prominent: false))
            }
        }
    }

    private var card: SpeedShareCard {
        SpeedShareCard(name: profiles.current.name, record: result.record, options: run.options,
                       languageName: run.language.name, samples: result.samples, unit: settings.speedUnit,
                       accent: settings.accent.color(dark: false), isNewBest: result.isNewBest && result.previousBest != nil)
    }

    private func copyImage() {
        guard let image = SpeedShareCard.image(card), let tiff = image.tiffRepresentation else { return }
        // PNG for chat apps and browsers, TIFF for older Mac apps.
        let item = NSPasteboardItem()
        if let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { item.setData(png, forType: .png) }
        item.setData(tiff, forType: .tiff)
        let board = NSPasteboard.general
        board.clearContents()
        board.writeObjects([item])
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
    }

    private func saveImage() {
        guard let image = SpeedShareCard.image(card), let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = String(localized: "Speed Test \(result.record.date.formatted(.iso8601.year().month().day()))") + ".png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? png.write(to: url)
    }
}

/// Speed second by second: net speed so far (the accent line), the raw speed of each second (grey), and the
/// seconds with wrong keys (marked on the speed line). Hover shows that second's figures.
struct SpeedChart: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let samples: [SpeedSample]

    @Local private var hover: Double?

    private var speedName: String { String(localized: "Speed") }
    private var rawName: String { String(localized: "Raw speed") }
    private var errorsName: String { String(localized: "Errors") }

    private var selected: SpeedSample? {
        guard let hover else { return nil }
        return samples.min { abs($0.second - hover) < abs($1.second - hover) }
    }

    private func value(_ wpm: Double) -> Double { settings.speedUnit.value(fromWPM: wpm) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Speed through the test").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            if samples.count < 2 {
                Text("Too short for a chart.").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                chart.frame(minHeight: 200, maxHeight: 240)
            }
        }
    }

    private var chart: some View {
        Chart {
            ForEach(samples, id: \.second) { s in
                LineMark(x: .value("Second", s.second), y: .value("Speed", value(s.rawWPM)), series: .value("Series", rawName))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(by: .value("Series", rawName))
            }
            ForEach(samples, id: \.second) { s in
                LineMark(x: .value("Second", s.second), y: .value("Speed", value(s.netWPM)), series: .value("Series", speedName))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(by: .value("Series", speedName))
            }
            ForEach(samples.filter { $0.errors > 0 }, id: \.second) { s in
                PointMark(x: .value("Second", s.second), y: .value("Speed", value(s.netWPM)))
                    .symbol(.cross)
                    .symbolSize(Double(min(s.errors, 4)) * 30 + 40)
                    .foregroundStyle(by: .value("Series", errorsName))
            }
            if let s = selected {
                RuleMark(x: .value("Second", s.second))
                    .foregroundStyle(theme.palette.textSecondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        tooltip(s)
                    }
            }
        }
        .chartForegroundStyleScale(domain: [speedName, rawName, errorsName],
                                   range: [theme.accent, theme.palette.textSecondary.opacity(0.55), theme.palette.error])
        .chartLegend(position: .top, alignment: .leading, spacing: 8)
        .chartXSelection(value: $hover)
        .chartXScale(domain: 0...(samples.last?.second ?? 1))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { v in
                AxisGridLine().foregroundStyle(theme.palette.grid)
                AxisValueLabel {
                    if let s = v.as(Double.self) { Text(verbatim: "\(Int(s)) s") }
                }
                .foregroundStyle(theme.palette.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(theme.palette.grid)
                AxisValueLabel().foregroundStyle(theme.palette.textSecondary)
            }
        }
        .accessibilityLabel("Speed through the test")
    }

    private func tooltip(_ s: SpeedSample) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Second \(Int(s.second.rounded(.up)))").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            Text(verbatim: "\(speedName): \(settings.formatSpeed(s.netWPM)) \(settings.speedUnit.label)")
                .font(.system(size: 12, weight: .semibold))
            Text(verbatim: "\(rawName): \(settings.formatSpeed(s.rawWPM)) \(settings.speedUnit.label)").font(.system(size: 11))
            if s.errors == 1 {
                Text("1 wrong key").font(.system(size: 11))
            } else if s.errors > 1 {
                Text("\(s.errors) wrong keys").font(.system(size: 11))
            }
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(8)
        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.palette.panelStroke))
    }
}

/// The picture of a result for sharing: name, speed, accuracy, test and date, with a small speed line. Always in
/// light colours, so it reads the same pasted anywhere.
struct SpeedShareCard: View {
    let name: String
    let record: SessionRecord
    let options: SpeedTestOptions
    let languageName: String
    let samples: [SpeedSample]
    let unit: SpeedUnit
    let accent: Color
    var isNewBest = false

    static let size = CGSize(width: 640, height: 340)
    private let ink = Color(hex: 0x1E2A44)
    private let muted = Color(hex: 0x5B6785)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 30, height: 30)
                Text(verbatim: AppInfo.name).font(.system(size: 15, weight: .bold)).foregroundStyle(ink)
                Text("Speed Test").font(.system(size: 15)).foregroundStyle(muted)
                Spacer()
                if isNewBest {
                    Label("New personal best", systemImage: "trophy.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(accent, in: Capsule())
                }
            }
            if !name.isEmpty {
                Text(verbatim: name).font(.system(size: 20, weight: .semibold)).foregroundStyle(ink).padding(.top, 18)
            }
            HStack(alignment: .bottom, spacing: 34) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: String(format: "%.0f", unit.value(fromWPM: record.metrics.netWPM)))
                            .font(.system(size: 76, weight: .bold, design: .rounded)).foregroundStyle(accent)
                        Text(verbatim: unit.label).font(.system(size: 22, weight: .semibold)).foregroundStyle(muted)
                    }
                    Text(verbatim: String(format: "%.1f%% ", record.metrics.accuracy) + String(localized: "accuracy"))
                        .font(.system(size: 18, weight: .medium)).foregroundStyle(ink)
                }
                if samples.count >= 2 {
                    Chart(samples, id: \.second) { s in
                        AreaMark(x: .value("Second", s.second), y: .value("Speed", s.netWPM))
                            .interpolationMethod(.monotone)
                            .foregroundStyle(LinearGradient(colors: [accent.opacity(0.22), accent.opacity(0.03)],
                                                            startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Second", s.second), y: .value("Speed", s.netWPM))
                            .interpolationMethod(.monotone)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .foregroundStyle(accent)
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .chartYScale(domain: 0...max(10, (samples.map(\.netWPM).max() ?? 10) * 1.15))
                    .frame(height: 120)
                }
            }
            .padding(.top, 6)
            Spacer(minLength: 0)
            Text(verbatim: [options.title, languageName, record.date.formatted(date: .long, time: .omitted)].joined(separator: " · "))
                .font(.system(size: 13)).foregroundStyle(muted)
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(Color.white)
        .overlay(alignment: .top) { Rectangle().fill(accent).frame(height: 6) }
        .environment(\.colorScheme, .light)
    }

    /// The card as a picture at twice its size (sharp on Retina screens and in chats).
    @MainActor
    static func image(_ card: SpeedShareCard) -> NSImage? {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { return nil }
        return NSImage(cgImage: cg, size: size)
    }
}
