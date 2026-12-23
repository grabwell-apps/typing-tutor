import AppKit
import TypingTutorCore
import SwiftUI

/// The text to type: typed characters in full colour, mistakes marked, the next character
/// highlighted, and the rest dimmed. Shows a window of lines around the cursor.
struct TypingTextView: View {
    @Environment(\.theme) private var theme
    let session: TypingSession
    var fontSize: Double
    var visibleLines = 5
    @Local private var width: CGFloat = 0

    /// The font size that lets the longest line fit the available width (never above the setting).
    /// Every line uses the same size, so a narrow window shrinks the text instead of widening the layout.
    private var fittedSize: Double {
        let longest = session.lineColumns.max() ?? 1
        guard width > 0, longest > 0 else { return fontSize }
        // Measured advance of the monospaced font, plus one spare column and a few points of padding so a
        // centred line never overflows (an overflowing line is clipped on both sides, losing its first letter).
        let usable = max(0, Double(width) - 12)
        return max(11, min(fontSize, usable / ((Double(longest) + 1) * Self.advancePerPoint)))
    }

    /// Width of one monospaced column per point of font size (about 0.6).
    private static let advancePerPoint: Double = {
        let font = NSFont.monospacedSystemFont(ofSize: 100, weight: .regular)
        let width = ("M" as NSString).size(withAttributes: [.font: font]).width
        return width > 0 ? Double(width) / 100 : 0.62
    }()

    var body: some View {
        // Keys and typed text keep their physical left-to-right order in right-to-left languages.
        content.environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder private var content: some View {
        let fontSize = fittedSize
        let current = session.lineIndex(containing: session.position)
        let first = max(0, min(current - 1, session.lines.count - visibleLines))
        let last = min(session.lines.count, first + visibleLines)
        VStack(alignment: .center, spacing: fontSize * 0.55) {
            if session.segments.contains(where: \.hasReading) { reading(fontSize: fontSize) }
            ForEach(first..<last, id: \.self) { i in
                Text(attributed(line: session.lines[i]))
                    .font(.system(size: fontSize, weight: .regular, design: .monospaced))
                    .opacity(i < current ? 0.55 : 1)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        // Both bounds set: take exactly the offered width, so a long line can never widen the layout.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .center)
        .clipped()
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { width = geo.size.width }
                .onChange(of: geo.size.width) { _, w in width = w }
        })
        .animation(.easeOut(duration: 0.15), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Text to type")
        .accessibilityValue(session.displayText(from: session.position, segments: 40))
    }

    /// The keys of the word being typed, for languages typed through a reading (pinyin under 今天, romaji
    /// under かな, jamo under 한): typed keys in the "correct" colour, the rest plain. Keeps its height when empty.
    private func reading(fontSize: Double) -> some View {
        let p = theme.palette
        var text = AttributedString(" ")
        if let reading = session.currentReading {
            let keys = Array(reading.keys)
            var done = AttributedString(String(keys[..<reading.typed]))
            done.foregroundColor = p.correct
            var rest = AttributedString(String(keys[reading.typed...]))
            rest.foregroundColor = theme.accent
            text = done + rest
        }
        return Text(text)
            .font(.system(size: fontSize * 0.7, weight: .medium, design: .monospaced))
            .accessibilityHidden(true)
    }

    private func attributed(line: Range<Int>) -> AttributedString {
        let p = theme.palette
        var out = AttributedString()
        for index in session.segments(onLine: line) {
            let segment = session.segments[index]
            let units = session.unitRange(ofSegment: index)
            let isNewline = segment.display == "\n"
            let isSpace = segment.display == " "
            var shown = isNewline ? "⏎" : segment.display
            var piece: AttributedString
            if units.upperBound <= session.position {
                // Typed: correct only if every key of it was.
                if units.allSatisfy({ session.isCorrect(at: $0) == true }) {
                    piece = AttributedString(shown)
                    piece.foregroundColor = p.correct
                } else {
                    if isSpace { shown = "·" }
                    piece = AttributedString(shown)
                    piece.foregroundColor = p.error
                    piece.backgroundColor = p.errorBackground
                    piece.underlineStyle = .single
                }
            } else if units.contains(session.position) {
                if isSpace { shown = "␣" }
                piece = AttributedString(shown)
                piece.foregroundColor = .white
                piece.backgroundColor = theme.accent
            } else {
                piece = AttributedString(shown)
                piece.foregroundColor = isNewline ? p.untyped.opacity(0.7) : p.untyped
            }
            out.append(piece)
        }
        return out
    }
}
