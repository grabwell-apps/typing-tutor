import TypingTutorCore
import SwiftUI

/// Every typing test taken, newest first. Choosing one shows its full result again, read-only.
/// Presented as a sheet from the Typing Test page.
struct CompletedTestsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Local private var selectedID: UUID?
    @Local private var certificateRecord: SessionRecord?

    init() {}

    private var tests: [SessionRecord] {
        // Tests stopped before their end are kept apart from the history; they're listed here, marked "Interrupted".
        (store.data.sessions.filter { $0.kind == .test } + store.data.interruptedTests).sorted { $0.date > $1.date }
    }

    var body: some View {
        let all = tests
        let selected = selectedID.flatMap { id in all.first { $0.id == id } }
        VStack(spacing: 0) {
            header(selected: selected, count: all.filter { $0.stoppedAt == nil }.count)
            Divider()
            if let selected {
                SavedTestResult(record: selected,
                                review: { keys in
                                    dismiss()
                                    model.reviewKeysToWatch(keys, settings: settings)
                                })
                    .id(selected.id)
            } else if all.isEmpty {
                Text("No typing tests yet. Take one, and it will be listed here.")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list(all)
            }
        }
        .frame(width: 900, height: 660)
        .background(theme.palette.background)
        .sheet(item: $certificateRecord) { CertificateSheet(record: $0) }
    }

    private func header(selected: SessionRecord?, count: Int) -> some View {
        HStack(spacing: 12) {
            if selected != nil {
                Button {
                    selectedID = nil
                } label: {
                    Label("All tests", systemImage: "chevron.backward")
                }
                .buttonStyle(AccentButtonStyle(prominent: false))
                .keyboardShortcut(.cancelAction)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Completed tests").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                Text("Tests taken: \(count)").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            // A saved result's certificate button sits here, so the result itself fits the sheet without scrolling.
            if let selected, !selected.metrics.isTooShort, selected.stoppedAt == nil {
                Button {
                    certificateRecord = selected
                } label: {
                    Label("Certificate", systemImage: "rosette")
                }
                .buttonStyle(AccentButtonStyle(prominent: false))
            }
            Button("Done") { dismiss() }
                .buttonStyle(AccentButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
        .padding(20)
    }

    private func list(_ tests: [SessionRecord]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Text").frame(maxWidth: .infinity, alignment: .leading)
                Text("Date").frame(width: 175, alignment: .leading)
                Text("Net speed").frame(width: 90, alignment: .trailing)
                Text("Accuracy").frame(width: 80, alignment: .trailing)
                Text("Result").frame(width: 100, alignment: .leading)
                Spacer().frame(width: 14)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(theme.palette.textSecondary)
            .padding(.horizontal, 32)
            .padding(.vertical, 10)
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(tests) { record in
                        CompletedTestRow(record: record) { selectedID = record.id }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
    }
}

private struct CompletedTestRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let record: SessionRecord
    let open: () -> Void
    @Local private var hovering = false

    var body: some View {
        let m = record.metrics
        Button(action: open) {
            HStack(spacing: 12) {
                Text(verbatim: TestTitle.textTitle(from: record.title))
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(record.date, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                    .foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(1).frame(width: 175, alignment: .leading)
                Text(verbatim: m.isTooShort ? "–" : "\(settings.formatSpeed(m.netWPM)) \(settings.speedUnit.label)")
                    .monospacedDigit()
                    .frame(width: 90, alignment: .trailing)
                Text(verbatim: m.isTooShort ? "–" : String(format: "%.1f%%", m.accuracy))
                    .monospacedDigit()
                    .frame(width: 80, alignment: .trailing)
                result.frame(width: 100, alignment: .leading)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(width: 14)
            }
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(hovering ? theme.accent.opacity(0.08) : theme.palette.panel))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityHint("Shows the full result")
    }

    /// Passed or not, when the test had a pass mark; "Interrupted" when it was stopped before its end.
    @ViewBuilder private var result: some View {
        if record.stoppedAt != nil {
            Label("Interrupted", systemImage: "stop.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.palette.textSecondary)
        } else if let passed = record.passed {
            Label(passed ? "Passed" : "Not passed", systemImage: passed ? "checkmark.seal.fill" : "xmark.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(passed ? theme.palette.success : theme.palette.warning)
        }
    }
}

/// A saved test's result, as the results screen showed it: title and banner, figures, coach's note, keys to watch
/// and time savings. It fits the 900×660 sheet without scrolling; the certificate button is in the sheet's header.
private struct SavedTestResult: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    let record: SessionRecord
    let review: ([String]) -> Void

    var body: some View {
        let m = record.metrics
        let keys = record.missedKeys ?? []
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: TestTitle.textTitle(from: record.title))
                        .font(.system(size: 20, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(record.date, format: .dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
                        .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if record.stoppedAt != nil {
                    InterruptedBanner(stoppedAt: record.stoppedAt).frame(maxWidth: 440)
                } else if let passed = record.passed {
                    TestPassBanner(passed: passed).frame(maxWidth: 440)
                }
            }

            if m.isTooShort {
                Text("That was too short to score.")
                    .font(.system(size: 15))
                    .foregroundStyle(theme.palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .panel()
            } else {
                ResultScoreCards(metrics: m)
                HStack(alignment: .top, spacing: 14) {
                    CoachNoteCard(note: record.stoppedAt != nil
                                    ? Feedback.interruptedNote(m, stoppedAt: record.stoppedAt, goal: settings.goal.accuracy)
                                    : Feedback.comment(accuracy: m.accuracy, goal: settings.goal.accuracy, netWPM: m.netWPM,
                                                       canRaiseGoal: settings.goal != .expert && record.passed != false),
                                  keys: keys, pairs: record.missedPairs ?? [],
                                  reviewKeys: { review(keys) })
                    if TimeSavingsCard.hasEstimate(m, settings: settings) {
                        TimeSavingsCard(metrics: m).frame(width: 360)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 860)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(16)
    }
}
