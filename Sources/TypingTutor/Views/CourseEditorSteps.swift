import AppKit
import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// One step in the lesson editor: a summary row, and the step's editor when expanded.
struct StepCard: View {
    @Environment(\.theme) private var theme
    @Binding var step: CustomStep
    let course: CustomCourse
    let lessonIndex: Int
    let stepIndex: Int
    let stepCount: Int
    let done: Bool
    @Binding var expanded: Bool
    var onMove: (Int) -> Void
    var onDuplicate: () -> Void
    var onRemove: () -> Void
    var onPreview: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : step.kind.symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(done ? theme.palette.success : theme.accent)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(stepIndex + 1). \(step.displayTitle)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(theme.palette.textPrimary)
                    Text(verbatim: summary)
                        .font(.system(size: 12))
                        .foregroundStyle(usable ? theme.palette.textSecondary : theme.palette.warning)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                let estimate = TypingTime.roundedMinutes(course.estimatedMinutes(lesson: lessonIndex, step: stepIndex))
                if estimate > 0 {
                    Text("about \(estimate) min")
                        .font(.system(size: 11))
                        .foregroundStyle(theme.palette.textSecondary)
                }
                Group {
                    Button { onMove(-1) } label: { Image(systemName: "chevron.up") }
                        .disabled(stepIndex == 0).help("Move up")
                    Button { onMove(1) } label: { Image(systemName: "chevron.down") }
                        .disabled(stepIndex == stepCount - 1).help("Move down")
                    Button(action: onDuplicate) { Image(systemName: "plus.square.on.square") }.help("Duplicate")
                    Button(action: onRemove) { Image(systemName: "trash") }.help("Remove step")
                    Button(action: onPreview) { Image(systemName: "eye") }
                        .disabled(!usable).help("Preview this step without saving results")
                    Button { expanded.toggle() } label: {
                        Image(systemName: expanded ? "chevron.up.circle.fill" : "pencil")
                    }
                    .help(expanded ? "Done editing" : "Edit")
                }
                .buttonStyle(.borderless)
            }

            if expanded {
                StepEditor(step: $step, course: course, lessonIndex: lessonIndex, stepIndex: stepIndex)
            }
        }
        .padding(12)
        .background(expanded ? theme.accent.opacity(0.06) : theme.palette.raised,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var usable: Bool { course.isUsable(lesson: lessonIndex, step: stepIndex) }

    /// One line about the step's content.
    private var summary: String {
        guard usable else {
            return step.kind == .check ? String(localized: "Needs a text, or keys introduced in this lesson or before")
                                       : String(localized: "Nothing to show yet")
        }
        let keys = step.keyCharacters.map(String.init).joined(separator: " ")
        switch step.kind {
        case .instructions:
            let line = step.text.split(separator: "\n").first.map(String.init) ?? ""
            return line.isEmpty ? String(localized: "A picture") : line
        case .keyIntro:
            return step.spaceFirst ? String(localized: "Keys: \(keys) · instructions first") : String(localized: "Keys: \(keys)")
        case .keyDrill:
            return String(localized: "Keys: \(keys) · \(step.groupSize) per group · \(step.repeats) lines each")
        case .textDrill:
            return String(localized: "\(StepEditor.wordCount(step.text)) words")
        case .check:
            let source = CustomLesson.normalised(step.text).isEmpty ? String(localized: "Made from the keys learned so far")
                                                                     : String(localized: "\(StepEditor.wordCount(step.text)) words")
            guard course.isScored(lesson: lessonIndex, step: stepIndex), let goals = course.goals(lesson: lessonIndex) else {
                return source
            }
            return source + " · " + String(localized: "pass at \(Int(goals.speed)) WPM, \(Int(goals.accuracy))%")
        }
    }
}

