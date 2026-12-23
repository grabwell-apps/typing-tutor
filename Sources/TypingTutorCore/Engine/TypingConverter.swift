import Foundation

/// A piece of text as it is shown, and the keys that type it: "a" and ["a"]; Korean 한 and ㅎ ㅏ ㄴ;
/// Chinese 今天 and j i n t i a n.
public struct TypingSegment: Equatable, Sendable {
    public var display: String
    public var units: [Character]

    /// True when the keys differ from what is shown and a reading hint helps (pinyin, romaji, Telex, jamo).
    public let hasReading: Bool

    public init(display: String, units: [Character], showsReading: Bool = true) {
        self.display = display
        self.units = units
        self.hasReading = showsReading && String(units) != display
    }

    /// Columns the segment takes in a monospaced line: two for CJK and Hangul, none for combining marks.
    public var columns: Int { display.unicodeScalars.reduce(0) { $0 + TypingSegment.columns(of: $1) } }

    static func columns(of scalar: Unicode.Scalar) -> Int {
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .enclosingMark, .format: return 0
        default: break
        }
        switch scalar.value {
        case 0x1100...0x115F, 0x2E80...0x303E, 0x3041...0x33FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xA960...0xA97F,
             0xAC00...0xD7A3, 0xF900...0xFAFF, 0xFE30...0xFE4F, 0xFF00...0xFF60, 0xFFE0...0xFFE6, 0x20000...0x3FFFD:
            return 2
        default:
            return 1
        }
    }
}

/// How a language is typed when its letters aren't on the keys themselves. The keys are pressed directly
/// (Grabwell Typing Tutor reads the key, not the input method's output) and the text shows the language's own script.
public enum TypingScheme: String, Codable, Sendable, CaseIterable {
    /// Korean on the standard 2-Set (Dubeolsik) keyboard: each syllable is typed jamo by jamo.
    case hangul
    /// Vietnamese with Telex on a Latin keyboard: â = aa, ơ = ow, đ = dd, tones s f r x j after the vowel.
    case telex
    /// Japanese kana in romaji on a Latin keyboard (か = ka); kanji words by their reading.
    case romaji
    /// Chinese characters by their pinyin, without tones, on a Latin keyboard (ü = v).
    case pinyin
    /// Tamil99: a vowel key after a consonant adds that vowel's sign (கா = க ஆ), as the Tamil99 standard and
    /// macOS's Tamil99 input method type it; the macOS Tamil99 keyboard layout alone needs Option for the signs.
    case tamil99
}

/// Turns text into segments for a language: one per code point for most languages, readings for
/// Korean, Vietnamese, Japanese and Chinese.
public struct TypingConverter: Sendable, Equatable {
    public let scheme: TypingScheme?
    /// Words in characters that have no key of their own (Chinese 今天, Japanese 漢字) and how they are typed:
    /// toneless pinyin letters for Chinese, kana for Japanese.
    public let readings: [String: String]
    private let longestReading: Int

    public static let direct = TypingConverter(scheme: nil)

    public init(scheme: TypingScheme?, readings: [String: String] = [:]) {
        self.scheme = scheme
        self.readings = readings
        self.longestReading = readings.keys.map(\.count).max() ?? 0
    }

    public var isDirect: Bool { scheme == nil }

    // MARK: The converter in use

    private static let lock = NSLock()
    nonisolated(unsafe) private static var appConverter = TypingConverter.direct
    /// Lets one task (a test) use another language's converter without touching the app's.
    @TaskLocal public static var override: TypingConverter?

    /// The converter for the typing language: set by the app when the language changes.
    public static var current: TypingConverter {
        get { override ?? lock.withLock { appConverter } }
        set { lock.withLock { appConverter = newValue } }
    }

    // MARK: Converting

    public func units(_ text: String) -> [Character] {
        isDirect ? text.unicodeScalars.map(Character.init) : segments(text).flatMap(\.units)
    }

    public func segments(_ text: String) -> [TypingSegment] {
        let scalars = Array(text.precomposedStringWithCanonicalMapping.unicodeScalars)
        switch scheme {
        case nil: return scalars.map(Self.plain)
        case .hangul: return scalars.map(Self.hangul)
        case .telex: return scalars.map(Self.telex)
        case .romaji, .pinyin: return readingSegments(scalars)
        case .tamil99: return scalars.map(Self.tamil99)
        }
    }

    // MARK: Tamil

