import Foundation

/// The app's name and where it keeps its data. Up to version 0.2.0 the app was called KeyCoach; on the first start
/// under the new name its data folder and settings are copied from the old places, which are left as they were.
public enum AppIdentity {
    public static let name = "Grabwell Typing Tutor"
    public static let bundleID = "app.grabwell.typingtutor"
    static let legacyName = "KeyCoach"
    static let legacyBundleID = "app.keycoach.mac"

    /// ~/Library/Application Support/<folder>: progress, profiles, installed language packs, the library cache.
    public static func supportFolder(named folder: String = name) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent(folder, isDirectory: true)
    }

    /// Copies the old data folder to the new place, only when the new one doesn't exist yet. True when it copied.
    @discardableResult
    public static func copyLegacyFolder(from old: URL, to new: URL) -> Bool {
        let files = FileManager.default
        guard !files.fileExists(atPath: new.path), files.fileExists(atPath: old.path) else { return false }
        do {
            try files.createDirectory(at: new.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.copyItem(at: old, to: new)
            return true
        } catch {
            NSLog("\(name): could not copy the data from \(old.lastPathComponent): \(error)")
            return false
        }
    }

    /// The settings to take over: the old app's, when there are some and the new app has none of its own yet.
    public static func legacySettings(old: [String: Any]?, current: [String: Any]?) -> [String: Any]? {
        guard let old, !old.isEmpty, (current ?? [:]).isEmpty else { return nil }
        return old
    }

    /// Takes over KeyCoach's data and settings once. Call before anything reads either.
    public static func adoptLegacyData() {
        copyLegacyFolder(from: supportFolder(named: legacyName), to: supportFolder())
        // Settings only for the real app: a bare build (swift run, tests) has no bundle id of its own.
        guard Bundle.main.bundleIdentifier == bundleID else { return }
        let defaults = UserDefaults.standard
        if let settings = legacySettings(old: defaults.persistentDomain(forName: legacyBundleID),
                                         current: defaults.persistentDomain(forName: bundleID)) {
            defaults.setPersistentDomain(settings, forName: bundleID)
        }
    }
}
