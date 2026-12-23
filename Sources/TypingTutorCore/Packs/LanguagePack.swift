import CryptoKit
import Foundation

/// Everything Grabwell Typing Tutor needs to teach typing in one language, as plain data. English is part of the code;
/// every other language is a language pack (`<code>.kcpack`). The app ships with every pack built in, and a
/// newer version or another language can be downloaded or installed from a file. A pack holds no code: the
/// engine reads its lists and rules.
///
/// The source of a pack lives in `LanguagePacks/<code>/pack.json` (plus an optional `book.json`) and is
/// compiled with `scripts/build-packs.sh`. `LanguagePacks/FORMAT.md` describes every field.
public struct LanguagePack: Codable, Sendable, Equatable {
    /// The pack file format this app reads.
    public static let currentFormat = 1

    public var format: Int
    /// BCP 47 code of the typed language ("es", "pt", "zh-Hans").
    public var code: String
    /// The language's own name ("Español").
    public var name: String
    /// The name in English, for lists and logs ("Spanish").
    public var englishName: String
    /// Content version; a higher number replaces an installed pack.
    public var version: Int
    /// Engine features the pack needs (see `LanguagePack.supportedFeatures`). Unknown ones make it unusable.
    public var requires: [String]
    /// "ltr" or "rtl".
    public var direction: String
    /// Letters beyond a–z, lower then upper case, that the language's text uses.
    public var extraLetters: String
    /// Punctuation the language adds (¿ ¡, « », ، ؛ ؟).
    public var punctuationMarks: String
    /// The digits the language's layout types when they aren't 0–9 (Arabic ٠–٩, Persian and Urdu ۰–۹).
    public var digits: String?
    /// Other characters the text may use: the zero-width non-joiner of Persian, vowel signs of Indian scripts.
    public var otherCharacters: String?
    /// The alphabet in order, lower case, for the Alphabet Race game; empty means a–z.
    public var alphabet: String
    /// Keyboard layout ids made for the language, best first.
    public var suggestedLayouts: [String]
    /// How the language is typed when its letters aren't on the keys (Korean, Vietnamese, Japanese, Chinese).
    public var typing: TypingScheme?
    /// Words in characters without keys of their own and how they are typed: pinyin for Chinese, kana for Japanese.
    public var readings: [String: String]?

    public var words: [String]
    /// Very frequent words, most frequent first.
    public var commonWords: [String]
    public var sentences: [String]
    public var juniorWords: [String]
    public var juniorSentences: [String]
    /// Review word themes: "nature", "food", "sport", "science", "work" ("everyday" is `words`).
    public var themes: [String: [String]]
    /// Words for the Stepping Stones game when nothing else fits.
    public var stoneWords: [String]
    public var tests: [Test]
    public var numberTests: [Test]
    /// Six reading levels of three passages.
    public var reading: [[Passage]]
    public var symbols: Symbols
    /// Five Accents course lessons: the characters each teaches.
    public var accentLessons: [String]
    public var crazy: CrazyGrammar
    /// The public-domain book of the Reading course (merged from `book.json` when the pack is built).
    public var book: PackBook?

    public struct Test: Codable, Sendable, Equatable {
        public var id: String
        public var title: String
        /// "Beginner", "Intermediate" or "Advanced".
        public var level: String
        public var category: String
        public var body: String
    }

    public struct Passage: Codable, Sendable, Equatable {
        public var title: String
        public var body: String
    }

    public struct Symbols: Codable, Sendable, Equatable {
        /// Short words the symbols drill puts marks around.
        public var shortWords: [String]
        /// Sentences: `¤` is a digit (`¤¤` a longer number), `†` a clock time, `‡` a date.
        public var templates: [String]
        /// How the language writes a mark next to a word or number: `{w}` is a word, `{n}` a number
        /// ("€": "{n} €", "«": "« {w} »", "$": "R$ {n}"). Used only when every literal character is already known.
        public var tokens: [String: String]
    }

    public struct PackBook: Codable, Sendable, Equatable {
        public var id: String
        public var title: String
        public var author: String
        public var year: Int
        public var chapters: [Chapter]

        public struct Chapter: Codable, Sendable, Equatable {
            public var title: String
            /// Paragraphs separated by line breaks.
            public var text: String
        }
    }

    /// Engine features this version of Grabwell Typing Tutor supports. A pack that requires anything else is listed as
    /// needing a newer Grabwell Typing Tutor.
    /// `latin`: Latin letters. `nonlatin`: letters from a layout for another script (Cyrillic, Arabic), with the
    /// layout's own digits. `rtl`: right-to-left text.
    public static let supportedFeatures: Set<String> = ["latin", "nonlatin", "rtl", "clusters", "ime"]

    public var isSupported: Bool { format <= Self.currentFormat && Set(requires).isSubset(of: Self.supportedFeatures) }
}

