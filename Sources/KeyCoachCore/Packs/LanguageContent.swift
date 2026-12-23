import Foundation

/// A typing language's content, ready to use: English's built-in lists, or an installed pack's.
public final class LanguageContent: Sendable {
    public let code: String
    public let name: String
    public let englishName: String
    public let version: Int
    public let isRightToLeft: Bool
    public let extraLetters: [Character]
    public let punctuationMarks: [Character]
    public let alphabet: [Character]
    public let suggestedLayouts: [String]
    public let words: [String]
    public let commonWords: [String]
    public let sentences: [String]
    public let juniorWords: [String]
    public let juniorSentences: [String]
    public let themes: [WordTheme: [String]]
    public let stoneWords: [String]
    public let tests: [TestText]
    public let numberTests: [TestText]
    public let reading: [[ReadingPassage]]
    public let symbolWords: [String]
    public let symbolTemplates: [String]
    public let symbolTokens: [Character: String]
    public let accentLessons: [[Character]]
    public let grammar: CrazyGrammar
    public let book: Book?
    /// How the language's text is typed (readings for Korean, Vietnamese, Japanese and Chinese).
    public let converter: TypingConverter

    init(code: String, name: String, englishName: String, version: Int, isRightToLeft: Bool, extraLetters: [Character],
         punctuationMarks: [Character], alphabet: [Character], suggestedLayouts: [String], words: [String],
         commonWords: [String], sentences: [String], juniorWords: [String], juniorSentences: [String],
         themes: [WordTheme: [String]], stoneWords: [String], tests: [TestText], numberTests: [TestText],
         reading: [[ReadingPassage]], symbolWords: [String], symbolTemplates: [String], symbolTokens: [Character: String],
         accentLessons: [[Character]], grammar: CrazyGrammar, book: Book?, converter: TypingConverter = .direct) {
        self.code = code
        self.name = name
        self.englishName = englishName
        self.version = version
        self.isRightToLeft = isRightToLeft
        self.extraLetters = extraLetters
        self.punctuationMarks = punctuationMarks
        self.alphabet = alphabet
        self.suggestedLayouts = suggestedLayouts
        self.words = words
        self.commonWords = commonWords
        self.sentences = sentences
        self.juniorWords = juniorWords
        self.juniorSentences = juniorSentences
        self.themes = themes
        self.stoneWords = stoneWords
        self.tests = tests
        self.numberTests = numberTests
        self.reading = reading
        self.symbolWords = symbolWords
        self.symbolTemplates = symbolTemplates
        self.symbolTokens = symbolTokens
        self.accentLessons = accentLessons
        self.grammar = grammar
        self.book = book
        self.converter = converter
    }

    convenience init(pack: LanguagePack) {
        let language = TypingLanguage(rawValue: pack.code)
        func unique(_ list: [String]) -> [String] {
            var seen = Set<String>()
            return list.filter { !$0.isEmpty && seen.insert($0).inserted }
        }
        func tests(_ list: [LanguagePack.Test], category: String? = nil) -> [TestText] {
            list.compactMap { t in
                TestText.Level(rawValue: t.level).map {
                    TestText(id: t.id, title: t.title, level: $0, category: category ?? t.category, body: t.body)
                }
            }
        }
        var themes: [WordTheme: [String]] = [.everyday: unique(pack.words)]
        for theme in WordTheme.allCases where theme != .everyday {
            if let list = pack.themes[theme.rawValue], !list.isEmpty { themes[theme] = unique(list) }
        }
        var tokens: [Character: String] = [:]
        for (key, value) in pack.symbols.tokens where key.count == 1 { tokens[key.first!] = value }
        func scalars(_ s: String) -> [Character] { s.unicodeScalars.map(Character.init) }
        let lessons = (0..<5).map { pack.accentLessons.indices.contains($0) ? scalars(pack.accentLessons[$0]) : [] }
        let book = pack.book.map {
            Book(id: $0.id, title: $0.title, author: $0.author, year: $0.year, language: language,
                 chapters: $0.chapters.map { BookChapter(title: $0.title, text: $0.text) })
        }
        self.init(code: pack.code, name: pack.name, englishName: pack.englishName, version: pack.version,
                  isRightToLeft: pack.direction == "rtl", extraLetters: scalars(pack.extraLetters),
                  punctuationMarks: scalars(pack.punctuationMarks),
                  alphabet: pack.alphabet.isEmpty ? Array("abcdefghijklmnopqrstuvwxyz") : scalars(pack.alphabet),
                  suggestedLayouts: pack.suggestedLayouts, words: unique(pack.words), commonWords: pack.commonWords,
                  sentences: pack.sentences, juniorWords: unique(pack.juniorWords), juniorSentences: pack.juniorSentences,
                  themes: themes, stoneWords: pack.stoneWords, tests: tests(pack.tests),
                  numberTests: tests(pack.numberTests, category: NumberTests.category),
                  reading: pack.reading.map { $0.map { ReadingPassage(title: $0.title, body: $0.body) } },
                  symbolWords: pack.symbols.shortWords, symbolTemplates: pack.symbols.templates, symbolTokens: tokens,
                  accentLessons: lessons, grammar: pack.crazy, book: book,
                  converter: pack.typing.map { TypingConverter(scheme: $0, readings: pack.readings ?? [:]) } ?? .direct)
    }

