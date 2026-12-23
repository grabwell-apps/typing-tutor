import Foundation
import TypingTutorCore
import Observation

/// Typing-language packs as Settings sees them: the languages built into the app, packs added on this Mac,
/// what the pack server offers (newer versions or other languages), and downloads.
@MainActor
@Observable
final class PackStore {
    enum Status: Equatable {
        case idle
        case loading
        case failed(String)
    }

    /// Every language beyond English, built in or installed, by name.
    private(set) var installed: [LanguagePacks.Summary] = []
    /// What the server offers; empty until loaded.
    private(set) var catalog: [PackCatalog.Entry] = []
    private(set) var catalogStatus: Status = .idle
    /// Codes being downloaded.
    private(set) var downloading: Set<String> = []
    /// The last problem with a download, install or removal, for the Settings page.
    var message: String?

    @ObservationIgnored let server: URL?
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let session: URLSession

    init(server: URL? = PackServer.url(info: Bundle.main.infoDictionary), folder: URL = LanguagePacks.defaultFolder,
         session: URLSession = .shared) {
        self.server = server
        self.folder = folder
        self.session = session
        installed = LanguagePacks.shared.installed
    }

    var isConfigured: Bool { server != nil }

    /// English plus the installed languages, for pickers.
    var languages: [TypingLanguage] { [.english] + installed.map { TypingLanguage(rawValue: $0.code) } }

    /// Packs installed on this Mac on top of the built-in languages.
    var added: [LanguagePacks.Summary] { installed.filter { !$0.builtIn } }

    func installedVersion(_ code: String) -> Int? { installed.first { $0.code == code }?.version }

    /// Entries not installed yet, or newer than the installed copy.
    var offers: [PackCatalog.Entry] {
        catalog.filter { entry in installedVersion(entry.code).map { entry.version > $0 } ?? true }
    }

    func refreshCatalog() {
        guard let server, catalogStatus != .loading else { return }
        catalogStatus = .loading
        Task {
            do {
                let (data, response) = try await session.data(from: server.appendingPathComponent("index.json"))
                try Self.check(response)
                catalog = try PackCatalog.decode(data).packs
                catalogStatus = .idle
            } catch {
                catalogStatus = .failed(Self.describe(error))
            }
        }
    }

    func download(_ entry: PackCatalog.Entry) {
        guard let server, !downloading.contains(entry.code) else { return }
        downloading.insert(entry.code)
        message = nil
        Task {
            defer { downloading.remove(entry.code) }
            do {
                let (data, response) = try await session.data(from: server.appendingPathComponent(entry.file))
                try Self.check(response)
                guard entry.matches(data) else {
                    message = String(localized: "The download of \(entry.name) was incomplete or changed. Try again.")
                    return
                }
                try LanguagePacks.shared.install(data, into: folder)
                installed = LanguagePacks.shared.installed
            } catch {
                message = Self.describe(error)
            }
        }
    }

    /// Installs a `.kcpack` the person chose; returns the language on success.
    @discardableResult
    func install(fileAt url: URL) -> TypingLanguage? {
        message = nil
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            guard data.count < 50_000_000 else { throw LanguagePack.FileError.notAPack }
            let pack = try LanguagePacks.shared.install(data, into: folder)
            installed = LanguagePacks.shared.installed
            return TypingLanguage(rawValue: pack.code)
        } catch {
            message = Self.describe(error)
            return nil
        }
    }

    func remove(_ code: String) {
        do {
            try LanguagePacks.shared.remove(code: code, from: folder)
            installed = LanguagePacks.shared.installed
        } catch {
            message = Self.describe(error)
        }
    }

    private static func check(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(http.statusCode == 404 ? .fileDoesNotExist : .badServerResponse)
        }
    }

    private static func describe(_ error: Error) -> String {
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost: return String(localized: "You're offline.")
            case .fileDoesNotExist: return String(localized: "The pack server doesn't have that file.")
            default: return String(localized: "Couldn't reach the pack server.")
            }
        }
        return (error as? LocalizedError)?.errorDescription ?? String(localized: "Couldn't install the language pack.")
    }
}
