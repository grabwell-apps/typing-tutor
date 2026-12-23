import Foundation

/// The language of the text people type: words, sentences, tests and games. Separate from the interface
/// language. Lessons are planned from key positions, so they work on any layout; this only picks the words.
///
/// English is part of the code; other languages are language packs, built into the app or installed
/// (`LanguagePacks`). A language whose pack is missing falls back to English content, so saved settings never break.
public struct TypingLanguage: RawRepresentable, Hashable, Codable, Identifiable, Sendable {
    /// The language code ("en", "es", "pt").
    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }

    public static let english = TypingLanguage(rawValue: "en")
    static let spanish = TypingLanguage(rawValue: "es")
    static let french = TypingLanguage(rawValue: "fr")
    static let portuguese = TypingLanguage(rawValue: "pt")

    public var id: String { rawValue }

    /// English plus every installed pack, English first.
    public static var available: [TypingLanguage] {
        [.english] + LanguagePacks.shared.installed.map { TypingLanguage(rawValue: $0.code) }
    }

    /// True for English and for languages whose pack is installed.
    public var isAvailable: Bool { self == .english || LanguagePacks.shared.summary(for: rawValue) != nil }

    /// This language, or English when its pack isn't installed.
    public var resolved: TypingLanguage { isAvailable ? self : .english }

    /// The content in use: the pack's, or English's.
    public var content: LanguageContent {
        self == .english ? .english : (LanguagePacks.shared.content(for: rawValue) ?? .english)
    }

    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    /// The language's own name.
    public var name: String {
        self == .english ? LanguageContent.english.name : (LanguagePacks.shared.summary(for: rawValue)?.name ?? rawValue)
    }

    /// Letters beyond a–z that this language's text uses, lower and upper case.
    public var extraLetters: [Character] { content.extraLetters }

    /// Characters taught by the Accents course: extra letters and marks the layout types with Option or
    /// an accent key (letters on their own keys, like ñ on a Spanish keyboard, are taught with the others).
    public func composedCharacters(on layout: KeyboardLayoutMap) -> [Character] {
        let marks: [Character] = punctuationMarks
        return (extraLetters + marks).filter { layout.strokes(for: $0).map { $0.count > 1 || $0[0].option } ?? false }
    }

    /// Punctuation this language adds: Spanish opens questions and exclamations, French quotes with guillemets.
    public var punctuationMarks: [Character] { content.punctuationMarks }

    /// Keyboard layouts made for this language, best first, for a suggestion when the active one lacks letters.
    public var suggestedLayouts: [String] { content.suggestedLayouts }

    // MARK: - Content

    public var words: [String] { content.words }
    public var sentences: [String] { content.sentences }
    /// Very frequent words, most frequent first.
    public var commonWords: [String] { content.commonWords }
    public var juniorWords: [String] { content.juniorWords }
    public var juniorSentences: [String] { content.juniorSentences }
    /// Prose tests, then the number tests.
    public var testTexts: [TestText] { content.tests + content.numberTests }
    /// Words for the Stepping Stones game when nothing else fits.
    public var stoneWords: [String] { content.stoneWords }

    public func themeWords(_ theme: WordTheme) -> [String] { content.themes[theme] ?? content.words }

    static func unique(_ raw: String) -> [String] {
        var seen = Set<String>()
        return raw.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init).filter { seen.insert($0).inserted }
    }
}
