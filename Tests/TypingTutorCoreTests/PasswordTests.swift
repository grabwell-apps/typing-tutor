import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct PasswordTests {
    @Test func setVerifyAndRemove() {
        let dir = ProfileDirectory(folder: nil, defaultName: "Ana")
        let id = dir.current.id
        #expect(dir.verify("anything", for: id))          // no password: always open
        dir.setPassword("tiger", for: id)
        #expect(dir.current.hasPassword)
        #expect(dir.verify("tiger", for: id))
        #expect(!dir.verify("Tiger", for: id))
        #expect(!dir.verify("", for: id))
        dir.setPassword(nil, for: id)
        #expect(!dir.current.hasPassword)
        #expect(dir.verify("x", for: id))
    }

    @Test func onlyAHashIsStored() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("kc-pw-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let dir = ProfileDirectory(folder: folder, defaultName: "Ana")
        let other = dir.add(name: "Ben")
        dir.setPassword("secret-tiger", for: other.id)
        let raw = try String(contentsOf: folder.appendingPathComponent("profiles.json"), encoding: .utf8)
        #expect(!raw.contains("secret-tiger"))
        let reloaded = ProfileDirectory(folder: folder, defaultName: "x")
        #expect(reloaded.verify("secret-tiger", for: other.id))
        #expect(!reloaded.verify("secret", for: other.id))
    }

    @Test func saltsDiffer() {
        let a = PasswordHasher.makeSalt(), b = PasswordHasher.makeSalt()
        #expect(a != b)
        #expect(PasswordHasher.hash("pw", salt: a) != PasswordHasher.hash("pw", salt: b))
        #expect(PasswordHasher.hash("pw", salt: a) == PasswordHasher.hash("pw", salt: a))
        // Composed and decomposed accents are the same password.
        #expect(PasswordHasher.hash("caf\u{E9}", salt: a) == PasswordHasher.hash("cafe\u{301}", salt: a))
    }

    @Test func olderProfileFilesStillLoad() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("kc-pw-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = #"{"currentID":"default","profiles":[{"created":"2026-12-01T10:00:00Z","id":"default","name":"Ana"}]}"#
        try old.write(to: folder.appendingPathComponent("profiles.json"), atomically: true, encoding: .utf8)
        let dir = ProfileDirectory(folder: folder, defaultName: "x")
        #expect(dir.current.name == "Ana")
        #expect(!dir.current.hasPassword)
    }
}
