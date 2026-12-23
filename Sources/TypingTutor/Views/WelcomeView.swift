import TypingTutorCore
import SwiftUI

/// First-run welcome for each user: pick a training profile, check the keyboard, and optionally take a
/// one-minute starting test to measure progress against.
struct WelcomeView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    @Environment(OnlineLibraryModel.self) private var library
    @Environment(PackStore.self) private var packs

    @Local private var page = 0
    @Local private var choice: TrainingProfile?
    @Local private var name = ""
    @Local private var takeTest = false

    var body: some View {
        // No scroll view: page 1 needs about 590 and page 2 about 680 at full size; page 2's keyboard shrinks to fit
        // a shorter window.
        VStack(alignment: .leading, spacing: 22) {
            if page == 0 { chooseProfile } else if let choice { getReady(choice) }
        }
        .frame(maxWidth: 760, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.vertical, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.palette.background)
        .foregroundStyle(theme.palette.textPrimary)
        .onAppear {
            if name.isEmpty { name = profiles.current.name }
            IntroMusic.playAtWelcome(enabled: settings.introMusic)
        }
    }

    // MARK: - Page 1

    private var chooseProfile: some View {
        @Bindable var settings = settings
        return Group {
            HStack(spacing: 14) {
                Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome to \(AppInfo.name)").font(.system(size: 28, weight: .bold))
                    Text("A few choices and you're ready to type. You can change all of them later in Settings.")
                        .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your name").font(.system(size: 13, weight: .semibold))
                    TextField("Your name", text: $name).textFieldStyle(.roundedBorder).frame(width: 260)
                }
                if packs.languages.count > 1 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Practise typing in").font(.system(size: 13, weight: .semibold))
                        Picker("Practise typing in", selection: $settings.typingLanguage) {
                            ForEach(packs.languages, id: \.self) { Text(verbatim: $0.name).tag($0) }
                        }
                        .labelsHidden()
                        .frame(width: 200)
                        .onChange(of: settings.typingLanguage) { _, language in
                            library.language = language.rawValue
                            library.refreshIfNeeded(enabled: settings.onlineLibrary)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("What brings you here?").font(.system(size: 16, weight: .semibold))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(TrainingProfile.allCases) { profile in
                        ProfileCard(profile: profile, selected: choice == profile) {
                            choice = profile
                            takeTest = profile.suggestsStartingTest
                        }
                    }
                }
            }

            HStack {
                Button("Skip for now") { finish(apply: nil, test: false) }
                    .buttonStyle(.plain)
                    .foregroundStyle(theme.palette.textSecondary)
                Spacer()
                Button("Continue") { page = 1 }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(choice == nil)
            }
        }
    }

    // MARK: - Page 2

    private func getReady(_ profile: TrainingProfile) -> some View {
        Group {
            VStack(alignment: .leading, spacing: 4) {
                Text(name.trimmingCharacters(in: .whitespaces).isEmpty ? String(localized: "You're all set")
                     : String(localized: "You're all set, \(name.trimmingCharacters(in: .whitespaces))"))
                    .font(.system(size: 28, weight: .bold))
                Text(verbatim: "\(profile.title) · \(Course.with(profile.course).title)")
                    .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            }

            Label { Text(verbatim: profile.welcomeMessage).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true) }
                icon: { Image(systemName: profile.symbol).foregroundStyle(theme.accent) }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                Text("Your keyboard").font(.system(size: 16, weight: .semibold))
                KeyboardView(layout: model.layout, mode: .guide(next: nil, flash: nil), maxWidth: 560)
                    .frame(maxWidth: 560)
                HStack(spacing: 16) {
                    Text("Layout: \(model.layout.name)").foregroundStyle(theme.palette.textSecondary)
                    Picker("Keyboard shape", selection: shapeChoice) {
                        Text("Automatic (\(model.detectedShape.displayName))").tag("auto")
                        ForEach(KeyboardShape.allCases, id: \.self) { Text($0.displayName).tag($0.rawValue) }
                    }
                    .frame(width: 300)
                }
                .font(.system(size: 13))
                Text("Lessons follow the input source selected in the menu bar. If the picture doesn't match your keys, change the input source or the shape.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .panel()

            VStack(alignment: .leading, spacing: 6) {
                Toggle("Start with a 1-minute typing test", isOn: $takeTest).toggleStyle(.switch)
                Text("It records your speed today, so Statistics can show how far you've come.")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button("Back") { page = 0 }.buttonStyle(AccentButtonStyle(prominent: false))
                Spacer()
                Button(takeTest ? "Start the test" : "Start learning") { finish(apply: profile, test: takeTest) }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var shapeChoice: Binding<String> {
        Binding(get: { settings.keyboardShape?.rawValue ?? "auto" },
                set: { settings.keyboardShape = KeyboardShape(rawValue: $0) })
    }

    private func finish(apply profile: TrainingProfile?, test: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty, trimmed != profiles.current.name { profiles.rename(profiles.currentID, to: trimmed) }
        if let profile { settings.apply(profile) }
        store.finishWelcome(profile: profile)
        model.route = .lessons
        if test, let text = TrainingProfile.startingTestText(for: settings.typingLanguage, numbers: profile == .numbers) {
            model.startTest(text, minutes: 1, preventBackspace: false, startingTest: true)
        }
    }
}

private struct ProfileCard: View {
    @Environment(\.theme) private var theme
    let profile: TrainingProfile
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: profile.symbol).font(.system(size: 20)).frame(width: 28)
                    .foregroundStyle(selected ? Color.white : theme.accent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: profile.title).font(.system(size: 14, weight: .semibold))
                    Text(verbatim: profile.summary).font(.system(size: 12))
                        .foregroundStyle(selected ? Color.white.opacity(0.9) : theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
            .foregroundStyle(selected ? Color.white : theme.palette.textPrimary)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(selected ? theme.accent : theme.palette.panel))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? theme.accent : theme.palette.panelStroke))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
