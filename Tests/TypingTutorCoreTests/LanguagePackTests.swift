import Foundation
import Testing
@testable import TypingTutorCore

/// Checks every pack in `LanguagePacks/`: structure, file round trip, characters, typeability on the language's own
/// keyboard, grammar and the book. A new language passes these before it ships.
@Suite(.serialized) @MainActor
struct LanguagePackTests {
    init() { TestPacks.load() }

    /// Digits and punctuation any language may use.
    static let common = Set("0123456789 .,;:!?'\"()-%/$€\n")

    static func allowed(_ pack: LanguagePack) -> Set<Character> {
        var set = common
        for part in [pack.extraLetters, pack.punctuationMarks, pack.digits ?? "", pack.otherCharacters ?? "",
                     pack.alphabet, pack.alphabet.uppercased()] { set.formUnion(scalars(part)) }
        if pack.requires.contains("latin") { set.formUnion("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ") }
        // Scheme languages: Hangul syllables and jamo; Chinese characters with a reading, kana and full-width marks.
        if pack.typing == .hangul {
            set.formUnion((0xAC00...0xD7A3).compactMap(Unicode.Scalar.init).map(Character.init))
            set.formUnion((0x3131...0x318E).compactMap(Unicode.Scalar.init).map(Character.init))
        }
        if pack.typing == .romaji || pack.typing == .pinyin {
            set.formUnion(scalars("。、，．？！：；「」『』（）・《》～“”"))
            for word in (pack.readings ?? [:]).keys { set.formUnion(scalars(word)) }
        }
        if pack.typing == .romaji {
            set.formUnion(((0x3041...0x3096).map { $0 } + (0x30A1...0x30FA).map { $0 } + [0x30FC])
                .compactMap(Unicode.Scalar.init).map(Character.init))
        }
        for template in pack.symbols.tokens.values {
            set.formUnion(scalars(template.replacingOccurrences(of: "{w}", with: "").replacingOccurrences(of: "{n}", with: "")))
        }
        return set
    }

    /// Every typed text in the pack, with where it came from.
    static func texts(_ pack: LanguagePack) -> [(String, String)] {
        var out: [(String, String)] = []
        out += pack.words.map { ("word", $0) } + pack.commonWords.map { ("common", $0) }
        out += pack.sentences.map { ("sentence", $0) } + pack.juniorWords.map { ("junior word", $0) }
        out += pack.juniorSentences.map { ("junior sentence", $0) } + pack.stoneWords.map { ("stone", $0) }
        out += pack.themes.flatMap { theme in theme.value.map { ("theme \(theme.key)", $0) } }
        out += (pack.tests + pack.numberTests).map { ("test \($0.id)", $0.body) }
        out += pack.reading.flatMap { $0.map { ("reading \($0.title)", $0.body) } }
        return out
    }

    @Test func everyPackIsWellFormedAndRoundTrips() throws {
        #expect(TestPacks.all.count >= 3)
        for pack in TestPacks.all {
            #expect(pack.problem == nil, "\(pack.code): \(pack.problem ?? "")")
            #expect(pack.isSupported, "\(pack.code)")
            #expect(pack.format == LanguagePack.currentFormat)
            let data = try pack.fileData()
            #expect(try LanguagePack.read(data) == pack, "\(pack.code)")
            #expect(PackCatalog.entry(for: pack, file: data).matches(data))
            #expect(pack.themes.keys.sorted() == ["food", "nature", "science", "sport", "work"], "\(pack.code)")
            #expect(pack.words.count >= 1000 && pack.commonWords.count >= 100 && pack.sentences.count >= 140, "\(pack.code)")
            #expect(pack.juniorSentences.count >= 40 && pack.tests.count >= 6 && pack.numberTests.count >= 3, "\(pack.code)")
            #expect(pack.reading.allSatisfy { $0.allSatisfy { !$0.title.isEmpty && ReadingPassage.wordCount(of: $0.body) >= 30 } })
            #expect(pack.tests.allSatisfy { $0.id.hasPrefix(pack.code + "-") }, "\(pack.code) test ids start with the code")
            let ownLetters = Set(Self.scalars(pack.extraLetters + pack.punctuationMarks))
            #expect(pack.accentLessons.allSatisfy { Self.scalars($0).allSatisfy(ownLetters.contains) }, "\(pack.code)")
        }
    }

