import Foundation
import Testing
@testable import TypingTutorCore

@Suite struct CustomTestSettingsTests {
    private var iso: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    @Test func oldCustomTextStillDecodes() throws {
        let json = """
        {"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "title": "Old", "body": "Typed long ago.", "added": "2025-03-01T10:00:00Z"}
        """
        let text = try iso.decode(CustomText.self, from: Data(json.utf8))
        #expect(text.title == "Old")
        #expect(text.author == nil)
        #expect(text.settings == nil)
        #expect(TestText(custom: text).settings == nil)

        // A whole old progress file loads with its texts.
        let progress = """
        {"customTexts": [\(json)], "practiceSeconds": 12}
        """
        let data = try iso.decode(UserData.self, from: Data(progress.utf8))
        #expect(data.customTexts.map(\.title) == ["Old"])
    }

    @Test func unreadableSettingsAreDroppedNotFatal() throws {
        let json = """
        {"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "title": "Odd", "body": "Some words.", "added": "2025-03-01T10:00:00Z",
         "settings": "not an object", "author": 42}
        """
        let text = try iso.decode(CustomText.self, from: Data(json.utf8))
        #expect(text.title == "Odd")
        #expect(text.settings == nil)
        #expect(text.author == nil)
    }

    @Test func settingsRoundTripThroughProgressFile() throws {
        let settings = CustomTestSettings(minutes: 7, lockTime: true, loop: true, hideResults: true, preventBackspace: true,
                                          passMark: .init(speed: 35, accuracy: 92, gross: true))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = dir.appendingPathComponent("progress.json")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = DataStore(fileURL: url)
        store.addCustomText(CustomText(title: "Mine", body: "Hello there, this is mine.", author: "Sam", settings: settings))
        store.addCustomText(CustomText(title: "Free", body: "No limit here.", settings: CustomTestSettings(minutes: nil)))
        let reloaded = DataStore(fileURL: url)
        #expect(reloaded.data.customTexts[0].settings == settings)
        #expect(reloaded.data.customTexts[0].author == "Sam")
        #expect(reloaded.data.customTexts[1].settings?.minutes == nil)
        #expect(reloaded.data.customTexts[1].settings?.timeLimit == nil)

        var edited = reloaded.data.customTexts[0]
        edited.title = "Renamed"
        edited.settings = nil
        reloaded.updateCustomText(edited)
        let again = DataStore(fileURL: url)
        #expect(again.data.customTexts[0].title == "Renamed")
        #expect(again.data.customTexts[0].settings == nil)
        #expect(again.data.customTexts[0].id == edited.id)
    }

    @Test func settingsAreBroughtIntoRange() {
        let wild = CustomTestSettings(minutes: 500, passMark: .init(speed: 9000, accuracy: -4))
        #expect(wild.validated.minutes == 60)
        #expect(wild.validated.passMark?.speed == 300)
        #expect(wild.validated.passMark?.accuracy == 0)
        #expect(CustomTestSettings(minutes: 0).validated.minutes == 1)
        #expect(CustomTestSettings(minutes: nil, loop: true).loops == false)
        #expect(CustomTestSettings(minutes: 3, loop: true).loops)
    }

    @Test func oldExportFormatStillImports() throws {
        let v1 = """
        {"format": "keycoach-texts", "version": 1, "texts": [
          {"title": "Memo", "body": "Please file the memo by Friday."},
          {"title": "Note", "body": "Back at 3."}
        ]}
        """
        let texts = try TestTextsFile.importTexts(Data(v1.utf8))
        #expect(texts.map(\.title) == ["Memo", "Note"])
        #expect(texts.allSatisfy { $0.settings == nil && $0.author == nil })
        // Files written by the version 1 exporter read the same way.
        let written = try OwnTextsFile.export([CustomText(title: "Memo", body: "Please file the memo by Friday.")])
        #expect(try TestTextsFile.importTexts(written).map(\.body) == ["Please file the memo by Friday."])
    }

    @Test func newExportRoundTrips() throws {
        let settings = CustomTestSettings(minutes: nil, lockTime: true, hideResults: true,
                                          passMark: .init(speed: 40, accuracy: 95, gross: true))
        let texts = [CustomText(title: "Memo", body: "Please file the memo by Friday.", author: "Ana", settings: settings),
                     CustomText(title: "Plain", body: "Nothing special at all.")]
        let data = try TestTextsFile.export(texts)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains("\"version\" : 2"))
        let fresh = try TestTextsFile.importTexts(data)
        #expect(fresh.map(\.title) == ["Memo", "Plain"])
        #expect(fresh[0].author == "Ana")
        #expect(fresh[0].settings == settings)
        #expect(fresh[1].settings == nil)
        #expect(fresh[0].id != texts[0].id)
        #expect(try TestTextsFile.importTexts(data, existing: texts).isEmpty)
        // An older Grabwell Typing Tutor refuses a version 2 file instead of losing its settings silently.
        #expect(throws: OwnTextsFile.ImportError.newerVersion) { try OwnTextsFile.importTexts(data) }
        #expect(throws: TestTextsFile.ImportError.notTexts) { try TestTextsFile.importTexts(Data("hello".utf8)) }
        let future = #"{"format": "keycoach-texts", "version": 3, "texts": []}"#
        #expect(throws: TestTextsFile.ImportError.newerVersion) { try TestTextsFile.importTexts(Data(future.utf8)) }
    }

    @Test func loopedTextOutlastsTheTimeLimit() {
        let body = "The quick brown fox jumps over the lazy dog."
        let looped = CustomTestSettings.sessionText(body, minutes: 2, loop: true)
        // 2 minutes at 150 WPM is 1,500 characters.
        #expect(looped.count >= 1500)
        #expect(looped.hasPrefix(body + " " + body))
        #expect(!looped.contains("  "))
        #expect(looped.components(separatedBy: body).allSatisfy { $0.isEmpty || $0 == " " })
        // No loop, or no time limit: the text as it is.
        #expect(CustomTestSettings.sessionText(body, minutes: 2, loop: false) == body)
        #expect(CustomTestSettings.sessionText(body, minutes: nil, loop: true) == body)
        // A text longer than the time needs still appears at least once, followed by its start.
        let long = String(repeating: "word ", count: 2000).trimmingCharacters(in: .whitespaces)
        #expect(CustomTestSettings.sessionText(long, minutes: 1, loop: true).count > long.count)
        // Texts with line breaks are joined by a line break.
        #expect(CustomTestSettings.sessionText("12\n34", minutes: 1, loop: true).hasPrefix("12\n34\n12\n34"))
    }

    @Test func grossSpeedPassMark() {
        let m = SessionMetrics(duration: 60, grossWPM: 42, netWPM: 33, accuracy: 96, errors: 4, uncorrectedErrors: 2,
                               backspaces: 0, keystrokes: 210, charactersCompleted: 200, rhythmScore: 80, rhythm: .steady)
        // Net is the default, as before.
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 40, evenRhythm: false).missed == [.speed])
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 40, evenRhythm: false, grossSpeed: false).missed == [.speed])
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 40, evenRhythm: false, grossSpeed: true).passed)
        #expect(LessonCheck.evaluate(m, accuracy: 94, speed: 45, evenRhythm: false, grossSpeed: true).missed == [.speed])
    }
}
