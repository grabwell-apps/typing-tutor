import Foundation
import TypingTutorCore

extension AppModel {
    /// A typing test run with explicit settings: a custom text's own, or the choices on the Typing Test page.
    /// With no time limit the test runs until the whole text is typed. With `loop` and a time limit the text
    /// repeats, so it can't run out before the time is up. A pass mark may measure gross or net speed.
    func startTest(_ text: TestText, settings: CustomTestSettings, startingTest: Bool = false) {
        let settings = settings.validated
        begin {
            var notes: [String] = []
            if startingTest { notes.append(String(localized: "Starting test")) }
            if let minutes = settings.minutes {
                notes.append(String(localized: "\(minutes) min"))
            } else {
                notes.append(String(localized: "No time limit"))
            }
            notes.append(text.level.title)
            if settings.loops { notes.append(String(localized: "Text repeats")) }
            if settings.preventBackspace { notes.append(String(localized: "Backspace off")) }
            if settings.passMark != nil { notes.append(String(localized: "With a pass mark")) }
            let body = CustomTestSettings.sessionText(text.body, minutes: settings.minutes, loop: settings.loop)
            let session = TypingSession(text: body, wrapWidth: 48, allowBackspace: !settings.preventBackspace,
                                        timeLimit: settings.timeLimit)
            let context = RunContext(kind: .test, title: TestTitle.make(text.title), subtitle: notes.joined(separator: " · "),
                                     session: session,
                                     requiredAccuracy: settings.passMark?.accuracy, requiredSpeed: settings.passMark?.speed)
            context.hidesResults = settings.hideResults
            context.isStartingTest = startingTest
            // Needs `var passMarkUsesGrossSpeed = false` on RunContext (see AppModel.swift).
            context.passMarkUsesGrossSpeed = settings.passMark?.gross ?? false
            return context
        }
    }
}
