import Foundation

/// A public-domain book to type, chapter by chapter and page by page.
public struct Book: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let author: String
    public let year: Int
    public let language: TypingLanguage
    public let chapters: [BookChapter]

    /// The book offered for a typing language: Alice in English, the pack's book otherwise (nil if it has none).
    public static func forLanguage(_ language: TypingLanguage) -> Book? {
        language == .english ? alice : language.content.book
    }

    /// Alice and the books of the installed packs.
    public static var all: [Book] { [alice] + LanguagePacks.shared.installed.compactMap { LanguagePacks.shared.content(for: $0.code)?.book } }

    public static func with(id: String) -> Book? { all.first { $0.id == id } }

    public var pageCount: Int { chapters.reduce(0) { $0 + $1.pages.count } }
}

public struct BookChapter: Sendable {
    public let title: String
    /// Paragraphs, separated by line breaks.
    public let text: String
    /// The chapter split into pages of about `Self.pageWords` words, at paragraph or sentence ends.
    public let pages: [String]

    /// Words per page: two to four minutes of typing for most learners.
    public static let pageWords = 150

    public init(title: String, text: String) {
        self.title = title
        self.text = text
        pages = Self.paginate(text, target: Self.pageWords)
    }

    /// Splits paragraphs into pages of at least `target` words (the last may be shorter), breaking long paragraphs at
    /// sentence ends. Paragraphs on one page are joined with a space, so a page is typed as one block.
    static func paginate(_ text: String, target: Int) -> [String] {
        let maximum = target * 3 / 2
        var pieces: [String] = []
        // Long paragraphs go in as groups of sentences, so a page can fill up to its target without running long.
        for paragraph in text.split(separator: "\n").map(String.init) where !paragraph.isEmpty {
            if wordCount(paragraph) <= target / 2 {
                pieces.append(paragraph)
            } else {
                pieces.append(contentsOf: splitSentences(paragraph, maximum: target / 2))
            }
        }
        var pages: [String] = []
        var current: [String] = []
        var words = 0
        for piece in pieces {
            let n = wordCount(piece)
            if words > 0 && words + n > maximum {
                pages.append(current.joined(separator: " "))
                current = []
                words = 0
            }
            current.append(piece)
            words += n
            if words >= target {
                pages.append(current.joined(separator: " "))
                current = []
                words = 0
            }
        }
        if !current.isEmpty {
            // A short tail joins the previous page rather than standing alone.
            if words < target / 3, let last = pages.popLast() {
                pages.append(last + " " + current.joined(separator: " "))
            } else {
                pages.append(current.joined(separator: " "))
            }
        }
        return pages
    }

    /// Groups of whole sentences of up to about `maximum` words.
    static func splitSentences(_ paragraph: String, maximum: Int) -> [String] {
        var sentences: [String] = []
        var current = ""
        var previous: Character = " "
        for c in paragraph {
            current.append(c)
            // A sentence ends at . ! ? (or a closing quote after one) followed by a space; Thai, which has no full
            // stop, at any space.
            if c == " ", ".!?\"؟۔।॥。！？".contains(previous) || previous.unicodeScalars.contains(where: Self.isThai),
               current.count > 1 {
                sentences.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
            previous = c
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty { sentences.append(current.trimmingCharacters(in: .whitespaces)) }
        var groups: [String] = []
        var group: [String] = []
        var words = 0
        for sentence in sentences {
            let n = wordCount(sentence)
            if words > 0 && words + n > maximum {
                groups.append(group.joined(separator: " "))
                group = []
                words = 0
            }
            group.append(sentence)
            words += n
        }
        if !group.isEmpty { groups.append(group.joined(separator: " ")) }
        return groups
    }

    /// Words on a page: runs between spaces; Chinese and Japanese one per two characters; Thai, which spaces
    /// phrases rather than words, one per five letters.
    static func wordCount(_ s: String) -> Int {
        s.split(separator: " ").reduce(0) { count, token in
            let thai = token.unicodeScalars.filter { isThai($0) }.count
            return count + (thai > 0 ? max(1, thai / 5) : ReadingPassage.wordCount(of: String(token)))
        }
    }

    static func isThai(_ s: Unicode.Scalar) -> Bool { (0x0E00...0x0E7F).contains(s.value) }
}

/// One page of a book: which chapter, which page.
public struct BookPage: Hashable, Sendable, Codable {
    public let chapter: Int
    public let page: Int

    public init(chapter: Int, page: Int) {
        self.chapter = chapter
        self.page = page
    }

    /// Stored with the book id: "alice:3:12".
    public func key(book: String) -> String { "\(book):\(chapter):\(page)" }
}

extension Book {
    public func text(of page: BookPage) -> String? {
        guard chapters.indices.contains(page.chapter), chapters[page.chapter].pages.indices.contains(page.page) else { return nil }
        return chapters[page.chapter].pages[page.page]
    }

    /// The page after `page`, moving on to the next chapter; nil at the end of the book.
    public func page(after page: BookPage) -> BookPage? {
        if chapters.indices.contains(page.chapter), page.page + 1 < chapters[page.chapter].pages.count {
            return BookPage(chapter: page.chapter, page: page.page + 1)
        }
        var chapter = page.chapter + 1
        while chapters.indices.contains(chapter) {
            if !chapters[chapter].pages.isEmpty { return BookPage(chapter: chapter, page: 0) }
            chapter += 1
        }
        return nil
    }
}