/// The fields of one step, by kind.
struct StepEditor: View {
    @Environment(\.theme) private var theme
    @Binding var step: CustomStep
    let course: CustomCourse
    let lessonIndex: Int
    let stepIndex: Int
    @Local private var pictureError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Picker("Kind", selection: $step.kind) {
                    ForEach(CustomStep.Kind.allCases) { kind in
                        Label(kind.title, systemImage: kind.symbol).tag(kind)
                    }
                }
                .labelsHidden()
                .frame(width: 190)
                TextField("Step name (optional)", text: $step.title)
                    .textFieldStyle(.roundedBorder)
            }
            switch step.kind {
            case .instructions: instructions
            case .keyIntro: keyIntro
            case .keyDrill: keyDrill
            case .textDrill: textDrill
            case .check: check
            }
        }
    }

    // MARK: Kinds

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 8) {
            editor($step.text, minHeight: 100)
            HStack(alignment: .center, spacing: 12) {
                if let data = step.picture, let image = NSImage(data: data) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 140, maxHeight: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                Button(step.picture == nil ? "Add a picture…" : "Replace picture…") { choosePicture() }
                if step.picture != nil {
                    Button("Remove picture", role: .destructive) { step.picture = nil }
                }
                Spacer()
            }
            if let pictureError {
                Text(pictureError).font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
            note("The learner reads this page, then presses Continue. Pictures are kept in the course, at most 1200 pixels across.")
        }
    }

    private var keyIntro: some View {
        VStack(alignment: .leading, spacing: 8) {
            keysField("Keys to introduce, such as f j")
            Toggle("Press Space after reading the instructions", isOn: $step.spaceFirst)
            if step.spaceFirst {
                editor($step.text, minHeight: 60)
                note("Shown before the keys. The learner reads it, then presses Space.")
            }
            note("The learner presses each key in turn, guided by the on-screen keyboard, then types a short line of them.")
        }
    }

    private var keyDrill: some View {
        VStack(alignment: .leading, spacing: 8) {
            keysField("Keys to drill, such as f j d k")
            // One row when it fits the editor's width, else the third stepper on a line of its own (never cut off).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) {
                    groupSizeStepper
                    repeatsStepper
                    mistakeRepeatsStepper
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 18) {
                        groupSizeStepper
                        repeatsStepper
                    }
                    mistakeRepeatsStepper
                }
            }
            .font(.system(size: 13))
            Toggle("Add words made from the keys learned so far", isOn: $step.addWords)
            let preview = CustomDrill.keyDrill(keys: step.keyCharacters, groupSize: step.groupSize, repeats: step.repeats)
            if !preview.isEmpty {
                let lines = preview.split(separator: "\n").map(String.init)
                Text(verbatim: lines.prefix(6).joined(separator: "\n") + (lines.count > 6 ? "\n…" : ""))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(theme.palette.textPrimary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 8))
                    .textSelection(.enabled)
            }
            note("Each group of keys gets its own line. A group with a mistake is typed again, as many extra lines as set.")
        }
    }

    private var groupSizeStepper: some View {
        Stepper("Keys per group: \(step.groupSize)", value: $step.groupSize, in: 1...4).fixedSize()
    }

    private var repeatsStepper: some View {
        Stepper("Lines per group: \(step.repeats)", value: $step.repeats, in: 1...5).fixedSize()
    }

    private var mistakeRepeatsStepper: some View {
        Stepper("Extra lines after a mistake: \(step.mistakeRepeats)", value: $step.mistakeRepeats, in: 0...5).fixedSize()
    }

    private var textDrill: some View {
        VStack(alignment: .leading, spacing: 8) {
            editor($step.text, minHeight: 120)
            estimate
            note("Line breaks are typed with Return. Curly quotes and long dashes become plain ones.")
        }
    }

    private var check: some View {
        VStack(alignment: .leading, spacing: 8) {
            editor($step.text, minHeight: 90)
            if CustomLesson.normalised(step.text).isEmpty {
                note("Leave it empty to make a check from the keys learned so far.")
            } else {
                estimate
            }
            if course.isScored(lesson: lessonIndex, step: stepIndex), let goals = course.goals(lesson: lessonIndex) {
                Label("To pass: \(Int(goals.speed)) WPM and \(Int(goals.accuracy))% accuracy. The lesson counts as done once it's passed.",
                      systemImage: "checkmark.seal")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.textPrimary)
            } else {
                note("No goals are set, so finishing the check is enough. Set goals in the lesson or in the course details.")
            }
        }
    }

    /// "About 3 min for a typist at 30 WPM", under the text.
    @ViewBuilder private var estimate: some View {
        let minutes = TypingTime.minutes(text: step.text)
        if minutes > 0 {
            Label {
                minutes < 1 ? Text("Under a minute for a typist at 30 WPM")
                            : Text("About \(Int(minutes.rounded())) min for a typist at 30 WPM")
            } icon: {
                Image(systemName: "clock")
            }
                .font(.system(size: 12))
                .foregroundStyle(theme.palette.textSecondary)
        }
    }

    // MARK: Parts

    private func editor(_ text: Binding<String>, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.system(size: 14))
            .frame(minHeight: minHeight, maxHeight: 260)
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.palette.panelStroke))
    }

    private func keysField(_ prompt: LocalizedStringKey) -> some View {
        TextField(prompt, text: $step.keys)
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 14, design: .monospaced))
            .frame(maxWidth: 320)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(theme.palette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let data = PictureImport.pngData(from: url) {
            step.picture = data
            pictureError = nil
        } else {
            pictureError = String(localized: "Couldn't use that picture. Try a PNG or JPEG file.")
        }
    }

    static func wordCount(_ text: String) -> Int {
        CustomLesson.normalised(text).split(whereSeparator: \.isWhitespace).count
    }
}

/// Pictures for instruction pages: PNG data at most `maxPixels` on the longer side and about `maxBytes`, scaled down
/// further until it fits.
enum PictureImport {
    static func pngData(from url: URL, maxPixels: CGFloat = 1200, maxBytes: Int = 1_000_000) -> Data? {
        guard let image = NSImage(contentsOf: url),
              let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              source.width > 0, source.height > 0 else { return nil }
        let longest = CGFloat(max(source.width, source.height))
        var side = min(maxPixels, longest)
        for _ in 0..<8 {
            let scale = side / longest
            let width = max(1, Int((CGFloat(source.width) * scale).rounded()))
            let height = max(1, Int((CGFloat(source.height) * scale).rounded()))
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            context.interpolationQuality = .high
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let scaled = context.makeImage() else { return nil }
            if let data = NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:]), data.count <= maxBytes {
                return data
            }
            side *= 0.75
        }
        return nil
    }
}
