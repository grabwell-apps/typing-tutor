import Foundation
import Testing
@testable import TypingTutorCore

/// Text Input Sources lookups are not safe across threads, so these run one at a time on the main actor.
@Suite(.serialized) @MainActor
struct PortugueseTests {
    init() { TestPacks.load() }

    static let accented = "áàâãéêíóôõúçÁÀÂÃÉÊÍÓÔÕÚÇ"
    /// Letters, digits and the punctuation Portuguese text may use.
    static let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?'\"()-$%/\n" + accented)

    /// Ordinary spacing: no space before . , ; : ! ? and no double spaces.
    static func spacingProblems(_ text: String) -> [String] {
        var problems: [String] = []
        let chars = Array(text)
        for (i, c) in chars.enumerated() where i > 0 && ".,;:!?".contains(c) && chars[i - 1] == " " {
            problems.append(String(chars[max(0, i - 12)...i]))
        }
        if text.contains("  ") { problems.append("double space") }
        return problems
    }

    @Test func contentIsLargeEnoughAndTypeable() {
        let pt = TypingLanguage.portuguese
        #expect(pt.rawValue == "pt")
        #expect(pt.sentences.count >= 150)
        #expect(pt.sentences.filter { $0.allSatisfy { !Self.accented.contains($0) } }.count >= 40)
        #expect(pt.sentences.contains { $0.contains("ã") } && pt.sentences.contains { $0.contains("ç") })
        #expect(pt.words.count >= 1200)
        #expect(pt.commonWords.count >= 100)
        #expect(TestPacks.pack("pt").tests.count == 6)
        #expect(pt.testTexts.allSatisfy { $0.id.hasPrefix("pt-") })
        #expect(pt.words.allSatisfy { $0.allSatisfy(\.isLetter) })
        let passages = (0..<6).flatMap { ReadingCourse.passages(level: $0, language: .portuguese).map(\.body) }
        #expect(passages.count == 18)
        let everything = pt.sentences + pt.juniorSentences + pt.words + pt.testTexts.map(\.body) + passages
        for text in everything {
            #expect(text.allSatisfy(Self.allowed.contains), "\(text)")
            #expect(Self.spacingProblems(text).isEmpty, "\(Self.spacingProblems(text))")
        }
        let numbers = NumberTests.texts(for: .portuguese)
        #expect(!numbers.isEmpty && numbers.allSatisfy { $0.id.hasPrefix("pt-num-") })
        #expect(numbers.contains { $0.body.contains("R$") })
    }

