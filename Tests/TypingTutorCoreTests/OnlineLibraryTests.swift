import Foundation
import Testing
@testable import TypingTutorCore

/// Serves canned responses so the client can be tested without a network.
final class StubProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?
    nonisolated(unsafe) static var lastRequest: URLRequest?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lastRequest = request
        let (status, data) = Self.handler?(request) ?? (500, Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: config)
    }
}

@Suite(.serialized) struct OnlineLibraryTests {
    // Shaped like real keys; not real credentials.
    static let anonJWT = "eyJhbGciOiJIUzI1NiJ9." + Data(#"{"role":"anon"}"#.utf8).base64EncodedString() + ".sig"
    static let serviceJWT = "eyJhbGciOiJIUzI1NiJ9." + Data(#"{"role":"service_role"}"#.utf8).base64EncodedString()
        .replacingOccurrences(of: "=", with: "") + ".sig"

    @Test func configNeedsURLAndPublicKey() {
        #expect(LibraryConfig(url: "https://x.supabase.co", key: "sb_publishable_abc") != nil)
        #expect(LibraryConfig(url: "https://x.supabase.co/", key: "sb_publishable_abc")?.url.absoluteString == "https://x.supabase.co")
        #expect(LibraryConfig(url: "", key: "sb_publishable_abc") == nil)
        #expect(LibraryConfig(url: "https://x.supabase.co", key: " ") == nil)
        #expect(LibraryConfig(url: nil, key: nil) == nil)
    }

    @Test func secretKeysAreRefused() {
        #expect(LibraryConfig.isSecret("sb_secret_abc"))
        #expect(LibraryConfig.isSecret(Self.serviceJWT))
        #expect(!LibraryConfig.isSecret(Self.anonJWT))
        #expect(!LibraryConfig.isSecret("sb_publishable_abc"))
        #expect(LibraryConfig(url: "https://x.supabase.co", key: Self.serviceJWT) == nil)
    }

    @Test func plainHTTPOnlyForThisMac() {
        #expect(LibraryConfig(url: "http://127.0.0.1:54321", key: "sb_publishable_abc") != nil)
        #expect(LibraryConfig(url: "http://localhost:54321", key: "sb_publishable_abc") != nil)
        #expect(LibraryConfig(url: "http://example.com", key: "sb_publishable_abc") == nil)
    }

    @Test func configFromInfoPlist() {
        let info: [String: Any] = ["KCLibraryURL": "https://x.supabase.co", "KCLibraryKey": "sb_publishable_abc"]
        #expect(LibraryConfig(info: info)?.key == "sb_publishable_abc")
        #expect(LibraryConfig(info: [:]) == nil)
        #expect(LibraryConfig(info: nil) == nil)
    }

    @Test func requestAsksForPublishedTextsInOneLanguage() throws {
        let config = try #require(LibraryConfig(url: "https://x.supabase.co", key: "sb_publishable_abc"))
        let request = LibraryClient(config: config).request(language: "es")
        let url = try #require(request.url?.absoluteString)
        #expect(url.hasPrefix("https://x.supabase.co/rest/v1/library_texts?"))
        #expect(url.contains("published=eq.true"))
        #expect(url.contains("language=eq.es"))
        #expect(request.value(forHTTPHeaderField: "apikey") == "sb_publishable_abc")
        // New publishable keys must not be sent as a Bearer token.
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        let legacy = try #require(LibraryConfig(url: "https://x.supabase.co", key: Self.anonJWT))
        #expect(LibraryClient(config: legacy).request(language: "en").value(forHTTPHeaderField: "Authorization") == "Bearer \(Self.anonJWT)")
    }

    @Test func fetchDecodesAndValidatesRows() async throws {
        let body = String(repeating: "word ", count: 12)
        let json = """
        [{"slug":"good-one","title":"Good \u{201C}one\u{201D}","level":"beginner","category":"Nature","language":"en","body":"\(body)"},
         {"slug":"bad-level","title":"Bad","level":"expert","category":"Nature","language":"en","body":"\(body)"},
         {"slug":"short","title":"Short","level":"advanced","category":"","language":"en","body":"too short"},
         {"slug":"Bad Slug!","title":"Slug","level":"advanced","category":"","language":"en","body":"\(body)"}]
        """
        StubProtocol.handler = { _ in (200, Data(json.utf8)) }
        let config = try #require(LibraryConfig(url: "https://x.supabase.co", key: "sb_publishable_abc"))
        let rows = try await LibraryClient(config: config, session: StubProtocol.session()).fetch(language: "en")
        #expect(rows.count == 4)
        let texts = rows.compactMap(\.testText)
        #expect(texts.count == 1)
        #expect(texts.first?.id == "online-good-one")
        #expect(texts.first?.title == "Good \"one\"")
        #expect(texts.first?.level == .beginner)
        #expect(texts.first?.isOnline == true)
        #expect(texts.first?.isCustom == false)
    }

    @Test func httpErrorsAreReported() async throws {
        StubProtocol.handler = { _ in (401, Data(#"{"message":"Invalid API key"}"#.utf8)) }
        let config = try #require(LibraryConfig(url: "https://x.supabase.co", key: "sb_publishable_abc"))
        await #expect(throws: LibraryError.http(401)) {
            try await LibraryClient(config: config, session: StubProtocol.session()).fetch(language: "en")
        }
        StubProtocol.handler = { _ in (200, Data("not json".utf8)) }
        await #expect(throws: LibraryError.badResponse) {
            try await LibraryClient(config: config, session: StubProtocol.session()).fetch(language: "en")
        }
    }

    @Test func cacheRoundTripsAndAges() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("kc-library-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let text = LibraryText(slug: "a", title: "A", level: "advanced", category: "X", language: "en",
                               body: String(repeating: "word ", count: 12))
        let cache = LibraryCache(fetchedAt: Date(timeIntervalSince1970: 1_000_000), language: "en", texts: [text])
        try cache.save(to: url)
        #expect(LibraryCache.load(from: url) == cache)
        #expect(cache.isStale(now: Date(timeIntervalSince1970: 1_000_000 + 13 * 3600)))
        #expect(!cache.isStale(now: Date(timeIntervalSince1970: 1_000_000 + 3600)))
        #expect(cache.testTexts.count == 1)
    }

    /// Runs only when TYPING_TUTOR_LIBRARY_TEST_URL and TYPING_TUTOR_LIBRARY_TEST_KEY point at a library
    /// (backend/scripts/app-integration-test.sh sets them for the local Supabase stack).
    @Test func liveLibrary() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let config = LibraryConfig(url: env["TYPING_TUTOR_LIBRARY_TEST_URL"], key: env["TYPING_TUTOR_LIBRARY_TEST_KEY"]) else { return }
        let rows = try await LibraryClient(config: config).fetch(language: "en")
        let texts = rows.compactMap(\.testText)
        #expect(texts.count == rows.count)
        #expect(texts.count >= 10)
        #expect(!texts.contains { $0.id == "online-draft-not-published" })
        let spanish = try await LibraryClient(config: config).fetch(language: "es")
        #expect(spanish.allSatisfy { $0.language == "es" })
    }
}
