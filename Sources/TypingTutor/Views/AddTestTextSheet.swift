import AppKit
import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// Adds or edits a typing-test text: paste it, or import a file (plain text, Word, RTF, OpenDocument or HTML).
/// The text can carry its own test settings: author, time limit, pass mark and so on.
/// A fixed-size sheet, like a fixed dialog: every setting is always shown, and only the text box scrolls.
struct AddTestTextSheet: View {
    static let size = CGSize(width: 620, height: 680)

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    /// The text being edited, or nil to add a new one.
    let editing: CustomText?
    var onSave: (CustomText) -> Void

    @Local private var title: String
    @Local private var body_: String
    @Local private var author: String
    @Local private var importError: String?

    @Local private var usesSettings: Bool
    @Local private var noTimeLimit: Bool
    @Local private var minutes: Int
    @Local private var lockTime: Bool
    @Local private var loop: Bool
    @Local private var hideResults: Bool
    @Local private var preventBackspace: Bool
    @Local private var passMarkOn: Bool
    @Local private var passSpeed: Double
    @Local private var passAccuracy: Double
    @Local private var passGross: Bool

    init(editing: CustomText? = nil, onSave: @escaping (CustomText) -> Void) {
        self.editing = editing
        self.onSave = onSave
        let own = editing?.settings
        let start = own ?? CustomTestSettings()
        _title = Local(wrappedValue: editing?.title ?? "")
        _body_ = Local(wrappedValue: editing?.body ?? "")
        _author = Local(wrappedValue: editing?.author ?? "")
        _importError = Local(wrappedValue: nil)
        _usesSettings = Local(wrappedValue: own != nil)
        _noTimeLimit = Local(wrappedValue: own != nil && start.minutes == nil)
        _minutes = Local(wrappedValue: start.minutes ?? 2)
        _lockTime = Local(wrappedValue: start.lockTime)
        _loop = Local(wrappedValue: start.loop)
        _hideResults = Local(wrappedValue: start.hideResults)
        _preventBackspace = Local(wrappedValue: start.preventBackspace)
        _passMarkOn = Local(wrappedValue: start.passMark != nil)
        _passSpeed = Local(wrappedValue: start.passMark?.speed ?? 30)
        _passAccuracy = Local(wrappedValue: start.passMark?.accuracy ?? 94)
        _passGross = Local(wrappedValue: start.passMark?.gross ?? false)
    }

    private var cleaned: String { CustomText.clean(body_) }
    private var wordCount: Int { cleaned.split(separator: " ").count }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(editing == nil ? "Add a test text" : "Edit test text")
                .font(.system(size: 18, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)
                .frame(width: 360)
            TextEditor(text: $body_)
                .font(.system(size: 14))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.palette.panelStroke))
                // Takes the height the fixed sheet leaves (about 160) and scrolls inside.
                .frame(minHeight: 120, maxHeight: .infinity)
                .layoutPriority(1)
                .overlay(alignment: .topLeading) {
                    if body_.isEmpty {
                        Text("Paste text here, or import a file: plain text, Word, RTF, OpenDocument or a web page.")
                            .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                            .padding(14).allowsHitTesting(false)
                    }
                }
            HStack {
                Button("Import a file…", action: importFile)
                    .buttonStyle(AccentButtonStyle(prominent: false))
                    .help("Plain text, Word (.docx, .doc), RTF, OpenDocument (.odt) or web page (.html) files")
                if let importError {
                    Text(importError).font(.system(size: 12)).foregroundStyle(theme.palette.error)
                        .lineLimit(2)
                } else {
                    Text(wordCount == 0 ? "Curly quotes and dashes are straightened; line breaks become spaces."
                                        : "\(wordCount) words")
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        .lineLimit(2)
                }
                Spacer()
            }

            settingsSection

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(AccentButtonStyle(prominent: false))
                Button(editing == nil ? "Add text" : "Save", action: save)
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(wordCount < 10)
                    .help(wordCount < 10 ? "Add at least 10 words" : "")
            }
        }
        .padding(24)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(theme.palette.panel)
    }

    // MARK: - Test settings

    /// Always shown, so the settings are never hidden behind a toggle.
    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("Test settings").font(.system(size: 13, weight: .semibold))
                Text("Optional").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            .foregroundStyle(theme.palette.textPrimary)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            settingsFields
        }
    }

    private var settingsFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Author (optional)", text: $author)
                .textFieldStyle(.roundedBorder)
                .frame(width: 360)
            Toggle("Give this test its own settings", isOn: $usesSettings)
                .help("When this text is chosen, the Typing Test page uses these settings.")

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 20) {
                    Toggle("No time limit", isOn: $noTimeLimit)
                        .help("The test runs until the whole text is typed.")
                    Stepper("Time limit: \(minutes) min", value: $minutes, in: CustomTestSettings.minuteRange)
                        .disabled(noTimeLimit)
                        .opacity(noTimeLimit ? 0.5 : 1)
                }
                HStack(spacing: 20) {
                    Toggle("Lock time", isOn: $lockTime)
                        .help("Learners can't choose a different time for this text.")
                    Toggle("Loop text", isOn: $loop)
                        .disabled(noTimeLimit)
                        .help("If the text ends before the time is up, it starts again.")
                }
                HStack(spacing: 20) {
                    Toggle("Don't show results", isOn: $hideResults)
                    Toggle("Turn off Backspace", isOn: $preventBackspace)
                }
                Toggle("Pass mark", isOn: $passMarkOn)
                // Always there, dimmed while the pass mark is off, so the sheet keeps one size.
                HStack(spacing: 16) {
                    Stepper("\(settings.formatSpeed(passSpeed)) \(settings.speedUnit.label)",
                            value: $passSpeed, in: 5...200, step: 1)
                    Picker("Speed", selection: $passGross) {
                        Text("Net speed").tag(false)
                        Text("Gross speed").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .help("Net speed counts only correct characters; gross speed counts every key pressed.")
                    Stepper("\(Int(passAccuracy))% accuracy", value: $passAccuracy, in: 50...100, step: 1)
                }
                .padding(.leading, 20)
                .disabled(!passMarkOn)
                .opacity(passMarkOn ? 1 : 0.5)
            }
            .disabled(!usesSettings)
            .opacity(usesSettings ? 1 : 0.5)
        }
        .toggleStyle(.switch)
        .font(.system(size: 13))
        .foregroundStyle(theme.palette.textPrimary)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var chosenSettings: CustomTestSettings {
        CustomTestSettings(minutes: noTimeLimit ? nil : minutes, lockTime: lockTime, loop: loop && !noTimeLimit,
                           hideResults: hideResults, preventBackspace: preventBackspace,
                           passMark: passMarkOn ? .init(speed: passSpeed, accuracy: passAccuracy, gross: passGross) : nil)
    }

    // MARK: - Actions

    private func save() {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let by = CustomText.clean(author, maxLength: 80)
        var text = editing ?? CustomText(title: "", body: "")
        text.title = name.isEmpty ? String(localized: "My text") : name
        text.body = cleaned
        text.author = by.isEmpty ? nil : by
        text.settings = usesSettings ? chosenSettings : nil
        onSave(text)
        dismiss()
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = TestTextDocument.contentTypes
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        importError = nil
        do {
            body_ = try TestTextDocument.read(url)
            if title.isEmpty { title = url.deletingPathExtension().lastPathComponent }
        } catch TestTextDocument.ReadError.empty {
            importError = String(localized: "That file has no text to type.")
        } catch {
            importError = String(localized: "Couldn't read that file as text.")
        }
    }
}
