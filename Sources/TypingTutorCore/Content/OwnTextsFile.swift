import Foundation

/// The user's own test texts as a file to share: `{"format": "keycoach-texts", "version": 1, "texts": [...]}`.
public enum OwnTextsFile {
    // The tag keeps the app's old name (KeyCoach), so files made before the rename still open.
    public static let format = "keycoach-texts"
    public static let version = 1
    public static let maximumBytes = 5_000_000

    struct Entry: Codable {
        var title: String
        var body: String
    }

    struct Envelope: Codable {
        var format: String
        var version: Int
        var texts: [Entry]
    }

    public enum ImportError: Error, Equatable { case tooLarge, notTexts, newerVersion, empty }

    public static func export(_ texts: [CustomText]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Envelope(format: format, version: version,
                                           texts: texts.map { Entry(title: $0.title, body: $0.body) }))
    }

    /// The file's texts as new custom texts, leaving out any already in `existing` (same title and body).
    public static func importTexts(_ data: Data, existing: [CustomText] = []) throws -> [CustomText] {
        guard data.count <= maximumBytes else { throw ImportError.tooLarge }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data), envelope.format == format else {
            throw ImportError.notTexts
        }
        guard envelope.version <= version else { throw ImportError.newerVersion }
        let known = Set(existing.map { "\($0.title)\u{0}\($0.body)" })
        var seen = known
        let texts = envelope.texts.compactMap { entry -> CustomText? in
            let body = CustomLesson.normalised(entry.body)
            let title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, seen.insert("\(title)\u{0}\(body)").inserted else { return nil }
            return CustomText(title: title.isEmpty ? String(localized: "Untitled") : title, body: body)
        }
        guard !texts.isEmpty || !envelope.texts.isEmpty else { throw ImportError.empty }
        return texts
    }
}
