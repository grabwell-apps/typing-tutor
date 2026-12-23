import AppKit
import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// Settings › Language: packs added on top of the built-in typing languages, the ones the pack server offers,
/// and installing a pack file by hand.
struct LanguagePacksEditor: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    @Environment(PackStore.self) private var packs

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Language packs").font(.system(size: 13, weight: .semibold))
            if packs.added.isEmpty {
                Text("Every typing language is built in. A pack file adds a newer version or another language.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            // Many packs on offer: the list scrolls inside the Settings panel instead of growing the page.
            ViewThatFits(in: .vertical) {
                packRows
                ScrollView(.vertical) { packRows.padding(.trailing, 12).frame(maxWidth: .infinity, alignment: .leading) }
            }

            HStack(spacing: 10) {
                if packs.isConfigured {
                    Button("Check for packs") { packs.refreshCatalog() }.buttonStyle(AccentButtonStyle(prominent: false))
                }
                Button("Install from file…", action: installFromFile).buttonStyle(AccentButtonStyle(prominent: false))
            }
            if let message = packs.message {
                Text(verbatim: message).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
        }
        .frame(width: 440, alignment: .leading)
        .onAppear { if packs.catalog.isEmpty { packs.refreshCatalog() } }
    }

    /// Added packs, then the ones the pack server offers.
    private var packRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(packs.added, id: \.code) { pack in
                row(name: pack.name, detail: Self.detail(pack.englishName, version: pack.version)) {
                    Button("Remove") { remove(pack.code) }.buttonStyle(AccentButtonStyle(prominent: false))
                }
            }

            if packs.isConfigured {
                switch packs.catalogStatus {
                case .loading:
                    ProgressView().controlSize(.small)
                case .failed(let why):
                    Text(verbatim: why).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                case .idle:
                    ForEach(packs.offers) { entry in
                        let update = packs.installedVersion(entry.code) != nil
                        row(name: entry.name, detail: Self.detail(entry.englishName, size: entry.size)) {
                            if !entry.isSupported {
                                Text("Needs a newer Grabwell Typing Tutor").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                            } else if packs.downloading.contains(entry.code) {
                                ProgressView().controlSize(.small)
                            } else {
                                Button(update ? "Update" : "Download") { packs.download(entry) }
                                    .buttonStyle(AccentButtonStyle(prominent: !update))
                            }
                        }
                    }
                }
            }
        }
    }

    private func row<Trailing: View>(name: String, detail: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).font(.system(size: 13, weight: .medium))
                Text(verbatim: detail).font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            trailing()
        }
        .padding(.vertical, 4)
    }

    static func detail(_ englishName: String, version: Int) -> String {
        String(localized: "\(englishName) · version \(version)")
    }

    static func detail(_ englishName: String, size: Int) -> String {
        "\(englishName) · " + ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    private func remove(_ code: String) {
        packs.remove(code)
        // A language the app ships stays (its built-in copy); one that only came as a pack goes back to English.
        if settings.typingLanguage.rawValue == code, !settings.typingLanguage.isAvailable { settings.typingLanguage = .english }
    }

    private func installFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "kcpack") ?? .data]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        packs.install(fileAt: url)
    }
}
