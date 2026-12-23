import AppKit
import TypingTutorCore
import UniformTypeIdentifiers

/// The lesson plan of one of the user's courses, printed or saved as PDF: the course's title, description, keyboard,
/// language and goals, then each lesson with its time, goals, keys introduced, steps and teacher notes.
/// Laid out as text, so a long course flows over as many pages as it needs.
enum CoursePlanPrinter {
    static func print(_ course: CustomCourse) {
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        let operation = makeOperation(course, info: info)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.run()
    }

    static func savePDF(_ course: CustomCourse) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = String(localized: "\(course.title) lesson plan") + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        info.jobDisposition = .save
        info.dictionary().setObject(url, forKey: NSPrintInfo.AttributeKey.jobSavingURL.rawValue as NSString)
        let operation = makeOperation(course, info: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        if operation.run() { NSWorkspace.shared.open(url) }
    }

    private static func makeOperation(_ course: CustomCourse, info: NSPrintInfo) -> NSPrintOperation {
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isVerticallyCentered = false
        info.orientation = .portrait
        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        view.backgroundColor = .white
        view.textStorage?.setAttributedString(plan(course))
        view.isVerticallyResizable = true
        view.textContainer?.widthTracksTextView = true
        view.sizeToFit()
        return NSPrintOperation(view: view, printInfo: info)
    }

    // MARK: - Content

    private static let ink = NSColor(srgbRed: 0.12, green: 0.16, blue: 0.27, alpha: 1)
    private static let muted = NSColor(srgbRed: 0.36, green: 0.40, blue: 0.52, alpha: 1)

    static func plan(_ course: CustomCourse) -> NSAttributedString {
        let out = NSMutableAttributedString()
        func add(_ text: String, size: CGFloat = 12, weight: NSFont.Weight = .regular, color: NSColor = ink,
                 italic: Bool = false, spacingBefore: CGFloat = 0, indent: CGFloat = 0) {
            var font = NSFont.systemFont(ofSize: size, weight: weight)
            if italic { font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) }
            let paragraph = NSMutableParagraphStyle()
            paragraph.paragraphSpacingBefore = spacingBefore
            paragraph.paragraphSpacing = 2
            paragraph.lineSpacing = 2
            paragraph.firstLineHeadIndent = indent
            paragraph.headIndent = indent
            out.append(NSAttributedString(string: text + "\n",
                                          attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]))
        }

        add(course.title, size: 22, weight: .bold)
        add(String(localized: "Lesson plan · \(course.lessons.count) lessons"), size: 11, color: muted)
        let summary = course.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty { add(summary, size: 12, spacingBefore: 8) }
        add(String(localized: "Keyboard: \(course.keyboard?.name ?? String(localized: "Any keyboard"))"), spacingBefore: 8)
        add(String(localized: "Typing language: \(course.language?.name ?? String(localized: "as set in Settings"))"))
        add(String(localized: "Lesson time: \(course.lessonMinutes) min"))
        add(String(localized: "Goals: \(goalsText(speed: course.targetSpeed, accuracy: course.targetAccuracy))"))

        for (i, lesson) in course.lessons.enumerated() {
            add(String(localized: "Lesson \(i + 1): \(lesson.title)"), size: 15, weight: .semibold, spacingBefore: 18)
            let goals = course.goals(lesson: i)
            let keys = course.lessonKeys(i).map(String.init).joined(separator: " ")
            let minutes = TypingTime.roundedMinutes(course.estimatedMinutes(lesson: i))
            add(String(localized: "Time: \(course.minutes(lesson: i)) min (steps about \(minutes) min) · Goals: \(goalsText(speed: goals?.speed, accuracy: goals?.accuracy))"),
                size: 11, color: muted)
            add(String(localized: "Keys introduced: \(keys.isEmpty ? String(localized: "none") : keys)"), size: 11, color: muted)
            if lesson.steps.isEmpty {
                add(String(localized: "No steps yet."), italic: true, spacingBefore: 4, indent: 14)
            }
            for (j, step) in lesson.steps.enumerated() {
                let estimate = TypingTime.roundedMinutes(course.estimatedMinutes(lesson: i, step: j))
                var line = "\(j + 1). " + step.kind.title
                if step.displayTitle != step.kind.title { line += ": " + step.displayTitle }
                line += " · " + String(localized: "about \(estimate) min")
                if let detail = stepDetail(step, course: course, lesson: i, step: j) { line += " · " + detail }
                add(line, spacingBefore: j == 0 ? 6 : 0, indent: 14)
            }
            let notes = lesson.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !notes.isEmpty {
                add(String(localized: "Teacher notes"), size: 11, weight: .semibold, color: muted, spacingBefore: 6, indent: 14)
                add(notes, size: 11, color: muted, italic: true, indent: 14)
            }
        }
        add(String(localized: "Times are for a typist at 30 WPM."), size: 10, color: muted, spacingBefore: 18)
        return out
    }

    private static func goalsText(speed: Double?, accuracy: Double?) -> String {
        guard let speed, let accuracy else { return String(localized: "none") }
        return String(localized: "\(Int(speed)) WPM, \(Int(accuracy))% accuracy")
    }

    private static func stepDetail(_ step: CustomStep, course: CustomCourse, lesson: Int, step index: Int) -> String? {
        let keys = step.keyCharacters.map(String.init).joined(separator: " ")
        switch step.kind {
        case .instructions:
            return step.picture != nil ? String(localized: "with a picture") : nil
        case .keyIntro:
            return keys.isEmpty ? nil : String(localized: "keys \(keys)")
        case .keyDrill:
            return keys.isEmpty ? nil : String(localized: "keys \(keys), \(step.groupSize) per group, \(step.repeats) lines each")
        case .textDrill:
            return String(localized: "\(StepEditor.wordCount(step.text)) words")
        case .check:
            var parts = [CustomLesson.normalised(step.text).isEmpty ? String(localized: "made from the keys learned so far")
                                                                   : String(localized: "\(StepEditor.wordCount(step.text)) words")]
            if course.isScored(lesson: lesson, step: index) { parts.append(String(localized: "must be passed")) }
            return parts.joined(separator: ", ")
        }
    }
}
