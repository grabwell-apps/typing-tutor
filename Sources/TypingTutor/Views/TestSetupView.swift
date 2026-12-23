import TypingTutorCore
import SwiftUI

struct TestSetupView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Environment(OnlineLibraryModel.self) private var library

    @Local private var selected: TestText = TestLibrary.texts[0]
    @Local private var minutes = 1
    @Local private var preventBackspace = false
    @Local private var certificateRecord: SessionRecord?
    @Local private var addingText = false
    @AppStorage("testPreviewHidden") private var previewHidden = false
    @AppStorage("testHideResults") private var hideResults = false
    @AppStorage("testPassMark") private var passMarkOn = false
    @AppStorage("testPassSpeed") private var passSpeed = 30.0
    @AppStorage("testPassAccuracy") private var passAccuracy = 94.0
    @AppStorage("testPassGross") private var passGross = false
    @Local private var transferMessage: String?
    @Local private var editingText: CustomText?
    @Local private var showingAllTests = false
    /// The learner's own choices, kept while a text with its own settings is selected and put back after.
    @Local private var ownChoices: Choices?

    private struct Choices {
        var minutes: Int
        var preventBackspace: Bool
        var hideResults: Bool
        var passMarkOn: Bool
        var passSpeed: Double
        var passAccuracy: Double
        var passGross: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PageHeader(title: "Typing Test", subtitle: "Measure your speed and accuracy on a passage of real text.")

            HStack(alignment: .top, spacing: 16) {
                // Left column: the text list (it scrolls inside) with the recent tests under it.
                VStack(spacing: 12) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(builtInTexts) { text in
                                textRow(text)
                            }
                            if library.isConfigured && settings.onlineLibrary { onlineSection }
                            HStack {
                                Text(TestText.customCategory.uppercased())
                                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                                Spacer()
                                Button {
                                    addingText = true
                                } label: {
                                    Label("Add text", systemImage: "plus")
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(theme.accent)
                                Menu {
                                    Button("Export my texts…", action: exportTexts).disabled(store.data.customTexts.isEmpty)
                                    Button("Import texts…", action: importTexts)
                                } label: {
                                    Image(systemName: "ellipsis.circle")
                                }
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                .fixedSize()
                                .help("Share your texts as a file, or add texts from one")
                            }
                            .padding(.horizontal, 10)
                            .padding(.top, 10)
                            if let transferMessage {
                                Text(transferMessage).font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                                    .padding(.horizontal, 10)
                            }
                            if customTexts.isEmpty {
                                Text("Paste or import any text to use it as a test.")
                                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                                    .padding(.horizontal, 10)
                            }
                            ForEach(customTexts) { text in
                                textRow(text)
                            }
                        }
                        .padding(10)
                    }
                    .frame(maxHeight: .infinity)
                    .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))

                    recent
                }
                .frame(width: 330)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(selected.category.uppercased()).font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.accent)
                        Text(selected.title).font(.system(size: 22, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                        if let author = selected.author {
                            Text("By \(author)").font(.system(size: 14)).foregroundStyle(theme.palette.textPrimary)
                        }
                        Text("\(selected.level.title) · \(selected.wordCount) words")
                            .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    }

                    if previewHidden {
                        Text("Preview hidden. The text appears when the test starts.")
                            .font(.system(size: 13)).italic()
                            .foregroundStyle(theme.palette.textSecondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        // At least 4 lines; more as the window grows, up to 12.
                        Text(selected.body)
                            .font(.system(size: 15))
                            .lineSpacing(4)
                            .foregroundStyle(theme.palette.textSecondary)
                            .lineLimit(12)
                            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                            .padding(14)
                            .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .layoutPriority(1)
                    }
                    HStack(spacing: 16) {
                        Button(previewHidden ? "Show preview" : "Hide preview") { previewHidden.toggle() }
                        Button("Print…") { TextPrinter.print(selected) }
                        if selected.isCustom {
                            Button("Edit text…") { beginEditing(selected) }
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.accent)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Duration").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                        Picker("Duration", selection: $minutes) {
                            ForEach(durationOptions, id: \.self) { m in
                                Text(m == 0 ? String(localized: "No limit") : String(localized: "\(m) min")).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(minWidth: 320)
                        .fixedSize()
                        .disabled(isTimeLocked)
                        if isTimeLocked {
                            Text("Time set by the text's author")
                                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        }
                        Toggle("Turn off Backspace", isOn: $preventBackspace)
                            .toggleStyle(.switch)
                            .foregroundStyle(theme.palette.textPrimary)
                            .padding(.top, 4)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .center, spacing: 24) {
                            Toggle("Don't show results", isOn: $hideResults)
                                .toggleStyle(.switch)
                                .help("The result is saved in Statistics but not shown after the test, and speed isn't shown while typing.")
                            Toggle("Pass mark", isOn: $passMarkOn)
                                .toggleStyle(.switch)
                        }
                        // The pass mark's details on their own indented row, as in the Add text sheet.
                        if passMarkOn {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 16) {
                                    passSpeedStepper
                                    passSpeedKind
                                    passAccuracyStepper
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 16) {
                                        passSpeedStepper
                                        passSpeedKind
                                    }
                                    passAccuracyStepper
                                }
                            }
                            .padding(.leading, 20)
                        }
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.textPrimary)

                    Button {
                        startTest()
                    } label: {
                        Label("Start test", systemImage: "stopwatch")
                    }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
                }
                .padding(22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
            }
        }
        .padding(24)
        .onAppear {
            // Built-in and online texts follow the typing language.
            library.language = settings.typingLanguage.rawValue
            library.refreshIfNeeded(enabled: settings.onlineLibrary)
            if !(builtInTexts + customTexts + library.texts).contains(where: { $0.id == selected.id }),
               let first = builtInTexts.first { selected = first }
            follow(selected)
        }
        .onDisappear { restoreOwnChoices() }
        .onChange(of: selected) { _, text in follow(text) }
        .sheet(item: $certificateRecord) { CertificateSheet(record: $0) }
        .sheet(isPresented: $addingText) {
            AddTestTextSheet { text in
                store.addCustomText(text)
                selected = TestText(custom: text)
            }
        }
        .sheet(item: $editingText) { text in
            AddTestTextSheet(editing: text) { edited in
                store.updateCustomText(edited)
                selected = TestText(custom: edited)
            }
        }
        .sheet(isPresented: $showingAllTests) { CompletedTestsView() }
    }

    // MARK: - Pass mark controls

    private var passSpeedStepper: some View {
        Stepper("\(settings.formatSpeed(passSpeed)) \(settings.speedUnit.label)", value: $passSpeed, in: 5...200, step: 1)
            .fixedSize()
    }

    private var passSpeedKind: some View {
        Picker("Speed", selection: $passGross) {
            Text("Net speed").tag(false)
            Text("Gross speed").tag(true)
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
        .help("Net speed counts only correct characters; gross speed counts every key pressed.")
    }

    private var passAccuracyStepper: some View {
        Stepper("\(Int(passAccuracy))% accuracy", value: $passAccuracy, in: 50...100, step: 1)
            .fixedSize()
    }

    // MARK: - Online library

    @ViewBuilder private var onlineSection: some View {
        HStack {
            Text("ONLINE LIBRARY")
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
            Spacer()
            if library.status == .loading {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    library.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.accent)
                .help("Check the online library for new texts")
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        Group {
            if case .failed(let message) = library.status {
                Label(library.texts.isEmpty ? message : message + " " + String(localized: "Showing the texts from last time."),
                      systemImage: "wifi.exclamationmark")
            } else if let fetched = library.cache?.fetchedAt, library.cache?.language == library.language {
                if library.texts.isEmpty {
                    Text("No texts in the library yet.")
                } else {
                    Text("Updated \(fetched.formatted(.relative(presentation: .named)))")
                }
            } else if library.status == .loading {
                Text("Loading texts…")
            }
        }
        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
        .padding(.horizontal, 10)
        ForEach(library.texts) { text in
            textRow(text)
        }
    }

    private var builtInTexts: [TestText] { settings.typingLanguage.testTexts }

    private func exportTexts() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = String(localized: "My typing texts") + ".json"
        guard panel.runModal() == .OK, let url = panel.url,
              let data = try? TestTextsFile.export(store.data.customTexts) else { return }
        do {
            try data.write(to: url, options: .atomic)
            transferMessage = String(localized: "Saved \(store.data.customTexts.count) texts.")
        } catch {
            transferMessage = String(localized: "Couldn't save the file.")
        }
    }

    private func importTexts() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let texts = try TestTextsFile.importTexts(try Data(contentsOf: url), existing: store.data.customTexts)
            texts.forEach(store.addCustomText)
            transferMessage = texts.isEmpty ? String(localized: "You already have every text in that file.")
                                            : String(localized: "Added \(texts.count) texts.")
            if let first = texts.first { selected = TestText(custom: first) }
        } catch TestTextsFile.ImportError.newerVersion {
            transferMessage = String(localized: "That file was made by a newer version of Grabwell Typing Tutor.")
        } catch {
            transferMessage = String(localized: "That isn't a Grabwell Typing Tutor texts file. To add a text or Word file, use Add text.")
        }
    }

    // MARK: - A text's own settings

    /// The selected text's settings fix the duration.
    private var isTimeLocked: Bool { selected.settings?.lockTime == true }

    /// The durations offered: the usual ones, plus the selected text's own time, or "No limit" (0) when it has none.
    private var durationOptions: [Int] {
        var options = [1, 2, 3, 5, 10]
        if let own = selected.settings {
            if let m = own.minutes {
                if !options.contains(m) { options.append(m); options.sort() }
            } else {
                options.append(0)
            }
        }
        return options
    }

    private var currentChoices: Choices {
        Choices(minutes: minutes, preventBackspace: preventBackspace, hideResults: hideResults, passMarkOn: passMarkOn,
                passSpeed: passSpeed, passAccuracy: passAccuracy, passGross: passGross)
    }

    /// A text with its own settings puts them in the controls; choosing another text puts the learner's own back.
    private func follow(_ text: TestText) {
        guard let own = text.settings else {
            restoreOwnChoices()
            if !durationOptions.contains(minutes) { minutes = 1 }
            return
        }
        if ownChoices == nil { ownChoices = currentChoices }
        minutes = own.minutes ?? 0
        preventBackspace = own.preventBackspace
        hideResults = own.hideResults
        passMarkOn = own.passMark != nil
        if let mark = own.passMark {
            passSpeed = mark.speed
            passAccuracy = mark.accuracy
            passGross = mark.gross
        }
    }

    private func restoreOwnChoices() {
        guard let saved = ownChoices else { return }
        minutes = saved.minutes
        preventBackspace = saved.preventBackspace
        hideResults = saved.hideResults
        passMarkOn = saved.passMarkOn
        passSpeed = saved.passSpeed
        passAccuracy = saved.passAccuracy
        passGross = saved.passGross
        ownChoices = nil
    }

    private func startTest() {
        let own = selected.settings
        let chosenMinutes: Int? = isTimeLocked ? own?.minutes : (minutes == 0 ? nil : minutes)
        let run = CustomTestSettings(minutes: chosenMinutes, loop: own?.loop ?? false, hideResults: hideResults,
                                     preventBackspace: preventBackspace,
                                     passMark: passMarkOn ? .init(speed: passSpeed, accuracy: passAccuracy, gross: passGross) : nil)
        model.startTest(selected, settings: run)
    }

    private func beginEditing(_ text: TestText) {
        guard let id = text.customID else { return }
        editingText = store.data.customTexts.first { $0.id == id }
    }

    private var customTexts: [TestText] { store.data.customTexts.map(TestText.init(custom:)) }

    private func remove(_ text: TestText) {
        guard let custom = store.data.customTexts.first(where: { "custom-\($0.id.uuidString)" == text.id }) else { return }
        store.removeCustomText(id: custom.id)
        if selected.id == text.id, let first = builtInTexts.first { selected = first }
    }

    private func textRow(_ text: TestText) -> some View {
        let isSelected = text.id == selected.id
        return HStack(spacing: 12) {
            Button {
                selected = text
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon(for: text)).font(.system(size: 16)).foregroundStyle(theme.accent).frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(text.title).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.palette.textPrimary)
                        Text("\(text.level.title) · \(text.categoryTitle)").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            if text.isCustom {
                Button {
                    beginEditing(text)
                } label: {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.palette.textSecondary)
                .help("Edit this text")
                .accessibilityLabel("Edit \(text.title)")
                Button {
                    remove(text)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.palette.textSecondary)
                .help("Delete this text")
                .accessibilityLabel("Delete \(text.title)")
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(isSelected ? theme.accent.opacity(0.12) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(isSelected ? theme.accent.opacity(0.6) : .clear))
    }

    private func icon(for text: TestText) -> String {
        switch text.category {
        case "Nature": return "leaf"
        case "Science": return "atom"
        case "Business": return "briefcase"
        case "Numbers": return "number"
        case "History": return "building.columns"
        case TestText.customCategory: return "doc.text"
        default: return "sun.max"
        }
    }

    /// The last 4 tests, in a panel under the text list: the text's name, then its figures and certificate button.
    @ViewBuilder private var recent: some View {
        let tests = store.data.sessions.filter { $0.kind == .test }.suffix(4).reversed()
        if !tests.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Recent tests").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                    Spacer()
                    Button("See all") { showingAllTests = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .help("Every typing test you've taken")
                }
                ForEach(Array(tests)) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TestTitle.textTitle(from: r.title))
                            .lineLimit(1)
                            .help(TestTitle.textTitle(from: r.title))
                        HStack {
                            Text("\(settings.formatSpeed(r.metrics.netWPM)) \(settings.speedUnit.label)").monospacedDigit()
                            Text(String(format: "%.0f%%", r.metrics.accuracy)).monospacedDigit().frame(width: 50, alignment: .trailing)
                            Text(r.date, format: .dateTime.month().day()).foregroundStyle(theme.palette.textSecondary)
                                .frame(width: 60, alignment: .trailing)
                            Spacer()
                            Button {
                                certificateRecord = r
                            } label: {
                                Image(systemName: "rosette")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(theme.accent)
                            .help("Certificate")
                            .accessibilityLabel("Certificate")
                            .disabled(r.metrics.isTooShort)
                            .opacity(r.metrics.isTooShort ? 0.3 : 1)
                        }
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(theme.palette.textPrimary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        }
    }
}
