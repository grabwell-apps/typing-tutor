import CommonCrypto
import Foundation
import Security
import Observation

/// One person learning on this Mac. Each profile has its own progress file.
public struct Profile: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var created: Date
    /// Optional password: a salted PBKDF2 hash, never the password itself. A light lock against other people
    /// using the app, not real security (the files are readable by anyone with this Mac account).
    public var passwordHash: String?
    public var passwordSalt: String?
    /// The user's own look: a theme and an accent colour, by the app's raw names ("midnight", "teal").
    /// nil (and any profile saved before users had their own look) uses the app-wide choice.
    public var theme: String?
    public var accent: String?

    public var hasPassword: Bool { passwordHash != nil }

    public init(id: String = UUID().uuidString, name: String, created: Date = Date(),
                theme: String? = nil, accent: String? = nil) {
        self.id = id
        self.name = name
        self.created = created
        self.theme = theme
        self.accent = accent
    }

    /// The first profile keeps the original file name, so data from before profiles existed stays put.
    public static let defaultID = "default"

    public var fileName: String { id == Self.defaultID ? "progress.json" : "progress-\(id).json" }
}

/// The list of profiles and which one is active, stored next to the progress files.
@Observable
public final class ProfileDirectory {
    public private(set) var profiles: [Profile]
    public private(set) var currentID: String
    @ObservationIgnored public let folder: URL?

    private struct Stored: Codable {
        var profiles: [Profile]
        var currentID: String
    }

    /// - Parameters:
    ///   - folder: where profiles.json and the progress files live; nil keeps everything in memory (tests).
    ///   - defaultName: name for the first profile when none exist yet.
    public init(folder: URL?, defaultName: String) {
        self.folder = folder
        if let folder, let raw = try? Data(contentsOf: folder.appendingPathComponent("profiles.json")),
           let stored = try? JSONDecoder.iso.decode(Stored.self, from: raw), !stored.profiles.isEmpty {
            profiles = stored.profiles
            currentID = stored.profiles.contains { $0.id == stored.currentID } ? stored.currentID : stored.profiles[0].id
        } else {
            let name = defaultName.trimmingCharacters(in: .whitespaces)
            profiles = [Profile(id: Profile.defaultID, name: name.isEmpty ? "Typist" : name)]
            currentID = Profile.defaultID
        }
    }

    public var current: Profile { profiles.first { $0.id == currentID } ?? profiles[0] }

    public func progressURL(for profile: Profile) -> URL? {
        folder?.appendingPathComponent(profile.fileName)
    }

    public var currentProgressURL: URL? { progressURL(for: current) }

    /// Adds a user, optionally with their own theme and accent colour.
    @discardableResult
    public func add(name: String, theme: String? = nil, accent: String? = nil) -> Profile {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let profile = Profile(name: trimmed.isEmpty ? "Typist \(profiles.count + 1)" : trimmed, theme: theme, accent: accent)
        profiles.append(profile)
        save()
        return profile
    }

    /// True if another user (not `id`) already has this name, ignoring case and surrounding spaces.
    public func isNameTaken(_ name: String, except id: String? = nil) -> Bool {
        let key = name.trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return false }
        return profiles.contains {
            $0.id != id && $0.name.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(key) == .orderedSame
        }
    }

    // MARK: - Look

    /// Sets (or with nil clears) a user's own theme.
    public func setTheme(_ theme: String?, for id: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }), profiles[i].theme != theme else { return }
        profiles[i].theme = theme
        save()
    }

    /// Sets (or with nil clears) a user's own accent colour.
    public func setAccent(_ accent: String?, for id: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }), profiles[i].accent != accent else { return }
        profiles[i].accent = accent
        save()
    }

    public func select(_ id: String) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        currentID = id
        save()
    }

    public func rename(_ id: String, to name: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[i].name = name
        save()
    }

    /// Removes a profile and its progress file. The active profile and the last profile can't be removed.
    public func remove(_ id: String) {
        guard id != currentID, profiles.count > 1, let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        let profile = profiles.remove(at: i)
        if let url = progressURL(for: profile) { try? FileManager.default.removeItem(at: url) }
        save()
    }

    // MARK: - Passwords

    public static let minimumPasswordLength = 4

    /// Sets, changes or (with nil) removes a user's password.
    public func setPassword(_ password: String?, for id: String) {
        guard let i = profiles.firstIndex(where: { $0.id == id }) else { return }
        if let password, !password.isEmpty {
            let salt = PasswordHasher.makeSalt()
            profiles[i].passwordSalt = salt
            profiles[i].passwordHash = PasswordHasher.hash(password, salt: salt)
        } else {
            profiles[i].passwordSalt = nil
            profiles[i].passwordHash = nil
        }
        save()
    }

    /// True if the user has no password, or `password` matches it.
    public func verify(_ password: String, for id: String) -> Bool {
        guard let profile = profiles.first(where: { $0.id == id }) else { return false }
        guard let hash = profile.passwordHash, let salt = profile.passwordSalt else { return true }
        return PasswordHasher.hash(password, salt: salt) == hash
    }

    public func save() {
        guard let folder else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = try JSONEncoder.iso.encode(Stored(profiles: profiles, currentID: currentID))
            try data.write(to: folder.appendingPathComponent("profiles.json"), options: .atomic)
        } catch {
            NSLog("Grabwell Typing Tutor: could not save profiles: \(error)")
        }
    }
}

extension JSONEncoder {
    static var iso: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
}

extension JSONDecoder {
    static var iso: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

/// PBKDF2-SHA256 for user passwords.
public enum PasswordHasher {
    static let rounds: UInt32 = 120_000

    public static func makeSalt() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
    }

    public static func hash(_ password: String, salt: String) -> String {
        let saltBytes = [UInt8](Data(base64Encoded: salt) ?? Data(salt.utf8))
        let passwordBytes = Array(password.precomposedStringWithCanonicalMapping.utf8)
        var out = [UInt8](repeating: 0, count: 32)
        passwordBytes.withUnsafeBufferPointer { pw in
            pw.withMemoryRebound(to: Int8.self) { pwChars in
                _ = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pwChars.baseAddress, pwChars.count,
                                         saltBytes, saltBytes.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                                         rounds, &out, out.count)
            }
        }
        return Data(out).base64EncodedString()
    }
}