/// Crazy sentences ("The purple teapot juggled the sleepy parrot") as data: word lists with gender, articles,
/// templates and rewrite rules, so any language can describe its own grammar.
///
/// Templates use `{n1}` `{n2}` (nouns), `{a1}` `{a2}` (adjectives agreeing with that noun), `{<article>1}`
/// `{<article>2}` (an article from `articles`, agreeing), `{verb}`, `{prep}` and `{p2}` (the `personal`
/// prefix when noun 2 is in its list, else nothing). After filling, `rewrites` ([regex, template]) run in
/// order, double spaces collapse and the first letter is capitalised.
public struct CrazyGrammar: Codable, Sendable, Equatable {
    /// "m:gato" (gender, then the word) or a plain word for languages without gender.
    public var nouns: [String]
    /// Forms in `genders` order, separated by "/" ("morado/morada"); one form when it doesn't change.
    public var adjectives: [String]
    public var verbs: [String]
    public var prepositions: [String]
    /// Gender keys in the order adjective forms are listed.
    public var genders: [String]
    /// Article name → gender → article ("def": {"m": "el", "f": "la"}).
    public var articles: [String: [String: String]]
    public var templates: [String]
    public var personal: Personal?
    public var rewrites: [[String]]

    public struct Personal: Codable, Sendable, Equatable {
        public var prefix: String
        public var nouns: [String]
    }
}

// MARK: - Pack files

extension LanguagePack {
    /// "KCPK", one format byte, the SHA-256 of the rest (LZFSE has no checksum of its own), then LZFSE-compressed
    /// JSON.
    static let magic = Data("KCPK".utf8)

    public enum FileError: Error, LocalizedError, Equatable {
        case notAPack
        case damaged
        case newerFormat(Int)
        case invalid(String)

        public var errorDescription: String? {
            switch self {
            case .notAPack: return String(localized: "This file isn't a Grabwell Typing Tutor language pack.")
            case .damaged: return String(localized: "The language pack is damaged.")
            case .newerFormat: return String(localized: "This language pack needs a newer version of Grabwell Typing Tutor.")
            case .invalid(let why): return String(localized: "The language pack can't be used: \(why)")
            }
        }
    }

    /// The compressed pack file.
    public func fileData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let json = try encoder.encode(self)
        let compressed = try (json as NSData).compressed(using: .lzfse) as Data
        return Self.magic + Data([UInt8(format)]) + Data(SHA256.hash(data: compressed)) + compressed
    }

    /// Reads a pack file (or, for development, plain pack JSON) and checks it.
    public static func read(_ data: Data) throws -> LanguagePack {
        let pack: LanguagePack
        if data.starts(with: magic) {
            guard data.count > 37 else { throw FileError.damaged }
            let version = Int(data[data.startIndex + 4])
            guard version <= currentFormat else { throw FileError.newerFormat(version) }
            let digest = data.subdata(in: (data.startIndex + 5)..<(data.startIndex + 37))
            let body = data.subdata(in: (data.startIndex + 37)..<data.endIndex)
            guard Data(SHA256.hash(data: body)) == digest else { throw FileError.damaged }
            guard let json = try? (body as NSData).decompressed(using: .lzfse) as Data else { throw FileError.damaged }
            guard let decoded = try? JSONDecoder().decode(LanguagePack.self, from: json) else { throw FileError.damaged }
            pack = decoded
        } else if data.first == UInt8(ascii: "{") {
            guard let decoded = try? JSONDecoder().decode(LanguagePack.self, from: data) else { throw FileError.notAPack }
            pack = decoded
        } else {
            throw FileError.notAPack
        }
        if let problem = pack.problem { throw FileError.invalid(problem) }
        return pack
    }

    /// Why the pack can't be used, or nil. Cheap structural checks; content checks live in the tests.
    public var problem: String? {
        if code.range(of: "^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$", options: .regularExpression) == nil { return "bad code" }
        if code == "en" { return "English is built in" }
        if name.isEmpty || name.count > 40 { return "bad name" }
        if !["ltr", "rtl"].contains(direction) { return "bad direction" }
        if words.count < 200 { return "too few words" }
        if sentences.count < 50 { return "too few sentences" }
        if commonWords.isEmpty || tests.isEmpty { return "missing words or tests" }
        if reading.count != 6 || reading.contains(where: { $0.count != 3 }) { return "reading needs 6 levels of 3 passages" }
        if accentLessons.count != 5 { return "accents need 5 lessons" }
        if crazy.templates.isEmpty || crazy.nouns.isEmpty || crazy.verbs.isEmpty { return "crazy sentences incomplete" }
        let ids = (tests + numberTests).map(\.id)
        if Set(ids).count != ids.count { return "duplicate test ids" }
        if (tests + numberTests).contains(where: { TestText.Level(rawValue: $0.level) == nil }) { return "bad test level" }
        return nil
    }
}

// MARK: - Sources

extension LanguagePack {
    /// Reads a pack's source folder: `pack.json`, plus `book.json` when present.
    public static func loadSource(_ folder: URL) throws -> LanguagePack {
        var pack = try JSONDecoder().decode(LanguagePack.self, from: Data(contentsOf: folder.appendingPathComponent("pack.json")))
        let bookURL = folder.appendingPathComponent("book.json")
        if FileManager.default.fileExists(atPath: bookURL.path) {
            pack.book = try JSONDecoder().decode(PackBook.self, from: Data(contentsOf: bookURL))
        }
        if let problem = pack.problem { throw FileError.invalid("\(folder.lastPathComponent): \(problem)") }
        return pack
    }

    /// Every pack source under `root` (one folder per language), by code.
    public static func loadSources(_ root: URL) throws -> [LanguagePack] {
        let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
            .filter { FileManager.default.fileExists(atPath: $0.appendingPathComponent("pack.json").path) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return try folders.map(loadSource)
    }
}