    /// Each vowel sign and the vowel key that types it on Tamil99.
    static let tamilVowelKeys: [Unicode.Scalar: Character] = [
        "\u{0BBE}": "ஆ", "\u{0BBF}": "இ", "\u{0BC0}": "ஈ", "\u{0BC1}": "உ", "\u{0BC2}": "ஊ", "\u{0BC6}": "எ",
        "\u{0BC7}": "ஏ", "\u{0BC8}": "ஐ", "\u{0BCA}": "ஒ", "\u{0BCB}": "ஓ", "\u{0BCC}": "ஔ",
    ]

    static func tamil99(_ s: Unicode.Scalar) -> TypingSegment {
        // The key to press shows on the keyboard; a hint line would only repeat the vowel.
        TypingSegment(display: String(s), units: [tamilVowelKeys[s] ?? Character(s)], showsReading: false)
    }

    static func plain(_ s: Unicode.Scalar) -> TypingSegment {
        TypingSegment(display: String(s), units: [Character(s)])
    }

    // MARK: Korean

    static let leads = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ").map(String.init)
    static let vowels = ["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅗㅏ", "ㅗㅐ", "ㅗㅣ", "ㅛ", "ㅜ", "ㅜㅓ", "ㅜㅔ",
                         "ㅜㅣ", "ㅠ", "ㅡ", "ㅡㅣ", "ㅣ"]
    static let tails = ["", "ㄱ", "ㄲ", "ㄱㅅ", "ㄴ", "ㄴㅈ", "ㄴㅎ", "ㄷ", "ㄹ", "ㄹㄱ", "ㄹㅁ", "ㄹㅂ", "ㄹㅅ", "ㄹㅌ", "ㄹㅍ",
                        "ㄹㅎ", "ㅁ", "ㅂ", "ㅂㅅ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
    /// Compound jamo written on their own (ㅘ, ㄳ) are typed as their parts too.
    static let compoundJamo: [Character: String] = [
        "ㅘ": "ㅗㅏ", "ㅙ": "ㅗㅐ", "ㅚ": "ㅗㅣ", "ㅝ": "ㅜㅓ", "ㅞ": "ㅜㅔ", "ㅟ": "ㅜㅣ", "ㅢ": "ㅡㅣ",
        "ㄳ": "ㄱㅅ", "ㄵ": "ㄴㅈ", "ㄶ": "ㄴㅎ", "ㄺ": "ㄹㄱ", "ㄻ": "ㄹㅁ", "ㄼ": "ㄹㅂ", "ㄽ": "ㄹㅅ", "ㄾ": "ㄹㅌ",
        "ㄿ": "ㄹㅍ", "ㅀ": "ㄹㅎ", "ㅄ": "ㅂㅅ",
    ]

    static func hangul(_ s: Unicode.Scalar) -> TypingSegment {
        if (0xAC00...0xD7A3).contains(s.value) {
            let index = Int(s.value - 0xAC00)
            let keys = leads[index / 588] + vowels[(index % 588) / 28] + tails[index % 28]
            return TypingSegment(display: String(s), units: Array(keys))
        }
        if let parts = compoundJamo[Character(s)] { return TypingSegment(display: String(s), units: Array(parts)) }
        return plain(s)
    }

    // MARK: Vietnamese

    static func telex(_ s: Unicode.Scalar) -> TypingSegment {
        let letter = Character(s)
        if letter == "đ" { return TypingSegment(display: "đ", units: ["d", "d"]) }
        if letter == "Đ" { return TypingSegment(display: "Đ", units: ["D", "D"]) }
        let parts = Array(String(letter).decomposedStringWithCanonicalMapping.unicodeScalars)
        guard parts.count > 1, let base = parts.first, base.properties.isAlphabetic, base.value < 0x80 else { return plain(s) }
        var keys = [Character(base)]
        var tone: Character?
        for mark in parts.dropFirst() {
            switch mark.value {
            case 0x0302: keys.append(Character(base))                                // â ê ô: double the vowel
            case 0x0306, 0x031B: keys.append(base.properties.isUppercase ? "W" : "w")  // ă, ơ ư
            case 0x0301: tone = "s"
            case 0x0300: tone = "f"
            case 0x0309: tone = "r"
            case 0x0303: tone = "x"
            case 0x0323: tone = "j"
            default: return plain(s)                                                 // not a Vietnamese letter
            }
        }
        if let tone { keys.append(tone) }
        return TypingSegment(display: String(letter), units: keys)
    }

    // MARK: Japanese and Chinese

    /// Full-width punctuation and the keys that type it with the language's input method.
    static let punctuation: [Character: Character] = [
        "。": ".", "、": ",", "，": ",", "．": ".", "？": "?", "！": "!", "：": ":", "；": ";", "「": "[", "」": "]",
        "『": "[", "』": "]", "（": "(", "）": ")", "ー": "-", "・": "/", "　": " ", "“": "\"", "”": "\"",
        "《": "<", "》": ">", "～": "~",
    ]

    private func readingSegments(_ scalars: [Unicode.Scalar]) -> [TypingSegment] {
        var out: [TypingSegment] = []
        var i = 0
        while i < scalars.count {
            // The longest word with a reading starting here.
            if longestReading > 0 {
                var length = min(longestReading, scalars.count - i)
                var found: (String, String)?
                while length > 0 {
                    var word = String.UnicodeScalarView()
                    word.append(contentsOf: scalars[i..<(i + length)])
                    let key = String(word)
                    if let reading = readings[key] { found = (key, reading); break }
                    length -= 1
                }
                if let (word, reading) = found {
                    let keys = scheme == .romaji ? Self.romaji(reading) : Self.pinyinKeys(reading)
                    out.append(TypingSegment(display: word, units: keys))
                    i += length
                    continue
                }
            }
            if scheme == .romaji, let (segment, used) = Self.kana(scalars, at: i) {
                out.append(segment)
                i += used
                continue
            }
            if let key = Self.punctuation[Character(scalars[i])] {
                out.append(TypingSegment(display: String(scalars[i]), units: [key]))
            } else {
                out.append(Self.plain(scalars[i]))
            }
            i += 1
        }
        return out
    }

    /// Toneless pinyin as keys: letters only, ü as v ("lǜ sè" → lvse).
    static func pinyinKeys(_ reading: String) -> [Character] {
        var keys: [Character] = []
        for c in reading.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars {
            if c == "\u{308}" { if keys.last == "u" { keys[keys.count - 1] = "v" }; continue }
            if c.properties.generalCategory == .nonspacingMark || c == " " || c == "'" || c.properties.numericType != nil { continue }
            keys.append(Character(c))
        }
        return keys
    }

    /// Kana (hiragana or katakana) at `i`, with a following small ya/yu/yo, and a small tsu doubling the next
    /// consonant. Returns the segment and how many scalars it used.
    static func kana(_ scalars: [Unicode.Scalar], at i: Int) -> (TypingSegment, Int)? {
        func hira(_ s: Unicode.Scalar) -> Character? {
            if (0x3041...0x3096).contains(s.value) { return Character(s) }
            if (0x30A1...0x30F6).contains(s.value), let h = Unicode.Scalar(s.value - 0x60) { return Character(h) }
            return nil
        }
        guard let first = hira(scalars[i]) else { return nil }
        if first == "っ" {
            // Doubles the next consonant: って = tte.
            let next = i + 1 < scalars.count ? kana(scalars, at: i + 1)?.0.units.first : nil
            let key: [Character] = next.map { $0.isLetter && !"aiueon".contains($0) ? [$0] : ["x", "t", "u"] } ?? ["x", "t", "u"]
            return (TypingSegment(display: String(scalars[i]), units: key), 1)
        }
        if i + 1 < scalars.count, let small = hira(scalars[i + 1]), "ゃゅょ".contains(small),
           let digraph = kanaDigraphs[String([first, small])] {
            var display = String.UnicodeScalarView()
            display.append(contentsOf: scalars[i...(i + 1)])
            return (TypingSegment(display: String(display), units: Array(digraph)), 2)
        }
        guard let romaji = kanaRomaji[first] else { return nil }
        return (TypingSegment(display: String(scalars[i]), units: Array(romaji)), 1)
    }

    /// A kana reading in keys (かんじ → kannji).
    static func romaji(_ reading: String) -> [Character] {
        let scalars = Array(reading.unicodeScalars)
        var keys: [Character] = []
        var i = 0
        while i < scalars.count {
            if let (segment, used) = kana(scalars, at: i) {
                keys += segment.units
                i += used
            } else {
                keys.append(punctuation[Character(scalars[i])] ?? Character(scalars[i]))
                i += 1
            }
        }
        return keys
    }

    static let kanaRomaji: [Character: String] = [
        "あ": "a", "い": "i", "う": "u", "え": "e", "お": "o", "か": "ka", "き": "ki", "く": "ku", "け": "ke", "こ": "ko",
        "が": "ga", "ぎ": "gi", "ぐ": "gu", "げ": "ge", "ご": "go", "さ": "sa", "し": "shi", "す": "su", "せ": "se", "そ": "so",
        "ざ": "za", "じ": "ji", "ず": "zu", "ぜ": "ze", "ぞ": "zo", "た": "ta", "ち": "chi", "つ": "tsu", "て": "te", "と": "to",
        "だ": "da", "ぢ": "di", "づ": "du", "で": "de", "ど": "do", "な": "na", "に": "ni", "ぬ": "nu", "ね": "ne", "の": "no",
        "は": "ha", "ひ": "hi", "ふ": "fu", "へ": "he", "ほ": "ho", "ば": "ba", "び": "bi", "ぶ": "bu", "べ": "be", "ぼ": "bo",
        "ぱ": "pa", "ぴ": "pi", "ぷ": "pu", "ぺ": "pe", "ぽ": "po", "ま": "ma", "み": "mi", "む": "mu", "め": "me", "も": "mo",
        "や": "ya", "ゆ": "yu", "よ": "yo", "ら": "ra", "り": "ri", "る": "ru", "れ": "re", "ろ": "ro", "わ": "wa", "を": "wo",
        "ん": "nn", "ゔ": "vu", "ぁ": "xa", "ぃ": "xi", "ぅ": "xu", "ぇ": "xe", "ぉ": "xo", "ゃ": "xya", "ゅ": "xyu",
        "ょ": "xyo", "ゎ": "xwa",
    ]

    static let kanaDigraphs: [String: String] = {
        var table: [String: String] = [:]
        let rows: [(Character, String)] = [("き", "ky"), ("ぎ", "gy"), ("に", "ny"), ("ひ", "hy"), ("び", "by"), ("ぴ", "py"),
                                            ("み", "my"), ("り", "ry"), ("し", "sh"), ("じ", "j"), ("ち", "ch")]
        for (kana, start) in rows {
            for (small, vowel) in [("ゃ", "a"), ("ゅ", "u"), ("ょ", "o")] { table[String(kana) + small] = start + vowel }
        }
        return table
    }()
}

extension TypingConverter {
    static let tamil99Layout = "com.apple.keylayout.Tamil99"