    @Test func brazilianLayoutTypesAccents() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.Brazilian-ABNT2"))
        #expect(map.strokes(for: "ç")?.count == 1)
        // ã õ come from the ~ accent key, á é í ó ú from the ´ key, â ê ô from ^ (Shift ~).
        for c in "ãõáéíóúâêô" {
            let strokes = try #require(map.strokes(for: c), "\(c)")
            #expect(strokes.count == 2 && map.deadKeys.contains(strokes[0]), "\(c)")
        }
        #expect(map.canType("à") && map.canType("Ã") && map.canType("Ç"))
        #expect(AlphabetRace.alphabet(for: .portuguese, layout: map).count == 26)
        #expect(TypingLanguage.portuguese.suggestedLayouts.first == "com.apple.keylayout.Brazilian-ABNT2")
    }

    @Test func accentsCourseDrillsPortugueseAndStaysTypeable() throws {
        for id in ["com.apple.keylayout.Brazilian-ABNT2", "com.apple.keylayout.US", "com.apple.keylayout.Portuguese"] {
            let map = try #require(KeyboardLayoutMap.installed(id: id))
            #expect(Course.accents.newCharacters(lesson: 0, layout: map, language: .portuguese) == Array("áéíóú"))
            #expect(Course.accents.newCharacters(lesson: 1, layout: map, language: .portuguese) == Array("âêôãõ"))
            for lesson in Course.accents.lessons.indices {
                for kind in Course.accents.exercises {
                    let text = Course.accents.text(for: kind, lesson: lesson, layout: map, seed: 7, language: .portuguese)
                    #expect(!text.isEmpty, "\(id) L\(lesson) \(kind)")
                    #expect(text.allSatisfy { $0 == "\n" || map.canType($0) }, "\(id) L\(lesson) \(kind): \(text)")
                }
            }
            let cedilla = Course.accents.text(for: .wordDrill, lesson: 3, layout: map, seed: 3, language: .portuguese)
            #expect(cedilla.contains("ç") || cedilla.contains("à"), "\(id): \(cedilla)")
        }
        #expect(Course.available(for: .portuguese).contains { $0.id == .accents })
    }

    @Test func touchCourseUsesPortugueseWords() {
        let portuguese = Set(TypingLanguage.portuguese.words.map { $0.lowercased() })
        let text = Course.touch.text(for: .wordDrill, lesson: Curriculum.lessons.count - 1, layout: .usQWERTY,
                                     seed: 5, language: .portuguese)
        let words = text.split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map { String($0.filter(\.isLetter)).lowercased() }.filter { !$0.isEmpty }
        #expect(!words.isEmpty)
        #expect(words.filter { portuguese.contains($0) }.count * 10 >= words.count * 9, "\(text)")
    }

    @Test func crazySentencesAgreeAndContract() {
        var rng = SeededRandom(seed: 13)
        let nouns = Dictionary(uniqueKeysWithValues: TestPacks.pack("pt").crazy.nouns.map { entry -> (String, Bool) in
            let parts = entry.split(separator: ":").map(String.init)
            return (parts[1], parts[0] == "f")
        })
        var masculine = Set<String>(), feminine = Set<String>()
        for entry in TestPacks.pack("pt").crazy.adjectives {
            let forms = entry.split(separator: "/").map(String.init)
            if forms.count == 2, forms[0] != forms[1] { masculine.insert(forms[0]); feminine.insert(forms[1]) }
        }
        let sentences = CrazySentences.make(focus: [], count: 200, rng: &rng, language: .portuguese)
        #expect(sentences.count == 200)
        for sentence in sentences {
            #expect(!sentence.contains(":") && !sentence.contains("/"))
            for long in [" de o ", " de a ", " em o ", " em a "] { #expect(!sentence.contains(long), "\(sentence)") }
            #expect(sentence.first?.isUppercase == true && sentence.hasSuffix("."))
            let words = sentence.dropLast().split(separator: " ").map(String.init)
            for (i, word) in words.enumerated() {
                guard let isFeminine = nouns[word], i + 1 < words.count else { continue }
                let adjective = words[i + 1]
                #expect(isFeminine ? !masculine.contains(adjective) : !feminine.contains(adjective), "\(sentence)")
                if i > 0 {
                    let article = words[i - 1].lowercased()
                    if ["o", "um", "do", "no"].contains(article) { #expect(!isFeminine, "\(sentence)") }
                    if ["a", "uma", "da", "na"].contains(article) { #expect(isFeminine, "\(sentence)") }
                }
            }
        }
    }

    @Test func bookIsTypeableInTodaysSpelling() throws {
        let book = try #require(Book.forLanguage(.portuguese))
        #expect(book.id == "dom-casmurro" && book.language == .portuguese && book.chapters.count == 42)
        #expect(book.pageCount > 100)
        let text = book.chapters.map(\.text).joined(separator: "\n")
        // The 1899 spellings are gone.
        for old in [" elle ", " annos", " quasi ", "ph", "th", " pae ", " mãi ", "Capitú", " egual"] {
            #expect(!text.contains(old), "\(old)")
        }
        for chapter in book.chapters {
            #expect(!chapter.title.isEmpty)
            for page in chapter.pages {
                #expect(!page.isEmpty && page.allSatisfy(Self.allowed.contains), "\(chapter.title)")
                #expect(Self.spacingProblems(page).isEmpty, "\(chapter.title): \(Self.spacingProblems(page))")
            }
        }
    }
}
