import AppKit
import SwiftUI

/// The interface language: macOS's own choice, or one picked in Settings.
/// The choice is the app's own AppleLanguages default, which macOS reads when Grabwell Typing Tutor starts.
enum LanguagePreference {
    /// Most-spoken languages first (see LANGUAGES.md); anything else follows alphabetically.
    private static let order = ["en", "zh-Hans", "hi", "es", "fr", "ar", "bn", "pt-BR", "ru", "ur", "id", "de", "ja"]

    /// Languages this build includes.
    static var available: [String] {
        // Info.plist and the .lproj folders both list each language, so drop repeats.
        Set(Bundle.main.localizations).subtracting(["Base"]).sorted { a, b in
            let ia = order.firstIndex(of: a) ?? order.count, ib = order.firstIndex(of: b) ?? order.count
            return ia != ib ? ia < ib : a < b
        }
    }

    /// False when running without an app bundle (swift run), where there is nowhere to keep the choice.
    static var canChoose: Bool { Bundle.main.bundleIdentifier != nil && available.count > 1 }

    /// "" means the same language as macOS.
    static var chosen: String {
        guard let id = Bundle.main.bundleIdentifier,
              let list = UserDefaults.standard.persistentDomain(forName: id)?["AppleLanguages"] as? [String] else { return "" }
        return list.first ?? ""
    }

    /// The choice in effect when Grabwell Typing Tutor started.
    static let atLaunch = chosen

    /// Right to left when the interface language in use is written that way (Arabic, Urdu, …). Keyboards and typed text
    /// stay left to right on their own.
    static let layoutDirection: LayoutDirection = {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.Language(identifier: code).characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }()

    static func choose(_ code: String) {
        if code.isEmpty {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        }
    }

    /// The language's name in that language, e.g. "Español".
    static func name(for code: String) -> String {
        let locale = Locale(identifier: code)
        return locale.localizedString(forIdentifier: code)?.capitalized(with: locale) ?? code
    }

    /// Quits and opens Grabwell Typing Tutor again once this copy has exited.
    static func relaunch() {
        let pid = ProcessInfo.processInfo.processIdentifier
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? task.run()
        NSApp.terminate(nil)
    }
}

/// Settings row for the interface language.
struct LanguageChoice: View {
    @Environment(\.theme) private var theme
    @Local private var selection = LanguagePreference.chosen

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if LanguagePreference.canChoose {
                Picker("Language", selection: $selection) {
                    Text("Same as macOS").tag("")
                    Divider()
                    ForEach(LanguagePreference.available, id: \.self) { code in
                        Text(verbatim: LanguagePreference.name(for: code)).tag(code)
                    }
                }
                .labelsHidden()
                .frame(width: 260)
                .onChange(of: selection) { _, code in LanguagePreference.choose(code) }
                if selection != LanguagePreference.atLaunch {
                    HStack(spacing: 10) {
                        Text("Grabwell Typing Tutor switches language when it starts again.")
                            .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        Button("Restart now") { LanguagePreference.relaunch() }
                    }
                }
                Text("The language of menus, buttons and help. What you type is chosen below.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            } else {
                Text("This copy of Grabwell Typing Tutor only includes English.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
        }
    }
}