    /// The keyboard the language is typed on: the Mac's own layout for most languages; 2-Set for Korean; the
    /// Tamil99 keys for Tamil; for the Latin-keyed schemes the Mac's layout when it has Latin letters, else U.S.
    /// (an input method's layout is Latin, so typing works whichever input source is selected).
    public func layout(for current: KeyboardLayoutMap) -> KeyboardLayoutMap {
        switch scheme {
        case nil: return current
        case .hangul: return .hangul2Set
        case .telex, .romaji, .pinyin: return current.hasLatinLetters ? current : .usQWERTY
        case .tamil99:
            return current.id == Self.tamil99Layout ? current : (KeyboardLayoutMap.installed(id: Self.tamil99Layout) ?? current)
        }
    }
}

extension KeyboardLayoutMap {
    /// True if the layout types every key of `character` in the typing language's scheme: the character itself
    /// for most languages, a then w for Vietnamese ă.
    public func canTypeKeys(_ character: Character) -> Bool { String(character).typingUnits.allSatisfy(canType) }

    /// The standard Korean 2-Set keyboard: consonants on the left, vowels on the right, Shift for the five
    /// double consonants and ㅒ ㅖ.
    public static let hangul2Set: KeyboardLayoutMap = {
        let jamo: [UInt16: (String, String)] = [
            12: ("ㅂ", "ㅃ"), 13: ("ㅈ", "ㅉ"), 14: ("ㄷ", "ㄸ"), 15: ("ㄱ", "ㄲ"), 17: ("ㅅ", "ㅆ"), 16: ("ㅛ", "ㅛ"),
            32: ("ㅕ", "ㅕ"), 34: ("ㅑ", "ㅑ"), 31: ("ㅐ", "ㅒ"), 35: ("ㅔ", "ㅖ"),
            0: ("ㅁ", "ㅁ"), 1: ("ㄴ", "ㄴ"), 2: ("ㅇ", "ㅇ"), 3: ("ㄹ", "ㄹ"), 5: ("ㅎ", "ㅎ"), 4: ("ㅗ", "ㅗ"),
            38: ("ㅓ", "ㅓ"), 40: ("ㅏ", "ㅏ"), 37: ("ㅣ", "ㅣ"),
            6: ("ㅋ", "ㅋ"), 7: ("ㅌ", "ㅌ"), 8: ("ㅊ", "ㅊ"), 9: ("ㅍ", "ㅍ"), 11: ("ㅠ", "ㅠ"), 45: ("ㅜ", "ㅜ"), 46: ("ㅡ", "ㅡ"),
        ]
        var caps = usQWERTY.caps
        for (code, (base, shifted)) in jamo { caps[code] = KeyCaps(base: base, shifted: shifted) }
        return KeyboardLayoutMap(name: "2-Set Korean", caps: caps, id: "com.apple.inputmethod.Korean.2SetKorean")
    }()
}
