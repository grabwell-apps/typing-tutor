import Foundation
import Testing
@testable import TypingTutorCore

/// Lessons on layouts for other scripts: Cyrillic letters on extra keys, Arabic Shift letters instead of
/// capitals, no vowel marks among symbols, and the layout's own digits.
@Suite(.serialized) @MainActor
struct ScriptLayoutTests {
    @Test func russianLessonsTeachEveryLetter() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Russian"))
        let letters = Curriculum.knownCharacters(through: 8, layout: map).filter(\.isLetter)
        for c in "абвгдеёжзийклмнопрстуфхцчшщъыьэюя" { #expect(letters.contains(c), "\(c)") }
        #expect(Curriculum.newCharacters(lesson: 0, layout: map) == Array("фываолдж"))
        let capitals = Set(Curriculum.newCharacters(lesson: 9, layout: map))
        #expect(capitals.contains("Ж") && capitals.contains("Ё") && capitals.allSatisfy(\.isUppercase))
        #expect(Curriculum.newCharacters(lesson: 12, layout: map).allSatisfy { !$0.isLetter })
    }

    @Test func arabicShiftLettersAndDigits() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Arabic"))
        let letters = Curriculum.knownCharacters(through: 8, layout: map).filter(\.isLetter)
        for c in "ابتثجحخدذرزسشصضطظعغفقكلمنهوية" { #expect(letters.contains(c), "\(c)") }
        #expect(!letters.contains("ـ"))
        let shiftLetters = Curriculum.newCharacters(lesson: 9, layout: map)
        #expect(!shiftLetters.isEmpty && shiftLetters.allSatisfy { $0.isLetter && !Curriculum.isMark($0) })
        #expect(shiftLetters.contains("آ"))
        let symbols = Curriculum.newCharacters(lesson: 12, layout: map)
        #expect(symbols.allSatisfy { !Curriculum.isMark($0) && !$0.isLetter }, "\(symbols)")
        let digits = SymbolsCourse.newCharacters(lesson: 0, layout: map) + SymbolsCourse.newCharacters(lesson: 1, layout: map)
        #expect(Set(digits) == Set("٠١٢٣٤٥٦٧٨٩"))
        let known = SymbolsCourse.knownCharacters(through: 2, layout: map)
        #expect(SymbolsCourse.knowsAllDigits(known))
        #expect(SymbolsCourse.inLayoutDigits("7:45", known: known) == "٧:٤٥")
        let text = SymbolsCourse.text(for: .wordDrill, lesson: 1, layout: map, seed: 3, length: 1)
        #expect(!text.isEmpty && !text.contains(where: { $0.isASCII && $0.isNumber }), "\(text)")
    }

    @Test func urduAndPersianDigitsCount() throws {
        for id in ["com.apple.keylayout.Urdu", "com.apple.keylayout.Persian"] {
            let map = try #require(KeyboardLayoutMap.installed(id: id))
            let digits = SymbolsCourse.newCharacters(lesson: 0, layout: map) + SymbolsCourse.newCharacters(lesson: 1, layout: map)
            #expect(Set(digits) == Set("۰۱۲۳۴۵۶۷۸۹"), "\(id): \(digits)")
        }
    }

    @Test func lettersBuiltFromSeveralKeystrokes() {
        // कि is one letter on screen but two keys: क then the vowel sign ि.
        let session = TypingSession(text: "कि क")
        #expect(session.target.count == 4)
        session.handle(.character("क"))
        #expect(session.isCorrect(at: 0) == true && session.expected == "\u{93F}")
        session.handle(.character("\u{93F}"))
        #expect(session.isCorrect(at: 1) == true)
        // Input that arrives as one letter of two code points counts as two presses.
        let joined = TypingSession(text: "कि")
        joined.handle(.character(Character("कि")))
        #expect(joined.isFinished && joined.correctCount == 2 && joined.keystrokes == 2)
        #expect("किताब".typingHasPrefix("क") && !"किताब".hasPrefix("क"))
        #expect("é".typingUnits == ["é"])
        // क़ typed as one precomposed character matches text written क + ़ (its normal form).
        let nukta = TypingSession(text: "\u{915}\u{93C}")
        nukta.handle(.character("\u{958}"))
        #expect(nukta.isFinished && nukta.correctCount == 2)
    }

    @Test func indicAndThaiLessonsReachEveryLetter() throws {
        let cases: [(String, String)] = [
            ("com.apple.keylayout.Devanagari", "कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसहअआइईउऊएऐओऔािीुूेैोौंः्"),
            ("com.apple.keylayout.Thai", "กขคฆงจฉชซฌญฎฏฐฑฒณดตถทธนบปผฝพฟภมยรลวศษสหฬอฮะาำิีึืุูเแโใไ่้๊๋็์"),
            // Tamil99 puts the vowel signs on Option; the Accents course teaches those.
            ("com.apple.keylayout.Tamil99", "அஆஇஈஉஊஎஏஐஒஓஔஃகஙசஞடணதநபமயரலவழளறனஜஷஸஹ்"),
        ]
        for (id, letters) in cases {
            let map = try #require(KeyboardLayoutMap.installed(id: id))
            let known = Curriculum.knownCharacters(through: 12, layout: map)
            let missing = letters.typingUnits.filter { !known.contains($0) }
            #expect(missing.isEmpty, "\(id) misses \(String(missing))")
            #expect(letters.typingUnits.allSatisfy(map.canType), "\(id)")
            // The first lesson teaches keys on its own row, never a whole cluster typed by one key.
            #expect(Curriculum.newCharacters(lesson: 0, layout: map).allSatisfy { $0.unicodeScalars.count == 1 })
            // The Shift lesson keeps to the script (Tamil99 types a Latin X on Shift-T).
            #expect(!Curriculum.newCharacters(lesson: 9, layout: map).contains { $0.isASCII }, "\(id)")
        }
    }
}