    /// English, built into the app.
    public static let english = LanguageContent(
        code: "en", name: "English", englishName: "English", version: 1, isRightToLeft: false, extraLetters: [],
        punctuationMarks: [], alphabet: Array("abcdefghijklmnopqrstuvwxyz"),
        suggestedLayouts: ["com.apple.keylayout.US", "com.apple.keylayout.British"],
        words: WordBank.english, commonWords: CommonWords.english, sentences: SentenceBank.english,
        juniorWords: JuniorWords.english, juniorSentences: JuniorSentences.english,
        themes: Dictionary(uniqueKeysWithValues: WordTheme.allCases.map { ($0, $0.englishWords) }),
        stoneWords: ["stone", "river", "hop", "frog", "jump", "splash", "bank", "reed"],
        tests: TestLibrary.texts, numberTests: NumberTests.english, reading: ReadingContent.english,
        symbolWords: SymbolsCourse.shortWords, symbolTemplates: SymbolsCourse.templates, symbolTokens: [:],
        accentLessons: [[], [], [], [], []], grammar: CrazySentences.englishGrammar, book: Book.alice)
}

/// The typing languages beyond English: the packs built into the app, plus any installed on this Mac (a newer
/// version or a language the app doesn't ship). Built-in packs are decoded on first use, so launch stays quick.
/// Thread-safe.
public final class LanguagePacks: @unchecked Sendable {
    public static let shared = LanguagePacks()

    /// What the language lists need without decoding a pack.
    public struct Summary: Sendable, Equatable {
        public let code: String
        public let name: String
        public let englishName: String
        public let version: Int
        /// True for a pack that ships with the app (and isn't replaced by an installed copy).
        public let builtIn: Bool
    }

    private let lock = NSLock()
    private var summaries: [String: Summary] = [:]
    private var contents: [String: LanguageContent] = [:]
    private var packs: [String: LanguagePack] = [:]
    /// Built-in pack files not decoded yet.
    private var pending: [String: URL] = [:]
    /// Every built-in pack, to fall back to when an installed copy is removed.
    private var bundled: [String: (file: URL, summary: Summary)] = [:]

    public init() {}

    /// Makes a pack's language available (replacing an older copy).
    @discardableResult
    public func register(_ pack: LanguagePack) -> LanguageContent {
        lock.lock()
        defer { lock.unlock() }
        return store(pack, builtIn: false)
    }

    @discardableResult
    private func store(_ pack: LanguagePack, builtIn: Bool) -> LanguageContent {
        let content = LanguageContent(pack: pack)
        contents[pack.code] = content
        packs[pack.code] = pack
        pending[pack.code] = nil
        summaries[pack.code] = Summary(code: pack.code, name: pack.name, englishName: pack.englishName,
                                       version: pack.version, builtIn: builtIn)
        return content
    }

    public func unregister(code: String) {
        lock.lock()
        contents[code] = nil
        packs[code] = nil
        pending[code] = nil
        summaries[code] = nil
        lock.unlock()
    }

