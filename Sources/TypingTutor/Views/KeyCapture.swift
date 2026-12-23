import AppKit
import TypingTutorCore
import SwiftUI

/// Invisible view that takes keyboard focus and turns key presses into typing events.
/// Uses AppKit's text input path, so the user's keyboard layout and dead keys apply.
struct KeyCapture: NSViewRepresentable {
    @Environment(AppModel.self) private var model
    var onEvent: (InputEvent) -> Void
    var onKeyDown: (UInt16) -> Void = { _ in }
    var onEscape: () -> Void = {}
    /// Tab, which never types (the Speed Test uses it for a new test).
    var onTab: () -> Void = {}
    /// True while an accent key waits for its second key.
    var onComposing: (Bool) -> Void = { _ in }

    func makeNSView(context: Context) -> CaptureView {
        let view = CaptureView()
        update(view)
        return view
    }

    func updateNSView(_ view: CaptureView, context: Context) {
        update(view)
        if view.window?.firstResponder !== view {
            DispatchQueue.main.async { view.window?.makeFirstResponder(view) }
        }
    }

    private func update(_ view: CaptureView) {
        view.onEvent = onEvent
        view.onKeyDown = onKeyDown
        view.onEscape = onEscape
        view.onTab = onTab
        view.onComposing = onComposing
        view.directKeys = model.typingConverter.isDirect ? nil : model.layout
    }

    /// A minimal text-input client: macOS composes dead-key sequences (Option-e then e = é, or the
    /// accent keys on many European layouts) and hands us the finished character.
    final class CaptureView: NSView, NSTextInputClient {
        private var marked = NSAttributedString() {
            didSet { if (marked.length > 0) != (oldValue.length > 0) { onComposing(marked.length > 0) } }
        }
        var onComposing: (Bool) -> Void = { _ in }
        var onEvent: (InputEvent) -> Void = { _ in }
        var onKeyDown: (UInt16) -> Void = { _ in }
        var onEscape: () -> Void = {}
        var onTab: () -> Void = {}
        /// For languages typed through a scheme (Korean 2-Set, pinyin, romaji, Telex): read each key from this
        /// layout instead of the input method, so the learner gets feedback on every key and no candidate window.
        var directKeys: KeyboardLayoutMap?

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.window?.makeFirstResponder(self)
            }
        }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
        }

        override func keyDown(with event: NSEvent) {
            if event.keyCode == 53 { onEscape(); return }
            if event.keyCode == 48, !event.modifierFlags.contains(.command) { onTab(); return }
            if event.modifierFlags.contains(.command) { super.keyDown(with: event); return }
            onKeyDown(event.keyCode)
            if let layout = directKeys {
                switch event.keyCode {
                case 36, 76: onEvent(.character("\n"))
                case 51: onEvent(.backspace)
                case 48: break
                case 49: onEvent(.character(" "))
                default:
                    if !event.modifierFlags.contains(.option),
                       let c = layout.character(code: event.keyCode, shifted: event.modifierFlags.contains(.shift)) {
                        onEvent(.character(c))
                    } else if let typed = event.characters, !typed.isEmpty, typed.unicodeScalars.allSatisfy({ $0.value >= 32 }) {
                        for c in typed { onEvent(.character(c)) }
                    }
                }
                return
            }
            interpretKeyEvents([event])
        }

        override func insertText(_ insertString: Any) {
            insertText(insertString, replacementRange: NSRange(location: NSNotFound, length: 0))
        }

        // MARK: NSTextInputClient

        func insertText(_ string: Any, replacementRange: NSRange) {
            marked = NSAttributedString()
            let text = (string as? String) ?? (string as? NSAttributedString)?.string ?? ""
            for ch in text { onEvent(.character(ch)) }
        }

        func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
            if let s = string as? NSAttributedString { marked = s } else { marked = NSAttributedString(string: (string as? String) ?? "") }
        }

        func unmarkText() { marked = NSAttributedString() }
        func selectedRange() -> NSRange { NSRange(location: marked.length, length: 0) }
        func markedRange() -> NSRange {
            marked.length > 0 ? NSRange(location: 0, length: marked.length) : NSRange(location: NSNotFound, length: 0)
        }
        func hasMarkedText() -> Bool { marked.length > 0 }
        func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? { nil }
        func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
        func characterIndex(for point: NSPoint) -> Int { 0 }
        func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
            guard let window else { return .zero }
            return window.convertToScreen(convert(bounds, to: nil))
        }

        override func deleteBackward(_ sender: Any?) { onEvent(.backspace) }
        override func insertNewline(_ sender: Any?) { onEvent(.character("\n")) }
        override func insertTab(_ sender: Any?) {}
        /// AppKit routes Return, Backspace etc. through here. Run the ones we implement
        /// (insertNewline, deleteBackward…) and silently drop the rest instead of beeping.
        override func doCommand(by selector: Selector) {
            if responds(to: selector) { perform(selector, with: nil) }
        }
    }
}
