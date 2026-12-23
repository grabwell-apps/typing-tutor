import AppKit
import TypingTutorCore
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// A printable one-page (A4 portrait) progress report: summary figures, the two trend charts,
/// difficult keys and pairs, and the latest sessions.
struct StatisticsReportView: View {
    let name: String
    let periodTitle: String
    let sessions: [SessionRecord]
    let difficultKeys: [String]
    let difficultPairs: [String]
    var activities: [ActivityReport] = []
    let unit: SpeedUnit
    let theme: Theme

    static let size = CGSize(width: 595, height: 842)

    private var ink: Color { Color(hex: 0x1E2A44) }
    private var muted: Color { Color(hex: 0x5B6785) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Typing progress report").font(.system(size: 18, weight: .bold)).foregroundStyle(ink)
                    Text("\(name) · \(periodTitle) · created \(Date().formatted(date: .long, time: .omitted))")
                        .font(.system(size: 10)).foregroundStyle(muted)
                }
                Spacer()
                Text(AppInfo.name.uppercased()).font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(theme.accent)
            }

            HStack(spacing: 10) {
                figure("Average speed", sessions.isEmpty ? "–" : speed(sessions.map(\.metrics.netWPM).reduce(0, +) / Double(sessions.count)))
                figure("Best speed", sessions.map(\.metrics.netWPM).max().map(speed) ?? "–")
                figure("Average accuracy", sessions.isEmpty ? "–"
                       : String(format: "%.1f%%", sessions.map(\.metrics.accuracy).reduce(0, +) / Double(sessions.count)))
                figure("Practice time", minutes(sessions.map(\.metrics.duration).reduce(0, +)))
                figure("Sessions", "\(sessions.count)")
            }

            if sessions.count >= 2 {
                TrendChart(title: "Net speed (\(unit.label))", records: sessions,
                           value: { unit.value(fromWPM: $0.metrics.netWPM) },
                           format: { String(format: "%.0f", $0) }, yDomain: nil, chartHeight: 150)
                TrendChart(title: "Accuracy (%)", records: sessions,
                           value: { $0.metrics.accuracy },
                           format: { String(format: "%.1f%%", $0) },
                           yDomain: max(0, (sessions.map(\.metrics.accuracy).min() ?? 80) - 3)...100, chartHeight: 150)
            }

            HStack(alignment: .top, spacing: 24) {
                list("Keys to practise", difficultKeys.isEmpty ? String(localized: "None stand out yet.") : difficultKeys.joined(separator: "  "))
                list("Letter pairs to practise", difficultPairs.isEmpty ? String(localized: "None stand out yet.") : difficultPairs.joined(separator: "  "))
            }

            if !activities.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Courses and activities").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                        GridRow {
                            Text("Activity"); Text("Lessons done"); Text("Sessions"); Text("Time"); Text("Net speed"); Text("Accuracy")
                        }
                        .font(.system(size: 9, weight: .semibold)).foregroundStyle(muted)
                        ForEach(activities) { row in
                            GridRow {
                                Text(row.title).lineLimit(1)
                                Text(row.lessonsDone.map { done in "\(done) / \(row.lessonCount ?? 0)" } ?? "–")
                                Text("\(row.sessions)")
                                Text(row.seconds >= 60 ? minutes(row.seconds) : "–")
                                Text(row.averageNetWPM.map { "\(speed($0)) \(unit.label)" } ?? "–")
                                Text(row.averageAccuracy.map { String(format: "%.1f%%", $0) } ?? "–")
                            }
                            .font(.system(size: 9)).foregroundStyle(ink)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Latest sessions").font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                    GridRow {
                        Text("Date"); Text("Activity"); Text("Net speed"); Text("Accuracy")
                    }
                    .font(.system(size: 9, weight: .semibold)).foregroundStyle(muted)
                    ForEach(sessions.suffix(activities.isEmpty ? 10 : 6).reversed()) { r in
                        GridRow {
                            Text(r.date, format: .dateTime.year().month().day())
                            Text(r.title).lineLimit(1)
                            Text("\(speed(r.metrics.netWPM)) \(unit.label)")
                            Text(String(format: "%.1f%%", r.metrics.accuracy))
                        }
                        .font(.system(size: 9)).foregroundStyle(ink)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(36)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(Color.white)
        .environment(\.theme, theme)
        .environment(\.colorScheme, .light)
    }

    private func speed(_ wpm: Double) -> String { String(format: "%.0f", unit.value(fromWPM: wpm)) }

    private func minutes(_ seconds: Double) -> String {
        DurationText.minutes(seconds / 60)
    }

    private func figure(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 9)).foregroundStyle(muted)
            Text(value).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(hex: 0xF3F5FA), in: RoundedRectangle(cornerRadius: 6))
    }

    private func list(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
            Text(value).font(.system(size: 12, design: .monospaced)).foregroundStyle(ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Save statistics as CSV or PDF, or print the report.
enum StatisticsExporter {
    @MainActor
    static func saveCSV(_ sessions: [SessionRecord], name: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = String(localized: "\(AppInfo.name) sessions - \(name)") + ".csv"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try StatsExport.csv(sessions).write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @MainActor
    static func savePDF(_ report: StatisticsReportView) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = String(localized: "\(AppInfo.name) report - \(report.name)") + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if CertificateExporter.writePDF(report, to: url) { NSWorkspace.shared.open(url) }
    }

    @MainActor
    static func print(_ report: StatisticsReportView) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(AppInfo.name)-report-\(UUID().uuidString).pdf")
        guard CertificateExporter.writePDF(report, to: url), let document = PDFDocument(url: url) else { return }
        let info = NSPrintInfo.shared
        info.orientation = .portrait
        guard let operation = document.printOperation(for: info, scalingMode: .pageScaleToFit, autoRotate: false) else { return }
        operation.showsPrintPanel = true
        operation.run()
    }
}
