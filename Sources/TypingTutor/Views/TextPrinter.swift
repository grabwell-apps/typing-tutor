import AppKit
import TypingTutorCore

/// Prints a test text: title, level and length, then the text.
enum TextPrinter {
    static func print(_ text: TestText) {
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        info.horizontalPagination = .fit
        info.isVerticallyCentered = false
        let width = info.paperSize.width - info.leftMargin - info.rightMargin

        let content = NSMutableAttributedString(string: text.title + "\n",
                                                attributes: [.font: NSFont.boldSystemFont(ofSize: 18)])
        content.append(NSAttributedString(string: String(localized: "\(text.level.title) · \(text.wordCount) words") + "\n\n",
                                          attributes: [.font: NSFont.systemFont(ofSize: 11),
                                                       .foregroundColor: NSColor.darkGray]))
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        content.append(NSAttributedString(string: text.body,
                                          attributes: [.font: NSFont.systemFont(ofSize: 13), .paragraphStyle: paragraph]))

        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        view.textStorage?.setAttributedString(content)
        view.isVerticallyResizable = true
        view.textContainer?.widthTracksTextView = true
        view.sizeToFit()

        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.run()
    }
}
