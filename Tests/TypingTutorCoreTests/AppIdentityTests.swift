import Foundation
import Testing
@testable import TypingTutorCore

/// The first start after the rename from KeyCoach takes its data and settings over, without touching the old copies.
/// Only temporary folders and plain dictionaries here: never the real Application Support folder or settings.
struct AppIdentityTests {
    private func temporaryFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("identity-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func copiesTheOldFolderOnceAndKeepsIt() throws {
        let root = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let old = root.appendingPathComponent("KeyCoach")
        let new = root.appendingPathComponent("Grabwell Typing Tutor")
        try FileManager.default.createDirectory(at: old.appendingPathComponent("LanguagePacks"),
                                                withIntermediateDirectories: true)
        try Data("progress".utf8).write(to: old.appendingPathComponent("progress.json"))

        #expect(AppIdentity.copyLegacyFolder(from: old, to: new))
        #expect(try String(contentsOf: new.appendingPathComponent("progress.json"), encoding: .utf8) == "progress")
        #expect(FileManager.default.fileExists(atPath: new.appendingPathComponent("LanguagePacks").path))
        #expect(FileManager.default.fileExists(atPath: old.appendingPathComponent("progress.json").path))

        // Later starts leave the new folder alone, even when the old one changes.
        try Data("newer in the old app".utf8).write(to: old.appendingPathComponent("progress.json"))
        #expect(!AppIdentity.copyLegacyFolder(from: old, to: new))
        #expect(try String(contentsOf: new.appendingPathComponent("progress.json"), encoding: .utf8) == "progress")
    }

    @Test func nothingToCopyForANewUser() throws {
        let root = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: root) }
        let new = root.appendingPathComponent("Grabwell Typing Tutor")
        #expect(!AppIdentity.copyLegacyFolder(from: root.appendingPathComponent("KeyCoach"), to: new))
        #expect(!FileManager.default.fileExists(atPath: new.path))
    }

    @Test func settingsAreTakenOverOnlyIntoEmptySettings() {
        let old: [String: Any] = ["introMusic": false, "AppleLanguages": ["de"]]
        #expect(AppIdentity.legacySettings(old: old, current: nil)?.count == 2)
        #expect(AppIdentity.legacySettings(old: old, current: [:])?.count == 2)
        #expect(AppIdentity.legacySettings(old: old, current: ["introMusic": true]) == nil)
        #expect(AppIdentity.legacySettings(old: nil, current: nil) == nil)
        #expect(AppIdentity.legacySettings(old: [:], current: nil) == nil)
    }

    @Test func dataLivesUnderTheNewName() {
        #expect(AppIdentity.supportFolder().lastPathComponent == "Grabwell Typing Tutor")
        #expect(LanguagePacks.defaultFolder.path.hasSuffix("Grabwell Typing Tutor/LanguagePacks"))
    }
}
