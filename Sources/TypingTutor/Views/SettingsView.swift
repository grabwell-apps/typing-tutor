import AppKit
import TypingTutorCore
import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    @Environment(OnlineLibraryModel.self) private var library
    @Environment(PackStore.self) private var packs
    @Local private var confirmReset = false
    /// The group of settings shown, remembered between visits.
    @AppStorage("settingsSegment") private var segment: Segment = .language

    /// Settings come in a few groups, one at a time, so none needs the page to scroll.
    enum Segment: String, CaseIterable, Identifiable {
        case language, appearance, keyboard, practice, users
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .language: return "Language"
            case .appearance: return "Appearance"
            case .keyboard: return "Keyboard"
            case .practice: return "Practice"
            case .users: return "Users & data"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageHeader(title: "Settings", subtitle: "Make Grabwell Typing Tutor look and work the way you like.")

            Picker("Settings section", selection: $segment) {
                ForEach(Segment.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Group {
                switch segment {
                case .language: languageSegment
                case .appearance: appearanceSegment
                case .keyboard: keyboardSegment
                case .practice: practiceSegment
                case .users: usersSegment
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .toggleStyle(.switch)
            .foregroundStyle(theme.palette.textPrimary)
        }
        .padding(24)
        .onAppear(perform: openUsersIfAsked)
        .onChange(of: model.showUsersInSettings) { _, _ in openUsersIfAsked() }
        .confirmationDialog("Reset all progress for \(profiles.current.name)?", isPresented: $confirmReset) {
            Button("Reset progress", role: .destructive) { store.resetAll() }
        } message: {
            Text("This deletes \(profiles.current.name)'s completed lessons, statistics, game scores and added test texts. Other users aren't affected. It can't be undone.")
        }
    }

    /// "Add or manage users…" in the sidebar opens the group that holds Users.
    private func openUsersIfAsked() {
        guard model.showUsersInSettings else { return }
        model.showUsersInSettings = false
        segment = .users
    }

    // MARK: - Language

    /// The language packs list scrolls inside the panel when it's long.
    @ViewBuilder private var languageSegment: some View {
        @Bindable var settings = settings
        section("Language") {
            LanguageChoice()
            VStack(alignment: .leading, spacing: 4) {
                Picker("Practise typing in", selection: $settings.typingLanguage) {
                    ForEach(packs.languages, id: \.self) { Text(verbatim: $0.name).tag($0) }
                }
                .frame(width: 440)
                .onChange(of: settings.typingLanguage) { _, language in
                    library.language = language.rawValue
                    library.refreshIfNeeded(enabled: settings.onlineLibrary)
                }
                Text("The words, sentences and test texts in lessons, games and tests. Languages with accents add an Accents course.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            LanguagePacksEditor()
        }
    }

    // MARK: - Appearance

    @ViewBuilder private var appearanceSegment: some View {
        VStack(alignment: .leading, spacing: 18) {
            section("Theme") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    ForEach(ThemeID.allCases) { id in
                        ThemeCard(id: id, selected: settings.themeID == id, accent: settings.accent) {
                            settings.themeID = id
                        }
                    }
                }
                Text("Each user keeps their own theme and accent colour.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }

            section("Accent colour") {
                HStack(spacing: 12) {
                    ForEach(AccentChoice.allCases) { choice in
                        let color = choice.color(dark: theme.palette.isDark)
                        Button { settings.accent = choice } label: {
                            ZStack {
                                Circle().fill(color).frame(width: 30, height: 30)
                                if settings.accent == choice {
                                    Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                }
                            }
                            .padding(3)
                            .overlay(Circle().strokeBorder(settings.accent == choice ? color : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .help(choice.name)
                        .accessibilityLabel(choice.name)
                    }
                }
                Text(settings.accent == .blue ? "Blue is the default." : "\(settings.accent.name) accent.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
        }
    }

    // MARK: - Keyboard

    @ViewBuilder private var keyboardSegment: some View {
        @Bindable var settings = settings
        section("Keyboard and text") {
            Toggle("Show the on-screen keyboard while typing", isOn: $settings.showKeyboard)
            Toggle("Colour keys by finger", isOn: $settings.fingerColors)
            VStack(alignment: .leading, spacing: 4) {
                Picker("Highlight the next key", selection: $settings.keyHintDelay) {
                    ForEach(KeyHintDelay.allCases) { Text($0.title).tag($0) }
                }
                .frame(width: 440)
                Text("A pause lets you find the key from memory first. After a mistake the highlight shows straight away.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            HStack {
                Text("Text size")
                Slider(value: $settings.textSize, in: 18...40, step: 1).frame(width: 220)
                Text("\(Int(settings.textSize)) pt").monospacedDigit().foregroundStyle(theme.palette.textSecondary)
            }
            Picker("Keyboard shape", selection: shapeChoice) {
                Text("Automatic (\(model.detectedShape.displayName))").tag("auto")
                ForEach(KeyboardShape.allCases, id: \.self) { Text($0.displayName).tag($0.rawValue) }
            }
            .frame(width: 360)
            KeyboardView(layout: model.layout, mode: .guide(next: "f", flash: nil), maxWidth: 520)
                .frame(maxWidth: 520)
            HStack {
                Text("Keyboard layout: \(model.layout.name)").foregroundStyle(theme.palette.textSecondary)
                Button("Refresh") { model.refreshLayout() }.buttonStyle(AccentButtonStyle(prominent: false))
            }
            Text("Grabwell Typing Tutor follows the input source selected in the menu bar, so lessons adapt to QWERTY, AZERTY, QWERTZ, Dvorak, Colemak and others.")
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
        }
    }

    // MARK: - Practice and lessons

    /// Two panels side by side, so both fit without the page scrolling.
    @ViewBuilder private var practiceSegment: some View {
        @Bindable var settings = settings
        HStack(alignment: .top, spacing: 16) {
            section("Practice") {
                VStack(alignment: .leading, spacing: 4) {
                    // The label sits above, so the long level names get the panel's full width.
                    Text("Lesson goals")
                    Picker("Lesson goals", selection: $settings.goal) {
                        ForEach(GoalLevel.allCases, id: \.self) { g in
                            Text(verbatim: g.summary).tag(g)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 440, alignment: .leading)
                    Text("Sets the accuracy lesson checks need and scales each lesson's speed target.")
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                }
                Picker("Speed unit", selection: $settings.speedUnit) {
                    ForEach(SpeedUnit.allCases, id: \.self) { Text($0.longLabel).tag($0) }
                }
                .frame(maxWidth: 320)
                Picker("Open Grabwell Typing Tutor on", selection: $settings.openOnSpeedTest) {
                    Text("Lessons").tag(false)
                    Text("Speed Test").tag(true)
                }
                .frame(maxWidth: 320)
                Toggle("Sounds", isOn: $settings.sounds)
                Toggle("Key click", isOn: $settings.keyClick)
                    .help("A soft click for each key you type in lessons, tests and games.")
                    .onChange(of: settings.keyClick) { _, on in Sounds.keyClick(enabled: on) }
                HStack(spacing: 10) {
                    Toggle("Play a short intro tune when Grabwell Typing Tutor opens", isOn: $settings.introMusic)
                    Button("Listen") { IntroMusic.play() }.buttonStyle(AccentButtonStyle(prominent: false))
                }
                if library.isConfigured {
                    Toggle("Download texts from the online test library", isOn: $settings.onlineLibrary)
                    Text("Grabwell Typing Tutor asks the library for its list of texts about twice a day, when you open Typing Test. Nothing about you or your typing is sent.")
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                }
            }

            section("Lessons") {
                HStack(spacing: 10) {
                    Menu {
                        ForEach(TrainingProfile.allCases) { profile in
                            Button(profile.title) {
                                settings.apply(profile)
                                store.finishWelcome(profile: profile)
                            }
                        }
                    } label: {
                        Text("Training profile: \(store.data.trainingProfile?.title ?? String(localized: "None"))")
                    }
                    .fixedSize()
                }
                Text("A training profile picks the course, the lesson goals and whether lessons open in order.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                Picker("Lesson length", selection: $settings.lessonLength) {
                    ForEach(LessonLength.allCases) { Text($0.title).tag($0) }
                }
                .frame(maxWidth: 320)
                Text("Sets how much text each drill has. Times are for about 15 WPM; faster typists finish sooner. Lesson checks stay the same length.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                Toggle("Adaptive length: offer to finish a drill early when you're well above target", isOn: $settings.adaptiveLength)
                Toggle("Open lessons in order: each lesson unlocks when the previous lesson check is passed", isOn: $settings.lessonsInOrder)
                Toggle("Rhythm counts in lesson checks: an uneven rhythm fails the check", isOn: $settings.rhythmInChecks)
            }
        }
    }

    // MARK: - Users and data

    /// The user list scrolls inside its panel when there are many users.
    @ViewBuilder private var usersSegment: some View {
        VStack(alignment: .leading, spacing: 18) {
            section("Users") {
                UsersEditor()
            }
            .layoutPriority(-1) // gives way to Data, whose two buttons must stay visible

            section("Data") {
                Text("Progress is stored only on this Mac, separately for each user.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                HStack(spacing: 10) {
                    Button("Show data folder") {
                        let url = DataStore.defaultURL(appName: AppInfo.name).deletingLastPathComponent()
                        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    }
                    .buttonStyle(AccentButtonStyle(prominent: false))
                    Button("Reset all progress…") { confirmReset = true }
                        .buttonStyle(AccentButtonStyle(prominent: false))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "auto" follows the keyboard macOS reports; otherwise a fixed shape.
    private var shapeChoice: Binding<String> {
        Binding(get: { settings.keyboardShape?.rawValue ?? "auto" },
                set: { settings.keyboardShape = KeyboardShape(rawValue: $0) })
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }
}

/// Theme preview: a miniature window in that theme's colours.
private struct ThemeCard: View {
    @Environment(\.theme) private var current
    @Environment(\.colorScheme) private var scheme
    let id: ThemeID
    let selected: Bool
    let accent: AccentChoice
    let action: () -> Void

    var body: some View {
        let p = id.palette(for: scheme)
        let a = accent.color(dark: p.isDark)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 5) {
                        RoundedRectangle(cornerRadius: 3).fill(a).frame(width: 34, height: 8)
                        ForEach(0..<3, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 3).fill(p.sidebarText.opacity(0.25)).frame(width: 30, height: 5)
                        }
                    }
                    .padding(8)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(p.sidebar)
                    VStack(alignment: .leading, spacing: 6) {
                        // Sample typing text, which is English in every interface language.
                        HStack(spacing: 2) {
                            Text(verbatim: "type").foregroundStyle(p.textPrimary)
                            Text(verbatim: "w").foregroundStyle(.white).background(a)
                            Text(verbatim: "ell").foregroundStyle(p.untyped)
                        }
                        .font(.system(size: 11, design: .monospaced))
                        .environment(\.layoutDirection, .leftToRight)
                        HStack(spacing: 3) {
                            ForEach(0..<7, id: \.self) { i in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(i == 3 ? a : p.key)
                                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(p.keyStroke, lineWidth: 0.5))
                                    .frame(width: 12, height: 11)
                            }
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(p.panel)
                }
                .frame(height: 70)
                .background(p.background)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.panelStroke))

                VStack(alignment: .leading, spacing: 2) {
                    Text(id.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(current.palette.textPrimary)
                    Text(id.blurb).font(.system(size: 11)).foregroundStyle(current.palette.textSecondary).lineLimit(1)
                }
            }
            .padding(10)
            .background(current.palette.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? current.accent : current.palette.panelStroke, lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(id.name) theme")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
