import Foundation
import Testing
@testable import TypingTutorCore

/// Each user's own theme and accent colour (feature 45) and unique names when adding users (feature 46).
@Suite struct ProfileLookTests {
    private func tempFolder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("kc-look-\(UUID().uuidString)")
    }

    @Test func oldProfileWithoutLookDecodes() throws {
        let old = #"{"created":"2026-12-01T10:00:00Z","id":"default","name":"Ana"}"#
        let profile = try JSONDecoder.iso.decode(Profile.self, from: Data(old.utf8))
        #expect(profile.name == "Ana")
        #expect(profile.theme == nil)
        #expect(profile.accent == nil)
    }

    @Test func oldProfilesFileStillLoads() throws {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"{"currentID":"b","profiles":[{"created":"2026-12-01T10:00:00Z","id":"default","name":"Ana"},{"created":"2026-12-02T10:00:00Z","id":"b","name":"Ben","passwordHash":"x","passwordSalt":"y"}]}"#
        try old.write(to: folder.appendingPathComponent("profiles.json"), atomically: true, encoding: .utf8)
        let dir = ProfileDirectory(folder: folder, defaultName: "ignored")
        #expect(dir.profiles.map(\.name) == ["Ana", "Ben"])
        #expect(dir.current.id == "b")
        #expect(dir.current.hasPassword)
        #expect(dir.profiles.allSatisfy { $0.theme == nil && $0.accent == nil })
    }

    @Test func lookRoundTrips() throws {
        let profile = Profile(id: "p", name: "Cleo", created: Date(timeIntervalSince1970: 1_800_000_000),
                              theme: "midnight", accent: "teal")
        let data = try JSONEncoder.iso.encode(profile)
        let decoded = try JSONDecoder.iso.decode(Profile.self, from: data)
        #expect(decoded == profile)
        #expect(decoded.theme == "midnight")
        #expect(decoded.accent == "teal")
    }

    @Test func noLookWritesNoKeys() throws {
        let data = try JSONEncoder.iso.encode(Profile(id: "p", name: "Dev"))
        let raw = try #require(String(data: data, encoding: .utf8))
        #expect(!raw.contains("\"theme\""))
        #expect(!raw.contains("\"accent\""))
    }

    @Test func addWithLookAndChangeItSaves() {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let dir = ProfileDirectory(folder: folder, defaultName: "Ana")
        let ben = dir.add(name: "Ben", theme: "midnight", accent: "orange")
        let plain = dir.add(name: "Cleo")
        #expect(plain.theme == nil && plain.accent == nil)

        dir.setTheme("paper", for: Profile.defaultID)
        dir.setAccent("green", for: Profile.defaultID)

        let reloaded = ProfileDirectory(folder: folder, defaultName: "ignored")
        let reBen = reloaded.profiles.first { $0.id == ben.id }
        #expect(reBen?.theme == "midnight")
        #expect(reBen?.accent == "orange")
        #expect(reloaded.current.theme == "paper")
        #expect(reloaded.current.accent == "green")
        #expect(reloaded.profiles.first { $0.id == plain.id }?.theme == nil)

        reloaded.setTheme(nil, for: Profile.defaultID)
        reloaded.setAccent(nil, for: Profile.defaultID)
        #expect(reloaded.current.theme == nil)
        #expect(reloaded.current.accent == nil)
    }

    @Test func namesAreUnique() {
        let dir = ProfileDirectory(folder: nil, defaultName: "Ana")
        let ben = dir.add(name: "Ben")
        #expect(dir.isNameTaken("Ben"))
        #expect(dir.isNameTaken("  ben "))
        #expect(!dir.isNameTaken("Bena"))
        #expect(!dir.isNameTaken("   "))
        #expect(!dir.isNameTaken("Ben", except: ben.id)) // renaming Ben to Ben is fine
    }
}
