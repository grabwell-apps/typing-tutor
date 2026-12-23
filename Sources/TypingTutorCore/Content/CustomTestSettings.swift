import Foundation

/// Settings a custom test text carries with it, chosen by whoever added or shared the text.
/// Saved with the text and included when texts are exported.
public struct CustomTestSettings: Codable, Hashable, Sendable {
    /// A pass mark: a minimum speed (in WPM, net or gross) and a minimum accuracy (%).
    public struct PassMark: Codable, Hashable, Sendable {
        public var speed: Double
        public var accuracy: Double
        /// Measure the speed as gross (all characters typed) instead of net (errors taken off).
        public var gross: Bool

        public static let speedRange: ClosedRange<Double> = 1...300
        public static let accuracyRange: ClosedRange<Double> = 0...100

        public init(speed: Double, accuracy: Double, gross: Bool = false) {
            self.speed = speed
            self.accuracy = accuracy
            self.gross = gross
        }

        enum CodingKeys: String, CodingKey { case speed, accuracy, gross }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? 30
            accuracy = try c.decodeIfPresent(Double.self, forKey: .accuracy) ?? 94
            gross = try c.decodeIfPresent(Bool.self, forKey: .gross) ?? false
        }

        /// Values brought into range, so a hand-edited file can't ask for the impossible.
        public var validated: PassMark {
            func clamp(_ v: Double, _ r: ClosedRange<Double>, _ fallback: Double) -> Double {
                v.isFinite ? min(max(v, r.lowerBound), r.upperBound) : fallback
            }
            return PassMark(speed: clamp(speed, Self.speedRange, 30), accuracy: clamp(accuracy, Self.accuracyRange, 94), gross: gross)
        }
    }

    public static let minuteRange: ClosedRange<Int> = 1...60

    /// The time limit in minutes; nil means no time limit (the test runs until the whole text is typed).
    public var minutes: Int?
    /// The learner can't choose a different duration for this text.
    public var lockTime: Bool
    /// When the text ends before the time is up, it starts again. Only applies with a time limit.
    public var loop: Bool
    public var hideResults: Bool
    public var preventBackspace: Bool
    /// Nil when the test has no pass mark.
    public var passMark: PassMark?

    public init(minutes: Int? = 2, lockTime: Bool = false, loop: Bool = false, hideResults: Bool = false,
                preventBackspace: Bool = false, passMark: PassMark? = nil) {
        self.minutes = minutes
        self.lockTime = lockTime
        self.loop = loop
        self.hideResults = hideResults
        self.preventBackspace = preventBackspace
        self.passMark = passMark
    }

    enum CodingKeys: String, CodingKey { case minutes, lockTime, loop, hideResults, preventBackspace, passMark }

    /// Every field is optional on disk. A missing `minutes` means no time limit.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        minutes = try? c.decodeIfPresent(Int.self, forKey: .minutes)
        lockTime = (try? c.decodeIfPresent(Bool.self, forKey: .lockTime)) ?? false
        loop = (try? c.decodeIfPresent(Bool.self, forKey: .loop)) ?? false
        hideResults = (try? c.decodeIfPresent(Bool.self, forKey: .hideResults)) ?? false
        preventBackspace = (try? c.decodeIfPresent(Bool.self, forKey: .preventBackspace)) ?? false
        passMark = try? c.decodeIfPresent(PassMark.self, forKey: .passMark)
    }

    /// Values brought into range: minutes 1–60, pass mark within its limits.
    public var validated: CustomTestSettings {
        var s = self
        s.minutes = minutes.map { min(max($0, Self.minuteRange.lowerBound), Self.minuteRange.upperBound) }
        s.passMark = passMark?.validated
        return s
    }

    /// The time limit in seconds, or nil for no limit.
    public var timeLimit: TimeInterval? { minutes.map { TimeInterval($0 * 60) } }

    /// True when the text repeats: looping is on and there is a time limit to fill.
    public var loops: Bool { loop && minutes != nil }

    // MARK: - Session text

    /// The speed a looped text is built to outlast.
    public static let loopWordsPerMinute: Double = 150

    /// The text to type in a test. With `loop` and a time limit, the body is repeated enough times that even
    /// a typist at `wordsPerMinute` (five characters a word) can't reach the end before the time is up. Copies
    /// are joined by a space, or by a line break when the body has line breaks of its own.
    public static func sessionText(_ body: String, minutes: Int?, loop: Bool,
                                   wordsPerMinute: Double = loopWordsPerMinute) -> String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard loop, let minutes, minutes > 0, !trimmed.isEmpty else { return body }
        let needed = Double(minutes) * wordsPerMinute * 5
        let separator = trimmed.contains("\n") ? "\n" : " "
        let unit = Double(trimmed.count + separator.count)
        let copies = max(1, Int((needed / unit).rounded(.up)) + 1)
        return Array(repeating: trimmed, count: copies).joined(separator: separator)
    }
}

// MARK: - Texts file (version 2)

/// The user's own test texts as a file to share: `{"format": "keycoach-texts", "version": 2, "texts": [...]}`.
/// Version 2 adds each text's author and test settings; version 1 files (title and body only) still import.
public enum TestTextsFile {
    // The tag keeps the app's old name (KeyCoach), so files made before the rename still open.
    public static let format = "keycoach-texts"
    public static let version = 2
    public static let maximumBytes = 5_000_000

    struct Entry: Codable {
        var title: String
        var body: String
        var author: String?
        var settings: CustomTestSettings?

        init(title: String, body: String, author: String?, settings: CustomTestSettings?) {
            self.title = title
            self.body = body
            self.author = author
            self.settings = settings
        }

        enum CodingKeys: String, CodingKey { case title, body, author, settings }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
            body = try c.decode(String.self, forKey: .body)
            author = try? c.decodeIfPresent(String.self, forKey: .author)
            settings = try? c.decodeIfPresent(CustomTestSettings.self, forKey: .settings)
        }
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
        let entries = texts.map { Entry(title: $0.title, body: $0.body, author: $0.author, settings: $0.settings) }
        return try encoder.encode(Envelope(format: format, version: version, texts: entries))
    }

    /// The file's texts as new custom texts, leaving out any already in `existing` (same title and body).
    /// Reads version 1 and version 2 files.
    public static func importTexts(_ data: Data, existing: [CustomText] = []) throws -> [CustomText] {
        guard data.count <= maximumBytes else { throw ImportError.tooLarge }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data), envelope.format == format else {
            throw ImportError.notTexts
        }
        guard envelope.version <= version else { throw ImportError.newerVersion }
        var seen = Set(existing.map { "\($0.title)\u{0}\($0.body)" })
        let texts = envelope.texts.compactMap { entry -> CustomText? in
            let body = CustomLesson.normalised(entry.body)
            let title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, seen.insert("\(title)\u{0}\(body)").inserted else { return nil }
            let author = entry.author.map { CustomText.clean($0, maxLength: 80) }
            return CustomText(title: title.isEmpty ? String(localized: "Untitled") : title, body: body,
                              author: author?.isEmpty == false ? author : nil, settings: entry.settings?.validated)
        }
        guard !texts.isEmpty || !envelope.texts.isEmpty else { throw ImportError.empty }
        return texts
    }
}
