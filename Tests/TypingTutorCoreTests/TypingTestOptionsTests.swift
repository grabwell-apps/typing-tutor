import Foundation
import Testing
@testable import TypingTutorCore

struct TypingTestOptionsTests {
    @Test func numberTestsAreMostlyFigures() {
        for language in TypingLanguage.allCases {
            let tests = NumberTests.texts(for: language)
            #expect(tests.count == 3)
            #expect(Set(tests.map(\.id)).count == 3)
            #expect(language.testTexts.contains { $0.id == tests[0].id })
            for test in tests {
                #expect(test.body.filter(\.isNumber).count >= 40, "\(test.id)")
                #expect(test.category == NumberTests.category)
            }
            // The column is one figure per line, each typeable on the number pad.
            let column = tests[2].body.split(separator: "\n")
            #expect(column.count >= 25)
            #expect(column.allSatisfy { $0.allSatisfy { $0.isNumber || ".,٫٬".contains($0) } })
        }
        #expect(NumberTests.texts(for: .english)[2].body.contains("15.75"))
        #expect(NumberTests.texts(for: .spanish)[2].body.contains("15,75"))
        let us = KeyboardLayoutMap.usQWERTY
        #expect(NumberTests.texts(for: .english).allSatisfy { $0.body.allSatisfy { $0 == "\n" || us.location(of: $0) != nil } })
    }

    @Test func ownTextsRoundTripWithoutDuplicates() throws {
        let texts = [CustomText(title: "Memo", body: "Please file the memo by Friday."),
                     CustomText(title: "Note", body: "Back at 3.")]
        let data = try OwnTextsFile.export(texts)
        let fresh = try OwnTextsFile.importTexts(data)
        #expect(fresh.map(\.title) == ["Memo", "Note"])
        #expect(fresh[0].id != texts[0].id)
        // Texts the user already has are left out.
        let again = try OwnTextsFile.importTexts(data, existing: texts)
        #expect(again.isEmpty)
        #expect(throws: OwnTextsFile.ImportError.notTexts) { try OwnTextsFile.importTexts(Data("hello".utf8)) }
        #expect(throws: OwnTextsFile.ImportError.notTexts) {
            try OwnTextsFile.importTexts(try CustomCourseFile.export(CustomCourse(title: "x")))
        }
    }
}