    /// Decodes a built-in pack the first time it's needed. Call with the lock held.
    private func decodePending(_ code: String) {
        guard contents[code] == nil, let file = pending.removeValue(forKey: code) else { return }
        guard let data = try? Data(contentsOf: file), let pack = try? LanguagePack.read(data), pack.code == code,
              pack.isSupported else {
            summaries[code] = nil
            return
        }
        store(pack, builtIn: true)
    }

    public func content(for code: String) -> LanguageContent? {
        lock.lock()
        defer { lock.unlock() }
        decodePending(code)
        return contents[code]
    }

    public func pack(for code: String) -> LanguagePack? {
        lock.lock()
        defer { lock.unlock() }
        decodePending(code)
        return packs[code]
    }

    public func summary(for code: String) -> Summary? {
        lock.lock()
        defer { lock.unlock() }
        return summaries[code]
    }

    /// Every available language beyond English, by its own name.
    public var installed: [Summary] {
        lock.lock()
        defer { lock.unlock() }
        return summaries.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    // MARK: - Folders

    /// Where installed packs live: ~/Library/Application Support/KeyCoach/LanguagePacks.
    public static var defaultFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KeyCoach/LanguagePacks", isDirectory: true)
    }

    /// The packs inside the app: `LanguagePacks/` in its resources, with `index.json` next to the files.
    public static var bundledFolder: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("LanguagePacks", isDirectory: true)
    }

    /// Lists the built-in packs from the folder's `index.json`; each is decoded when first used.
    @discardableResult
    public func loadBundled(from folder: URL? = LanguagePacks.bundledFolder) -> Int {
        guard let folder, let data = try? Data(contentsOf: folder.appendingPathComponent("index.json")),
              let catalog = try? PackCatalog.decode(data) else { return 0 }
        lock.lock()
        defer { lock.unlock() }
        var count = 0
        for entry in catalog.packs where entry.isSupported {
            let file = folder.appendingPathComponent(entry.file)
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            let summary = Summary(code: entry.code, name: entry.name, englishName: entry.englishName,
                                  version: entry.version, builtIn: true)
            bundled[entry.code] = (file, summary)
            if summaries[entry.code] == nil {
                summaries[entry.code] = summary
                pending[entry.code] = file
            }
            count += 1
        }
        return count
    }

    /// Loads every usable `.kcpack` in `folder` that is newer than the built-in copy; returns the files that
    /// couldn't be read.
    @discardableResult
    public func loadInstalled(from folder: URL = LanguagePacks.defaultFolder) -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var failed: [String] = []
        for file in files where file.pathExtension == "kcpack" {
            guard let data = try? Data(contentsOf: file), let pack = try? LanguagePack.read(data), pack.isSupported,
                  file.deletingPathExtension().lastPathComponent == pack.code else {
                failed.append(file.lastPathComponent)
                continue
            }
            lock.lock()
            let builtIn = bundled[pack.code]?.summary.version ?? 0
            lock.unlock()
            if pack.version > builtIn { register(pack) }
        }
        return failed
    }

    /// Checks a pack file, copies it into `folder` as `<code>.kcpack` and makes it available.
    @discardableResult
    public func install(_ data: Data, into folder: URL = LanguagePacks.defaultFolder) throws -> LanguagePack {
        let pack = try LanguagePack.read(data)
        guard pack.isSupported else { throw LanguagePack.FileError.newerFormat(pack.format) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stored = data.starts(with: LanguagePack.magic) ? data : try pack.fileData()
        try stored.write(to: folder.appendingPathComponent("\(pack.code).kcpack"), options: .atomic)
        register(pack)
        return pack
    }

    /// Removes an installed pack's file. A language the app ships goes back to its built-in copy.
    public func remove(code: String, from folder: URL = LanguagePacks.defaultFolder) throws {
        let file = folder.appendingPathComponent("\(code).kcpack")
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        lock.lock()
        defer { lock.unlock() }
        contents[code] = nil
        packs[code] = nil
        if let original = bundled[code] {
            summaries[code] = original.summary
            pending[code] = original.file
        } else {
            summaries[code] = nil
            pending[code] = nil
        }
    }
}
