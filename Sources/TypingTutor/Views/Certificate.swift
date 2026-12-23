import AppKit
import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// A printable typing-test certificate (A4 landscape). Always drawn in light colours for print.
struct CertificateView: View {
    let name: String
    let record: SessionRecord
    let unit: SpeedUnit
    let accent: Color

    static let pageSize = CGSize(width: 842, height: 595)

    private var testTitle: String { TestTitle.textTitle(from: record.title) }
    private let ink = Color(hex: 0x1E2A44)
    private let muted = Color(hex: 0x5B6785)

    var body: some View {
        ZStack {
            Color.white
            RoundedRectangle(cornerRadius: 6).strokeBorder(accent, lineWidth: 6).padding(22)
            RoundedRectangle(cornerRadius: 4).strokeBorder(accent.opacity(0.35), lineWidth: 1.5).padding(36)

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 34, height: 34)
                    Text(AppInfo.name.uppercased()).font(.system(size: 13, weight: .bold)).tracking(3).foregroundStyle(accent)
                }
                .padding(.top, 58)

                Text("Certificate of Typing Skill")
                    .font(.system(size: 38, weight: .bold, design: .serif))
                    .foregroundStyle(ink)
                    .padding(.top, 18)

                Text("This certifies that").font(.system(size: 15, design: .serif)).italic().foregroundStyle(muted)
                    .padding(.top, 18)
                Text(name.isEmpty ? "—" : name)
                    .font(.system(size: 34, weight: .semibold, design: .serif))
                    .foregroundStyle(ink)
                    .padding(.top, 6)
                Rectangle().fill(accent.opacity(0.5)).frame(width: 360, height: 1).padding(.top, 4)

                Text("completed the typing test “\(testTitle)” with these results:")
                    .font(.system(size: 15, design: .serif)).foregroundStyle(muted)
                    .padding(.top, 14)

                HStack(spacing: 0) {
                    figure(value: String(format: "%.0f", unit.value(fromWPM: record.metrics.netWPM)), label: "Net speed (\(unit.label))")
                    divider
                    figure(value: String(format: "%.1f%%", record.metrics.accuracy), label: "Accuracy")
                    divider
                    figure(value: String(format: "%.0f", unit.value(fromWPM: record.metrics.grossWPM)), label: "Gross speed (\(unit.label))")
                }
                .padding(.top, 22)

                Spacer(minLength: 0)

                HStack(alignment: .bottom) {
                    footerField(record.date.formatted(date: .long, time: .omitted), label: "Date")
                    Spacer()
                    footerField(durationText, label: "Test duration")
                    Spacer()
                    footerField(" ", label: "Signature")
                }
                .padding(.horizontal, 90)
                .padding(.bottom, 62)
            }
        }
        .frame(width: Self.pageSize.width, height: Self.pageSize.height)
        .environment(\.colorScheme, .light)
    }

    private var durationText: String {
        DurationText.seconds(record.metrics.duration, wide: true)
    }

    private var divider: some View {
        Rectangle().fill(accent.opacity(0.3)).frame(width: 1, height: 60)
    }

    private func figure(value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(ink)
            Text(label).font(.system(size: 12, weight: .medium)).foregroundStyle(muted)
        }
        .frame(width: 200)
    }

    private func footerField(_ value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 14, design: .serif)).foregroundStyle(ink).frame(minWidth: 160)
            Rectangle().fill(muted.opacity(0.6)).frame(width: 170, height: 1)
            Text(label).font(.system(size: 11)).foregroundStyle(muted)
        }
    }
}

enum CertificateExporter {
    /// Renders a view to a one-page vector PDF at `url`, sized to the view.
    @MainActor
    static func writePDF<V: View>(_ view: V, to url: URL) -> Bool {
        let renderer = ImageRenderer(content: view)
        var ok = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            ctx.beginPDFPage(nil)
            draw(ctx)
            ctx.endPDFPage()
            ctx.closePDF()
            ok = true
        }
        return ok
    }

    @MainActor
    static func save(_ view: CertificateView) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = String(localized: "Typing Certificate \(view.record.date.formatted(.iso8601.year().month().day()))") + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if writePDF(view, to: url) { NSWorkspace.shared.open(url) }
    }
}

/// Sheet: preview the certificate, edit the name, save as PDF (open it in Preview to print).
struct CertificateSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(ProfileDirectory.self) private var profiles
    let record: SessionRecord
    @Local private var name = ""

    var body: some View {
        let view = CertificateView(name: name, record: record, unit: settings.speedUnit,
                                   accent: settings.accent.color(dark: false))
        VStack(spacing: 16) {
            Text("Typing certificate").font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            view
                .scaleEffect(0.72)
                .frame(width: CertificateView.pageSize.width * 0.72, height: CertificateView.pageSize.height * 0.72)
                .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
            // Pinned to the preview's width; the name field gives way so nothing wraps.
            HStack(spacing: 10) {
                Text("Name on certificate").foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
                TextField("Your name", text: $name).frame(minWidth: 140, maxWidth: 260)
                Spacer(minLength: 10)
                Button("Cancel") { dismiss() }.buttonStyle(AccentButtonStyle(prominent: false))
                Button("Save as PDF…") {
                    let trimmed = name.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty { profiles.rename(profiles.currentID, to: trimmed) }
                    CertificateExporter.save(view)
                    dismiss()
                }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
            .frame(width: CertificateView.pageSize.width * 0.72)
        }
        .padding(24)
        .background(theme.palette.panel)
        .onAppear { name = profiles.current.name }
    }
}
