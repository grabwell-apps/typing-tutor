import Foundation
import Testing
@testable import TypingTutorCore

/// Text Input Sources lookups are not safe across threads, so these run one at a time on the main actor.
@Suite(.serialized) @MainActor
struct FrenchTests {
    init() { TestPacks.load() }

    static let accented = "àâæçéèêëîïôœùûüÿÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸ"
    /// Letters, digits and the punctuation French text may use.
    static let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:!?'\"()-«»€\n" + accented)

    /// French spacing: a space before ? ! : ; and », after «, none before . or ,.
    static func spacingProblems(_ text: String) -> [String] {
        var problems: [String] = []
        let chars = Array(text)
        for (i, c) in chars.enumerated() {
            let before = i > 0 ? chars[i - 1] : " "
            if "?!:;»".contains(c), before != " ", !"?!.\n".contains(before), !(c == ":" && before.isNumber) {
                problems.append(String(chars[max(0, i - 12)...min(chars.count - 1, i + 3)]))
            }
            if ".,".contains(c), before == " " { problems.append(String(chars[max(0, i - 12)...i])) }
        }
        return problems
    }

    @Test func contentIsLargeEnoughAndFollowsFrenchTypography() {
        let fr = TypingLanguage.french
        #expect(fr.sentences.count >= 150)
        #expect(fr.sentences.filter { $0.allSatisfy { !(Self.accented + "«»").contains($0) } }.count >= 60)
        #expect(fr.sentences.contains { $0.contains("«") && $0.contains("»") })
        #expect(fr.words.count >= 1200)
        #expect(fr.commonWords.count >= 100)
        #expect(TestPacks.pack("fr").tests.count == 6)
        #expect(fr.testTexts.allSatisfy { $0.id.hasPrefix("fr-") })
        #expect(fr.words.allSatisfy { $0.allSatisfy(\.isLetter) })
        let passages = (0..<6).flatMap { ReadingCourse.passages(level: $0, language: .french).map(\.body) }
        #expect(passages.count == 18)
        let everything = fr.sentences + fr.juniorSentences + fr.words + fr.testTexts.map(\.body) + passages
        for text in everything {
            #expect(text.allSatisfy(Self.allowed.contains), "\(text)")
            #expect(!text.contains("  "), "\(text)")
            #expect(Self.spacingProblems(text).isEmpty, "\(Self.spacingProblems(text))")
        }
    }

    @Test func linesNeverBreakAtAFrenchSpace() {
        let text = Array("Il a dit : « Viens vite ! » Puis il a compté 27 600 étoiles ; quelle nuit ? Oui !")
        for width in 4...40 {
            let lines = TypingSession.wrap(text, width: width)
            for line in lines {
                let s = String(text[line])
                #expect(!"?!:;»".contains(s.first ?? "x"), "width \(width): \(s)")
                #expect(!s.hasSuffix("« "), "width \(width): \(s)")
                #expect(!s.hasPrefix("600"), "width \(width): \(s)")
            }
            #expect(lines.map { String(text[$0]) }.joined() == String(text))
        }
    }

