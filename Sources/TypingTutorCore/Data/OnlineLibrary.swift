import Foundation

// MARK: - Configuration

/// Where the online test library lives. Set at build time (`.env` → Info.plist, see `scripts/build-app.sh`),
/// never in code. Only a public key is accepted: a Supabase secret or service-role key is refused.
public struct LibraryConfig: Equatable, Sendable {
    public let url: URL
    public let key: String

    public static let urlInfoKey = "KCLibraryURL"
    public static let keyInfoKey = "KCLibraryKey"

    public init?(url rawURL: String?, key rawKey: String?) {
        let urlString = (rawURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let key = (rawKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !urlString.isEmpty, !key.isEmpty,
              let url = URL(string: urlString.hasSuffix("/") ? String(urlString.dropLast()) : urlString),
              let scheme = url.scheme?.lowercased(), scheme == "https" || (scheme == "http" && Self.isLocal(url)),
              url.host != nil,
              !Self.isSecret(key) else { return nil }
        self.url = url
        self.key = key
    }

    /// Reads the configuration from an Info.plist dictionary (normally `Bundle.main.infoDictionary`).
    public init?(info: [String: Any]?) {
        self.init(url: info?[Self.urlInfoKey] as? String, key: info?[Self.keyInfoKey] as? String)
    }

    /// Plain http is only allowed for a library on this Mac (local development).
    static func isLocal(_ url: URL) -> Bool {
        ["localhost", "127.0.0.1", "::1"].contains(url.host?.lowercased() ?? "")
    }

    /// True for keys that must never ship in an app: `sb_secret_…`, or a JWT whose role is service_role.
    public static func isSecret(_ key: String) -> Bool {
        if key.hasPrefix("sb_secret_") { return true }
        let parts = key.split(separator: ".")
        guard parts.count == 3 else { return false }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return (json["role"] as? String) == "service_role"
    }

    /// Legacy keys are JWTs and also go in the Authorization header; new publishable keys go only in `apikey`.
    var isJWT: Bool { key.split(separator: ".").count == 3 && key.hasPrefix("eyJ") }
}

// MARK: - Texts

/// One text as the library sends it (and as the cache stores it).
public struct LibraryText: Codable, Hashable, Sendable {
    public var slug: String
    public var title: String
    public var level: String
    public var category: String
    public var language: String
    public var body: String

    public init(slug: String, title: String, level: String, category: String, language: String, body: String) {
        self.slug = slug
        self.title = title
        self.level = level
        self.category = category
        self.language = language
        self.body = body
    }

    /// A test text, or nil if the row isn't usable (unknown level, too short, odd slug).
    public var testText: TestText? {
        guard let level = TestText.Level(rawValue: level.capitalized),
              slug.range(of: "^[a-z0-9-]{1,60}$", options: .regularExpression) != nil else { return nil }
        let body = CustomText.clean(body)
        let title = CustomText.clean(title, maxLength: 80)
        guard body.split(separator: " ").count >= 10, !title.isEmpty else { return nil }
        return TestText(id: TestText.onlinePrefix + slug, title: title, level: level,
                        category: category.isEmpty ? "General" : String(category.prefix(30)), body: body)
    }
}

extension TestText {
    public static let onlinePrefix = "online-"
    public var isOnline: Bool { id.hasPrefix(Self.onlinePrefix) }
}

// MARK: - Client

public enum LibraryError: Error, Equatable, LocalizedError {
    case http(Int)
    case badResponse

    public var errorDescription: String? {
        switch self {
        case .http(let code): return String(localized: "The library answered with error \(code).")
        case .badResponse: return String(localized: "The library sent something Grabwell Typing Tutor couldn't read.")
        }
    }
}

/// Downloads published texts from the library's REST endpoint (Supabase PostgREST).
public struct LibraryClient: Sendable {
    public let config: LibraryConfig
    let session: URLSession
    public static let maxTexts = 500

    public init(config: LibraryConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    public func request(language: String) -> URLRequest {
        var components = URLComponents(url: config.url.appendingPathComponent("rest/v1/library_texts"),
                                       resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "select", value: "slug,title,level,category,language,body"),
            URLQueryItem(name: "published", value: "eq.true"),
            URLQueryItem(name: "language", value: "eq.\(language)"),
            URLQueryItem(name: "order", value: "level.asc,title.asc"),
            URLQueryItem(name: "limit", value: "\(Self.maxTexts)"),
        ]
        var request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue(config.key, forHTTPHeaderField: "apikey")
        if config.isJWT { request.setValue("Bearer \(config.key)", forHTTPHeaderField: "Authorization") }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    public func fetch(language: String) async throws -> [LibraryText] {
        let (data, response) = try await session.data(for: request(language: language))
        guard let http = response as? HTTPURLResponse else { throw LibraryError.badResponse }
        guard (200..<300).contains(http.statusCode) else { throw LibraryError.http(http.statusCode) }
        guard let rows = try? JSONDecoder().decode([LibraryText].self, from: data) else { throw LibraryError.badResponse }
        return rows
    }
}

// MARK: - Cache

/// The last successful download, kept so the library works offline. Shared by all users of the Mac.
public struct LibraryCache: Codable, Equatable, Sendable {
    public var fetchedAt: Date
    public var language: String
    public var texts: [LibraryText]

    public init(fetchedAt: Date, language: String, texts: [LibraryText]) {
        self.fetchedAt = fetchedAt
        self.language = language
        self.texts = texts
    }

    /// Downloads older than this are refreshed when the Typing Test page opens.
    public static let maxAge: TimeInterval = 12 * 3600

    public func isStale(now: Date = Date()) -> Bool { now.timeIntervalSince(fetchedAt) > Self.maxAge }

    /// Usable texts, easiest first (the server sorts level names alphabetically), then by title.
    public var testTexts: [TestText] {
        let rank: [TestText.Level: Int] = [.beginner: 0, .intermediate: 1, .advanced: 2]
        return texts.compactMap(\.testText).sorted {
            rank[$0.level] != rank[$1.level] ? rank[$0.level]! < rank[$1.level]! : $0.title < $1.title
        }
    }

    public static func load(from url: URL) -> LibraryCache? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(LibraryCache.self, from: data)
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