    @Test func textsUseOnlyTheLanguagesCharacters() {
        for pack in TestPacks.all {
            let allowed = Self.allowed(pack)
            for (source, text) in Self.texts(pack) {
                let odd = String(Self.scalars(text).filter { !allowed.contains($0) })
                #expect(odd.isEmpty, "\(pack.code) \(source): \(odd) in \(text.prefix(80))")
                #expect(!text.contains("  ") && text == text.trimmingCharacters(in: .whitespaces), "\(pack.code) \(source): \(text.prefix(80))")
            }
            #expect(pack.words.allSatisfy { $0.unicodeScalars.allSatisfy(Self.isLetterOrMark) }, "\(pack.code) words are letters only")
        }
    }

    @Test @MainActor func textsTypeOnTheLanguagesOwnKeyboard() throws {
        for pack in TestPacks.all {
            let converter = LanguageContent(pack: pack).converter
            guard let id = pack.suggestedLayouts.first(where: { KeyboardLayoutMap.installed(id: $0) != nil }) ?? (converter.isDirect ? nil : "com.apple.keylayout.US"),
                  let installed = KeyboardLayoutMap.installed(id: id) else {
                Issue.record("\(pack.code): none of \(pack.suggestedLayouts) is installed")
                continue
            }
            // Korean, Vietnamese, Japanese and Chinese are typed as the keys of their scheme.
            let map = converter.layout(for: installed)
            for (source, text) in Self.texts(pack) {
                let missing = String(converter.units(text).filter { $0 != "\n" && !map.canType($0) })
                #expect(missing.isEmpty, "\(pack.code) on \(id) \(source): can't type \(missing)")
            }
        }
    }

    @Test func crazySentencesFillEveryPlaceholder() {
        for pack in TestPacks.all {
            var rng = SeededRandom(seed: 21)
            let sentences = CrazySentences.make(focus: [], count: 150, rng: &rng, language: TypingLanguage(rawValue: pack.code))
            #expect(sentences.count == 150)
            for sentence in sentences {
                #expect(!sentence.contains("{") && !sentence.contains("}") && !sentence.contains("  "), "\(pack.code): \(sentence)")
                #expect(sentence.first?.isUppercase == true || sentence.first?.isLetter == true, "\(pack.code): \(sentence)")
                #expect(Self.scalars(sentence).allSatisfy(Self.allowed(pack).contains), "\(pack.code): \(sentence)")
            }
        }
    }

    @Test func booksArePaginatedAndTypeable() {
        for pack in TestPacks.all {
            guard let book = pack.book else { continue }
            let allowed = Self.allowed(pack)
            #expect(!book.chapters.isEmpty && book.year < 1960, "\(pack.code)")
            let content = LanguageContent(pack: pack)
            #expect((content.book?.pageCount ?? 0) > 50, "\(pack.code)")
            for chapter in book.chapters {
                let odd = Self.scalars(chapter.text).filter { !allowed.contains($0) }
                #expect(odd.isEmpty, "\(pack.code) \(chapter.title): \(Set(odd))")
            }
        }
    }