    @Test func frenchLayoutTypesAccents() throws {
        let map = try #require(KeyboardLayoutMap.installed(id: "com.apple.keylayout.French"))
        // AZERTY: é è à ç ù have their own keys; â ê î ô û use the ^ accent key.
        for c in "éèàçù" { #expect(map.strokes(for: c)?.count == 1, "\(c)") }
        let circumflex = try #require(map.strokes(for: "ê"))
        #expect(circumflex.count == 2 && map.deadKeys.contains(circumflex[0]))
        #expect(map.strokes(for: "a")?.first?.code == 12)   // the A key is where QWERTY has Q
        #expect(map.canType("«") && map.canType("»") && map.canType("œ"))
        #expect(AlphabetRace.alphabet(for: .french, layout: map).count == 26)
    }

    @Test func accentsCourseDrillsFrenchAndStaysTypeable() throws {
        for id in ["com.apple.keylayout.French", "com.apple.keylayout.US"] {
            let map = try #require(KeyboardLayoutMap.installed(id: id))
            #expect(Course.accents.newCharacters(lesson: 0, layout: map, language: .french) == Array("éèàùç"))
            for lesson in Course.accents.lessons.indices {
                for kind in Course.accents.exercises {
                    let text = Course.accents.text(for: kind, lesson: lesson, layout: map, seed: 7, language: .french)
                    #expect(!text.isEmpty, "\(id) L\(lesson) \(kind)")
                    #expect(text.allSatisfy { $0 == "\n" || map.canType($0) }, "\(id) L\(lesson) \(kind): \(text)")
                }
            }
            let quotes = Course.accents.text(for: .wordDrill, lesson: 3, layout: map, seed: 3, language: .french)
            #expect(quotes.contains("« ") && quotes.contains(" »"), "\(id): \(quotes)")
        }
        #expect(Course.available(for: .french).contains { $0.id == .accents })
    }

    @Test func touchCourseUsesFrenchWords() {
        let french = Set(TypingLanguage.french.words.map { $0.lowercased() })
        let text = Course.touch.text(for: .wordDrill, lesson: Curriculum.lessons.count - 1, layout: .usQWERTY,
                                     seed: 5, language: .french)
        let words = text.split(whereSeparator: { $0 == " " || $0 == "\n" })
            .map { String($0.filter(\.isLetter)).lowercased() }.filter { !$0.isEmpty }
        #expect(!words.isEmpty)
        #expect(words.filter { french.contains($0) }.count * 10 >= words.count * 9, "\(text)")
    }

    @Test func crazySentencesAgreeAndElide() {
        var rng = SeededRandom(seed: 13)
        let nouns = Dictionary(uniqueKeysWithValues: TestPacks.pack("fr").crazy.nouns.map { entry -> (String, Bool) in
            let parts = entry.split(separator: ":").map(String.init)
            return (parts[1], parts[0] == "f")
        })
        var masculine = Set<String>(), feminine = Set<String>()
        for entry in TestPacks.pack("fr").crazy.adjectives {
            let forms = entry.split(separator: "/").map(String.init)
            if forms.count == 2, forms[0] != forms[1] { masculine.insert(forms[0]); feminine.insert(forms[1]) }
        }
        let vowels = Set("aeiouyàâéèêëîïôœæù")
        for sentence in CrazySentences.make(focus: [], count: 200, rng: &rng, language: .french) {
            #expect(!sentence.contains(":") && !sentence.contains("/") && !sentence.contains(" de le ") && !sentence.contains(" à le "))
            let words = sentence.dropLast().split(separator: " ").map(String.init)
            for (i, raw) in words.enumerated() {
                let word = raw.hasPrefix("l'") ? String(raw.dropFirst(2)) : raw
                guard let isFeminine = nouns[word], i + 1 < words.count else { continue }
                let adjective = words[i + 1]
                #expect(isFeminine ? !masculine.contains(adjective) : !feminine.contains(adjective), "\(sentence)")
                if i > 0 {
                    let article = words[i - 1].lowercased()
                    if ["le", "un", "du", "au"].contains(article) { #expect(!isFeminine, "\(sentence)") }
                    if ["la", "une"].contains(article) { #expect(isFeminine, "\(sentence)") }
                    if ["le", "la"].contains(article) { #expect(!vowels.contains(word.first!), "\(sentence)") }
                }
            }
        }
    }

    @Test func bookIsTypeable() throws {
        let book = try #require(Book.forLanguage(.french))
        #expect(book.id == "daudet-moulin" && book.chapters.count == 8)
        #expect(book.pageCount > 100)
        for chapter in book.chapters {
            for page in chapter.pages {
                #expect(!page.isEmpty && page.allSatisfy(Self.allowed.contains))
                #expect(Self.spacingProblems(page).isEmpty, "\(chapter.title): \(Self.spacingProblems(page))")
            }
        }
    }
}
