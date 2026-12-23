import Foundation
import Testing
@testable import TypingTutorCore

/// Languages typed through a scheme: Korean 2-Set jamo, Vietnamese Telex, Japanese romaji, Chinese pinyin.
struct TypingSchemeTests {
    let korean = TypingConverter(scheme: .hangul)
    let vietnamese = TypingConverter(scheme: .telex)
    let japanese = TypingConverter(scheme: .romaji, readings: ["漢字": "かんじ", "日本": "にほん"])
    let chinese = TypingConverter(scheme: .pinyin, readings: ["今天": "jīntiān", "我": "wǒ", "绿": "lǜ", "很好": "hen hao"])

    @Test func koreanSyllablesAreTypedJamoByJamo() {
        #expect(korean.segments("한국") == [TypingSegment(display: "한", units: Array("ㅎㅏㄴ")),
                                            TypingSegment(display: "국", units: Array("ㄱㅜㄱ"))])
        // Compound vowels and final clusters are two keys each; double consonants one (with Shift).
        #expect(korean.units("과") == Array("ㄱㅗㅏ"))
        #expect(korean.units("닭") == Array("ㄷㅏㄹㄱ"))
        #expect(korean.units("빵") == Array("ㅃㅏㅇ"))
        #expect(korean.units("a 1") == Array("a 1"))
        let map = KeyboardLayoutMap.hangul2Set
        #expect(map.location(of: "ㅁ")?.code == 0 && map.location(of: "ㅃ")?.shift == true)
        #expect("ㅎㅏㄴㄱㅜㄱ".allSatisfy(map.canType))
        #expect(Curriculum.newCharacters(lesson: 0, layout: map) == Array("ㅁㄴㅇㄹㅓㅏㅣ;"))
    }

    @Test func vietnameseLettersAreTypedInTelex() {
        #expect(vietnamese.units("Việt") == Array("Vieej" + "t"))
        #expect(vietnamese.units("đường") == Array("dduwowfng"))
        #expect(vietnamese.units("ăn") == Array("awn"))
        #expect(vietnamese.units("Đà") == Array("DDaf"))
        #expect(vietnamese.segments("tiếng").map(\.display) == ["t", "i", "ế", "n", "g"])
    }

    @Test func japaneseKanaAndReadings() {
        #expect(japanese.units("ひらがな") == Array("hiragana"))
        #expect(japanese.units("きょう") == Array("kyou"))
        #expect(japanese.units("ちょっと") == Array("chotto"))
        #expect(japanese.units("カタカナー") == Array("katakana-"))
        #expect(japanese.units("ほん。") == Array("honn."))
        #expect(japanese.segments("漢字を") == [TypingSegment(display: "漢字", units: Array("kannji")),
                                               TypingSegment(display: "を", units: Array("wo"))])
        #expect(japanese.units("日本") == Array("nihonn"))
    }

    @Test func chineseByToneLessPinyin() {
        #expect(chinese.segments("我今天很好。").map(\.display) == ["我", "今天", "很好", "。"])
        #expect(chinese.units("我今天很好。") == Array("wojintianhenhao."))
        #expect(chinese.units("绿") == Array("lv"))
        #expect(chinese.units("？！，") == Array("?!,"))
    }

    @Test func sessionsTypeTheKeysAndShowTheText() {
        TypingConverter.$override.withValue(chinese) {
            let session = TypingSession(text: "我今天")
            #expect(session.target == Array("wojintian"))
            #expect(session.currentReading?.keys == "wo")
            for key in "wojin" { session.handle(.character(key)) }
            #expect(session.currentReading! == ("jintian", 3))
            #expect(session.segmentIndex(containing: session.position) == 1)
            for key in "tian" { session.handle(.character(key)) }
            #expect(session.isFinished && session.correctCount == 9)
            #expect("今天".typingHasPrefix("jin"))
        }
        TypingConverter.$override.withValue(korean) {
            let session = TypingSession(text: "한 국")
            for key in "ㅎㅏㄴ ㄱㅜㄱ" { session.handle(.character(key)) }
            #expect(session.isFinished && session.correctCount == 7)
        }
    }

    @Test func textWithoutSpacesWrapsBetweenLetters() {
        let text = String(repeating: "我今天很好", count: 10)
        TypingConverter.$override.withValue(chinese) {
            let session = TypingSession(text: text, wrapWidth: 20)
            #expect(session.lines.count > 1)
            #expect(session.lineColumns.allSatisfy { $0 <= 22 })
            #expect(session.lines.map(\.count).reduce(0, +) == session.target.count)
            // Lines end between segments, never inside one.
            #expect(session.lines.allSatisfy { session.segmentStarts.contains($0.lowerBound) })
        }
        // Latin text keeps breaking at spaces.
        let latin = TypingSession(text: "one two three four five six seven", wrapWidth: 10)
        #expect(latin.lines.allSatisfy { line in line.upperBound == latin.target.count || latin.target[line.upperBound - 1] == " " })
    }

    @Test func thaiRunsBreakBetweenWords() {
        let text = "ภาษาไทยเป็นภาษาที่เขียนติดกันโดยไม่เว้นวรรคระหว่างคำและเว้นวรรคเมื่อจบความ"
        let units = text.typingUnits
        let ns = String(units) as NSString
        var starts = Set<Int>()
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byWords, .substringNotRequired]) { _, range, _, _ in
            starts.insert(String(ns.substring(to: range.location)).unicodeScalars.count)
        }
        let lines = TypingSession.wrap(units, width: 12)
        #expect(lines.count > 2)
        for line in lines.dropFirst() { #expect(starts.contains(line.lowerBound), "breaks inside a word at \(line.lowerBound): \(lines.map { String(units[$0]) }) starts \(starts.sorted())") }
    }

    @Test func tamilVowelSignsAreTypedWithTheVowelKeys() {
        let tamil = TypingConverter(scheme: .tamil99)
        #expect(tamil.units("கொடி") == ["க", "ஒ", "ட", "இ"])
        #expect(tamil.units("பள்ளிக்கு") == ["ப", "ள", "்", "ள", "இ", "க", "்", "க", "உ"])
        let segments = tamil.segments("கா")
        #expect(segments.allSatisfy { !$0.hasReading })
    }

    @MainActor @Test func tamilSentencesNeedNoOption() throws {
        TestPacks.load()
        let tamil = TypingLanguage(rawValue: "ta")
        guard tamil.isAvailable else { return }
        let converter = tamil.content.converter
        let layout = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Tamil99"))
        #expect(converter.layout(for: .usQWERTY).id == layout.id)
        let known = Curriculum.knownCharacters(through: 8, layout: layout)
        let ready = tamil.sentences.filter { converter.units($0).allSatisfy { $0 == " " || $0 == "." || known.contains($0) } }
        #expect(ready.count >= 40, "\(ready.count) sentences after the letter lessons")
    }
}
