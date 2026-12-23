import Foundation
import Testing
@testable import TypingTutorCore

/// Text Input Sources lookups are not safe across threads, so these run one at a time on the main actor.
@Suite(.serialized) @MainActor
struct SpanishTests {
    init() { TestPacks.load() }

    /// Letters, digits and the punctuation Spanish text may use.
    static let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 áéíóúüñÁÉÍÓÚÜÑ¿¡.,;:!?'\"()-\n")

    @Test func contentIsLargeEnoughAndUsesSpanishCharacters() {
        let es = TypingLanguage.spanish
        #expect(es.sentences.count >= 120)
        #expect(es.sentences.filter { $0.allSatisfy { !"áéíóúüñÁÉÍÓÚÜÑ¿¡".contains($0) } }.count >= 60)
        #expect(es.words.count >= 1000)
        #expect(es.commonWords.count >= 100)
        #expect(TestPacks.pack("es").tests.count == 6)
        #expect(es.testTexts.count == 6 + NumberTests.texts(for: .spanish).count)
        #expect(es.testTexts.allSatisfy { $0.id.hasPrefix("es-") })
        let everything = es.sentences + es.juniorSentences + es.words + es.testTexts.map(\.body)
        for text in everything {
            #expect(text.allSatisfy(Self.allowed.contains), "\(text)")
        }
        // Questions and exclamations open as well as close.
        for s in es.sentences where s.contains("?") { #expect(s.contains("¿"), "\(s)") }
        for s in es.sentences where s.contains("!") { #expect(s.contains("¡"), "\(s)") }
    }

    @Test func spanishLayoutTypesAccentsWithTheAccentKey() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Spanish-ISO"))
        #expect(!map.deadKeys.isEmpty)
        // The accent key types nothing alone, so the home row has no character there.
        for dead in map.deadKeys where !dead.option {
            #expect(map.character(code: dead.code, shifted: dead.shift) == nil)
        }
        let acute = try #require(map.strokes(for: "á"))
        #expect(acute.count == 2)
        #expect(map.deadKeys.contains(acute[0]))
        #expect(map.strokes(for: "a") == [acute[1]])
        #expect(map.strokes(for: "ñ")?.count == 1)
        #expect(map.strokes(for: "¿")?.count == 1)
        #expect(map.canType("Ü"))
    }

    @Test func spanishAlphabetRaceIncludesÑ() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Spanish-ISO"))
        let letters = AlphabetRace.alphabet(for: .spanish, layout: map)
        #expect(letters.count == 27 && letters[14] == "ñ")
    }

    @Test func usLayoutTypesAccentsWithOption() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.US"))
        let acute = try #require(map.strokes(for: "é"))
        #expect(acute.count == 2 && acute[0].option)
        #expect(map.strokes(for: "ñ")?.first?.option == true)
        #expect(map.strokes(for: "¡")?.count == 1)
        #expect(map.label(for: acute[0]).hasPrefix("⌥"))
    }

    @Test func accentsCourseOnlyAppearsForLanguagesWithAccents() {
        #expect(!Course.available(for: .english).contains { $0.id == .accents })
        #expect(Course.available(for: .spanish).contains { $0.id == .accents })
    }

    @Test func accentsCourseDrillsTheAccentsAndStaysTypeable() throws {
        for id in ["com.apple.keylayout.Spanish-ISO", "com.apple.keylayout.US"] {
            let map = try #require(KeyboardLayoutMap.installed(id: id))
            #expect(Course.accents.newCharacters(lesson: 0, layout: map, language: .spanish) == Array("áéíóú"))
            for lesson in Course.accents.lessons.indices {
                for kind in Course.accents.exercises {
                    let text = Course.accents.text(for: kind, lesson: lesson, layout: map, seed: 7, language: .spanish)
                    #expect(!text.isEmpty, "\(id) L\(lesson) \(kind)")
                    #expect(text.allSatisfy { $0 == "\n" || map.canType($0) }, "\(id) L\(lesson) \(kind): \(text)")
                }
            }
            let drill = Course.accents.text(for: .keyDrill, lesson: 0, layout: map, seed: 1, language: .spanish)
            #expect(drill.contains { "áéíóú".contains($0) })
            let questions = Course.accents.text(for: .wordDrill, lesson: 3, layout: map, seed: 3, language: .spanish)
            #expect(questions.contains("¿") || questions.contains("¡"))
        }
    }

    @Test func touchCourseUsesSpanishWords() {
        let spanish = Set(TypingLanguage.spanish.words.map { $0.lowercased() })
        let text = Course.touch.text(for: .wordDrill, lesson: Curriculum.lessons.count - 1, layout: .usQWERTY,
                                     seed: 5, language: .spanish)
        // The last lesson attaches symbols to words; compare the letters.
        let words = text.split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map { String($0.filter(\.isLetter)).lowercased() }.filter { !$0.isEmpty }
        #expect(!words.isEmpty)
        #expect(words.filter { spanish.contains($0) }.count * 10 >= words.count * 9, "\(text)")
    }

    @Test func crazySentencesAgreeInGender() {
        var rng = SeededRandom(seed: 11)
        let nouns = Dictionary(uniqueKeysWithValues: TestPacks.pack("es").crazy.nouns.map { entry -> (String, Bool) in
            let parts = entry.split(separator: ":").map(String.init)
            return (parts[1], parts[0] == "f")
        })
        var masculine = Set<String>(), feminine = Set<String>()
        for entry in TestPacks.pack("es").crazy.adjectives {
            let forms = entry.split(separator: "/").map(String.init)
            if forms.count == 2 { masculine.insert(forms[0]); feminine.insert(forms[1]) }
        }
        let sentences = CrazySentences.make(focus: [], count: 200, rng: &rng, language: .spanish)
        for sentence in sentences {
            #expect(!sentence.contains(":") && !sentence.contains("/") && !sentence.contains(" a el ") && !sentence.contains(" de el "))
            let words = sentence.trimmingCharacters(in: .punctuationCharacters).split(separator: " ").map(String.init)
            for (i, word) in words.enumerated() where i + 1 < words.count {
                guard let isFeminine = nouns[word] else { continue }
                let adjective = words[i + 1]
                #expect(isFeminine ? !masculine.contains(adjective) : !feminine.contains(adjective), "\(sentence)")
                if i > 0 {
                    let article = words[i - 1].lowercased()
                    if ["el", "un", "al", "del"].contains(article) { #expect(!isFeminine, "\(sentence)") }
                    if ["la", "una"].contains(article) { #expect(isFeminine, "\(sentence)") }
                }
            }
        }
        #expect(sentences.contains { $0.contains(" al ") || $0.contains(" a la ") })
    }
}
