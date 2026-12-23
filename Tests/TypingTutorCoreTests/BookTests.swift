import Foundation
import Testing
@testable import TypingTutorCore

struct BookTests {
    init() { TestPacks.load() }

    @Test func booksSplitIntoPagesOfAboutOneHundredFiftyWords() {
        for book in Book.all {
            #expect(!book.chapters.isEmpty)
            for chapter in book.chapters {
                #expect(!chapter.pages.isEmpty, "\(book.id) \(chapter.title)")
                for page in chapter.pages {
                    let words = BookChapter.wordCount(page)
                    #expect(words <= BookChapter.pageWords * 2, "\(book.id) \(chapter.title): \(words) words")
                    #expect(!page.contains("\n") && !page.contains("  "))
                }
                // Every page but the last is at least two thirds of a page long.
                for page in chapter.pages.dropLast() {
                    #expect(BookChapter.wordCount(page) >= BookChapter.pageWords * 2 / 3, "\(book.id) \(chapter.title)")
                }
                // Nothing is lost or reordered.
                let original = chapter.text.split(whereSeparator: \.isWhitespace)
                let paged = chapter.pages.joined(separator: " ").split(whereSeparator: \.isWhitespace)
                #expect(original == paged)
            }
        }
        #expect(Book.alice.chapters.count == 12)
        #expect(Book.alice.pageCount > 120)
    }

    @Test func bookTextIsTypeable() throws {
        let english = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:?!'\"()-\n")
        let spanish = english.union("áéíóúüñÁÉÍÓÚÜÑ¿¡")
        #expect(Book.alice.chapters.allSatisfy { $0.text.allSatisfy(english.contains) })
        let becquer = try #require(Book.forLanguage(.spanish))
        #expect(becquer.id == "becquer-leyendas")
        #expect(becquer.chapters.allSatisfy { $0.text.allSatisfy(spanish.contains) })
        // Today's spelling: the old accented preposition "á" is gone.
        #expect(!becquer.chapters.contains { $0.text.contains(" á ") })
    }

    @Test func longParagraphsBreakAtSentenceEnds() {
        let sentence = "One two three four five six seven eight nine ten."
        let paragraph = Array(repeating: sentence, count: 40).joined(separator: " ")
        let pages = BookChapter.paginate(paragraph, target: 150)
        #expect(pages.count > 1)
        #expect(pages.allSatisfy { $0.hasSuffix(".") })
    }

    @Test func progressCarriesOnWhereTheLearnerStopped() {
        let store = DataStore(fileURL: nil)
        let book = Book.alice
        #expect(store.nextPage(of: book) == BookPage(chapter: 0, page: 0))
        store.markRead(BookPage(chapter: 0, page: 0), of: book)
        store.markRead(BookPage(chapter: 0, page: 1), of: book)
        #expect(store.nextPage(of: book) == BookPage(chapter: 0, page: 2))
        #expect(store.pagesRead(chapter: 0, of: book) == 2)
        let lastOfFirst = BookPage(chapter: 0, page: book.chapters[0].pages.count - 1)
        #expect(book.page(after: lastOfFirst) == BookPage(chapter: 1, page: 0))
        let end = BookPage(chapter: 11, page: book.chapters[11].pages.count - 1)
        #expect(book.page(after: end) == nil)
        // Saved and loaded with the rest of the user's data.
        let data = try? JSONEncoder().encode(store.data)
        let decoded = data.flatMap { try? JSONDecoder().decode(UserData.self, from: $0) }
        #expect(decoded?.bookPages.count == 2)
    }
}

struct ReadingCourseTests {
    init() { TestPacks.load() }

    @Test func everyLevelHasThreePassagesThatGrowLonger() {
        for language in TypingLanguage.allCases {
            var previous = 0
            for level in Course.reading.lessons.indices {
                let passages = ReadingCourse.passages(level: level, language: language)
                #expect(passages.count == 3, "\(language) level \(level)")
                let average = passages.map(\.wordCount).reduce(0, +) / max(passages.count, 1)
                #expect(average > previous, "\(language) level \(level)")
                previous = average
                for kind in Course.reading.exercises {
                    let text = Course.reading.text(for: kind, lesson: level, layout: .usQWERTY, language: language)
                    #expect(!text.isEmpty && !text.contains("\n") && !text.contains("  "))
                }
            }
        }
        // Passages are fixed: the same text every time, whatever the drill length.
        let a = Course.reading.text(for: .exam, lesson: 2, layout: .usQWERTY, seed: 1, length: 0.5)
        let b = Course.reading.text(for: .exam, lesson: 2, layout: .usQWERTY, seed: 2, length: 1.5)
        #expect(a == b)
    }

    @Test func passagesAreTypeableOnTheirLayouts() {
        let us = KeyboardLayoutMap.usQWERTY
        for level in Course.reading.lessons.indices {
            for passage in ReadingCourse.passages(level: level, language: .english) {
                #expect(passage.body.allSatisfy { us.location(of: $0) != nil }, "\(passage.title)")
            }
        }
        let spanish = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .,;:?!'\"()-áéíóúüñÁÉÍÓÚÜÑ¿¡")
        for level in Course.reading.lessons.indices {
            for passage in ReadingCourse.passages(level: level, language: .spanish) {
                #expect(passage.body.allSatisfy(spanish.contains), "\(passage.title)")
            }
        }
    }
}
