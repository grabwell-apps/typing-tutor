import Foundation

/// A passage to type in the Reading course, or a page of a book.
public struct ReadingPassage: Hashable, Sendable {
    public let title: String
    public let body: String

    public init(title: String, body: String) {
        self.title = title
        self.body = body
    }

    public var wordCount: Int { Self.wordCount(of: body) }

    /// Words in a text: runs between spaces, and in Chinese and Japanese, which don't use spaces, one word for
    /// every two characters.
    public static func wordCount(of text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).reduce(0) { count, token in
            let wide = token.unicodeScalars.filter { (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) }.count
            return count + (wide > 0 ? max(1, (wide + 1) / 2) : 1)
        }
    }
}
