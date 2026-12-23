import Foundation
@testable import TypingTutorCore

/// The language packs in `LanguagePacks/`, registered once for the tests (the app downloads them instead).
enum TestPacks {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("LanguagePacks")

    static let all: [LanguagePack] = {
        // KC_TEST_PACKS=es,fr limits the run to some packs (handy while others are being written).
        let only = ProcessInfo.processInfo.environment["KC_TEST_PACKS"].map { Set($0.split(separator: ",").map(String.init)) }
        do {
            guard let only else { return try LanguagePack.loadSources(root) }
            return try only.sorted().map { try LanguagePack.loadSource(root.appendingPathComponent($0)) }
        }
        catch { fatalError("pack sources: \(error)") }
    }()

    private static let registered: Bool = {
        for pack in all { LanguagePacks.shared.register(pack) }
        return true
    }()

    static func load() { _ = registered }

    static func pack(_ code: String) -> LanguagePack {
        guard let pack = all.first(where: { $0.code == code }) else { fatalError("no pack \(code)") }
        return pack
    }
}

extension TypingLanguage {
    /// English and every pack in `LanguagePacks/`.
    static var allCases: [TypingLanguage] {
        TestPacks.load()
        return available
    }

    /// The keyboard a learner of this language uses: its first installed suggested layout, else U.S.; for a scheme
    /// language (Korean, Chinese…) the keys of the scheme on that layout.
    @MainActor var testLayout: KeyboardLayoutMap {
        content.converter.layout(for: content.suggestedLayouts.lazy.compactMap { KeyboardLayoutMap.installed(id: $0) }.first ?? .usQWERTY)
    }

    /// Runs `body` with this language's typing scheme switched on, as the app does when it's the typing language.
    func typing<T>(_ body: () throws -> T) rethrows -> T {
        try TypingConverter.$override.withValue(content.converter, operation: body)
    }
}
