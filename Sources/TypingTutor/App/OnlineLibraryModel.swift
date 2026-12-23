import Foundation
import TypingTutorCore
import Observation

/// The online test library as the Typing Test page sees it: cached texts, plus refreshing.
@MainActor
@Observable
final class OnlineLibraryModel {
    enum Status: Equatable {
        /// This build has no library address (no `.env` values at build time).
        case notConfigured
        case idle
        case loading
        case failed(String)
    }

    private(set) var status: Status
    private(set) var cache: LibraryCache?
    @ObservationIgnored private let client: LibraryClient?
    @ObservationIgnored private let cacheURL: URL?

    /// The language of the texts to download: the typing language in Settings.
    var language = "en"

    var texts: [TestText] { cache?.language == language ? cache?.testTexts ?? [] : [] }
    var isConfigured: Bool { client != nil }

    init(config: LibraryConfig? = LibraryConfig(info: Bundle.main.infoDictionary),
         cacheURL: URL? = DataStore.defaultURL(appName: AppInfo.name).deletingLastPathComponent()
             .appendingPathComponent("library-cache.json")) {
        client = config.map { LibraryClient(config: $0) }
        self.cacheURL = cacheURL
        cache = cacheURL.flatMap(LibraryCache.load(from:))
        status = client == nil ? .notConfigured : .idle
    }

    /// Downloads again if the cache is missing, stale or in another language.
    func refreshIfNeeded(enabled: Bool) {
        guard enabled, client != nil, status != .loading else { return }
        if let cache, cache.language == language, !cache.isStale() { return }
        refresh()
    }

    func refresh() {
        guard let client, status != .loading else { return }
        status = .loading
        let language = language
        Task {
            do {
                let rows = try await client.fetch(language: language)
                let fresh = LibraryCache(fetchedAt: Date(), language: language, texts: rows)
                cache = fresh
                if let cacheURL { try? fresh.save(to: cacheURL) }
                status = .idle
            } catch {
                status = .failed(Self.message(for: error))
            }
        }
    }

    private static func message(for error: Error) -> String {
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost: return String(localized: "You're offline.")
            case .timedOut: return String(localized: "The library didn't answer in time.")
            case .cannotFindHost, .cannotConnectToHost: return String(localized: "Couldn't reach the library.")
            default: return String(localized: "Couldn't reach the library.")
            }
        }
        return (error as? LocalizedError)?.errorDescription ?? String(localized: "Couldn't load the library.")
    }
}
