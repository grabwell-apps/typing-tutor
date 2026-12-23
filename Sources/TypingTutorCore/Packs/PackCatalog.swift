import CryptoKit
import Foundation

/// The list of downloadable language packs: `index.json` next to the `.kcpack` files on the pack server.
public struct PackCatalog: Codable, Sendable, Equatable {
    public var format: Int
    public var packs: [Entry]

    public struct Entry: Codable, Sendable, Equatable, Identifiable {
        public var code: String
        public var name: String
        public var englishName: String
        public var version: Int
        /// File name next to `index.json` ("es.kcpack").
        public var file: String
        public var size: Int
        /// Hex SHA-256 of the file; a download that doesn't match is refused.
        public var sha256: String
        public var requires: [String]

        public var id: String { code }

        public init(code: String, name: String, englishName: String, version: Int, file: String, size: Int,
                    sha256: String, requires: [String]) {
            self.code = code
            self.name = name
            self.englishName = englishName
            self.version = version
            self.file = file
            self.size = size
            self.sha256 = sha256
            self.requires = requires
        }

        /// Whether this version of Grabwell Typing Tutor can use the pack.
        public var isSupported: Bool { Set(requires).isSubset(of: LanguagePack.supportedFeatures) }

        /// True when the downloaded bytes are this entry's file.
        public func matches(_ data: Data) -> Bool {
            data.count == size && PackCatalog.sha256(data) == sha256.lowercased()
        }
    }

    public init(format: Int = 1, packs: [Entry]) {
        self.format = format
        self.packs = packs
    }

    /// Catalog entries with a safe file name (no paths), sorted by English name.
    public static func decode(_ data: Data) throws -> PackCatalog {
        var catalog = try JSONDecoder().decode(PackCatalog.self, from: data)
        catalog.packs = catalog.packs
            .filter { $0.file.range(of: "^[A-Za-z0-9-]+\\.kcpack$", options: .regularExpression) != nil && $0.size > 0 }
            .sorted { $0.englishName < $1.englishName }
        return catalog
    }

    public static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public static func entry(for pack: LanguagePack, file data: Data) -> Entry {
        Entry(code: pack.code, name: pack.name, englishName: pack.englishName, version: pack.version,
              file: "\(pack.code).kcpack", size: data.count, sha256: sha256(data), requires: pack.requires)
    }
}

/// Where packs are downloaded from: `KCPacksURL` in Info.plist (from `.env` at build time), or else the online
/// library's public storage bucket `language-packs`.
public enum PackServer {
    public static let infoKey = "KCPacksURL"

    public static func url(info: [String: Any]?) -> URL? {
        if let raw = (info?[infoKey] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            return validated(raw)
        }
        if let library = LibraryConfig(info: info) {
            return library.url.appendingPathComponent("storage/v1/object/public/language-packs")
        }
        return nil
    }

    /// https anywhere, plain http only on this Mac (development).
    static func validated(_ raw: String) -> URL? {
        guard let url = URL(string: raw.hasSuffix("/") ? String(raw.dropLast()) : raw),
              let scheme = url.scheme?.lowercased(), url.host != nil,
              scheme == "https" || (scheme == "http" && LibraryConfig.isLocal(url)) else { return nil }
        return url
    }
}