    @Test func installingAFileMakesTheLanguageAvailable() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("kc-packs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let registry = LanguagePacks()
        let pack = TestPacks.pack("es")
        try registry.install(try pack.fileData(), into: folder)
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("es.kcpack").path))
        let fresh = LanguagePacks()
        #expect(fresh.loadInstalled(from: folder).isEmpty)
        #expect(fresh.content(for: "es")?.words == LanguageContent(pack: pack).words)
        try fresh.remove(code: "es", from: folder)
        #expect(fresh.content(for: "es") == nil && fresh.installed.isEmpty)
        #expect(throws: LanguagePack.FileError.notAPack) { try registry.install(Data("hello".utf8), into: folder) }
        var bad = try pack.fileData()
        bad[bad.count - 10] ^= 0xFF
        #expect(throws: (any Error).self) { try registry.install(bad, into: folder) }
    }

    @Test func builtInPacksLoadOnFirstUseAndInstalledCopiesOnlyWhenNewer() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("kc-packs-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let bundle = root.appendingPathComponent("bundle"), user = root.appendingPathComponent("user")
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)
        var pack = TestPacks.pack("es")
        let data = try pack.fileData()
        try data.write(to: bundle.appendingPathComponent("es.kcpack"))
        try JSONEncoder().encode(PackCatalog(packs: [PackCatalog.entry(for: pack, file: data)]))
            .write(to: bundle.appendingPathComponent("index.json"))

        let registry = LanguagePacks()
        #expect(registry.loadBundled(from: bundle) == 1)
        #expect(registry.installed.map(\.code) == ["es"] && registry.installed[0].builtIn)
        #expect(registry.summary(for: "es")?.name == pack.name)
        #expect(registry.content(for: "es")?.words == LanguageContent(pack: pack).words)

        // An installed copy of the same version is ignored; a newer one replaces the built-in pack until removed.
        try FileManager.default.createDirectory(at: user, withIntermediateDirectories: true)
        try data.write(to: user.appendingPathComponent("es.kcpack"))
        registry.loadInstalled(from: user)
        #expect(registry.summary(for: "es")?.builtIn == true)
        pack.version += 1
        pack.words = ["hola"] + pack.words
        try registry.install(try pack.fileData(), into: user)
        #expect(registry.summary(for: "es")?.builtIn == false && registry.content(for: "es")?.words.first == "hola")
        try registry.remove(code: "es", from: user)
        #expect(registry.summary(for: "es")?.builtIn == true && registry.content(for: "es")?.words.first != "hola")
    }

    @Test func catalogRefusesUnsafeFilesAndChangedDownloads() throws {
        let json = """
        {"format": 1, "packs": [
          {"code": "es", "name": "Español", "englishName": "Spanish", "version": 2, "file": "es.kcpack", "size": 5,
           "sha256": "\(PackCatalog.sha256(Data("hello".utf8)))", "requires": ["latin"]},
          {"code": "xx", "name": "X", "englishName": "X", "version": 1, "file": "../evil.kcpack", "size": 5, "sha256": "", "requires": []},
          {"code": "ko", "name": "한국어", "englishName": "Korean", "version": 1, "file": "ko.kcpack", "size": 5, "sha256": "", "requires": ["braille"]}
        ]}
        """
        let catalog = try PackCatalog.decode(Data(json.utf8))
        #expect(catalog.packs.map(\.code) == ["ko", "es"])
        let es = try #require(catalog.packs.first { $0.code == "es" })
        #expect(es.matches(Data("hello".utf8)) && !es.matches(Data("hellO".utf8)))
        #expect(es.isSupported && !catalog.packs[0].isSupported)
        #expect(PackServer.url(info: [PackServer.infoKey: "https://example.com/packs/"])?.absoluteString == "https://example.com/packs")
        #expect(PackServer.url(info: [PackServer.infoKey: "http://example.com/packs"]) == nil)
        #expect(PackServer.url(info: [PackServer.infoKey: "http://127.0.0.1:8000"]) != nil)
        #expect(PackServer.url(info: [:]) == nil)
    }

    @Test func missingPackFallsBackToEnglish() {
        let klingon = TypingLanguage(rawValue: "tlh")
        #expect(!klingon.isAvailable && klingon.resolved == .english)
        #expect(klingon.words == TypingLanguage.english.words)
        #expect(Book.forLanguage(klingon) == nil || Book.forLanguage(klingon)?.id == "alice")
        #expect(TypingLanguage.spanish.isAvailable && TypingLanguage.spanish.name == "Español")
    }

    static func scalars(_ text: String) -> [Character] { text.unicodeScalars.map(Character.init) }

    static func isLetterOrMark(_ s: Unicode.Scalar) -> Bool {
        if s.properties.isAlphabetic { return true }
        switch s.properties.generalCategory {
        case .nonspacingMark, .spacingMark: return true
        default: return false
        }
    }
}
