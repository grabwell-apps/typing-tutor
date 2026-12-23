import TypingTutorCore
import SwiftUI

/// The lesson's tip, with a link to every tip.
struct TipCard: View {
    @Environment(\.theme) private var theme
    let tip: TypingTip
    @Local private var showAll = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "lightbulb")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(theme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text("Tip: \(tip.title)").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                Text(verbatim: tip.body).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button("All tips") { showAll = true }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.accent)
        }
        .padding(14)
        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .combine)
        .sheet(isPresented: $showAll) { TipsSheet() }
    }
}

/// Shown on the first lesson until its first exercise is done: how to sit, where the hands go, where to look.
struct GettingReadyCard: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Before you start").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14, alignment: .top), GridItem(.flexible(), alignment: .top)],
                      alignment: .leading, spacing: 14) {
                ForEach(TypingTips.gettingReady) { tip in
                    TipLine(tip: tip)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.accent.opacity(0.35)))
    }
}

/// Every tip, in a sheet.
struct TipsSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Typing tips").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(TypingTips.all) { TipLine(tip: $0) }
                }
                .padding(20)
            }
        }
        .frame(width: 520, height: 560)
        .background(theme.palette.panel)
    }
}

private struct TipLine: View {
    @Environment(\.theme) private var theme
    let tip: TypingTip

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: tip.symbol)
                .font(.system(size: 18))
                .foregroundStyle(theme.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: tip.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                Text(verbatim: tip.body).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
