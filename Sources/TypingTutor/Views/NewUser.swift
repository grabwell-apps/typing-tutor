import TypingTutorCore
import SwiftUI

/// A compact theme and accent colour choice, offered when adding a user.
struct LookPicker: View {
    @Environment(\.theme) private var current
    @Environment(\.colorScheme) private var scheme
    @Binding var theme: ThemeID
    @Binding var accent: AccentChoice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Theme").font(.system(size: 12, weight: .semibold))
            HStack(alignment: .top, spacing: 6) {
                ForEach(ThemeID.allCases) { swatch($0) }
            }
            Text(theme.blurb).font(.system(size: 11)).foregroundStyle(current.palette.textSecondary)
            Text("Accent colour").font(.system(size: 12, weight: .semibold)).padding(.top, 4)
            HStack(spacing: 6) {
                ForEach(AccentChoice.allCases) { dot($0) }
            }
        }
    }

    /// A miniature window in the theme's colours; dark themes show a moon.
    private func swatch(_ id: ThemeID) -> some View {
        let p = id.palette(for: scheme)
        let a = accent.color(dark: p.isDark)
        let selected = id == theme
        return Button { theme = id } label: {
            VStack(spacing: 4) {
                HStack(spacing: 0) {
                    p.sidebar.frame(width: 14)
                    VStack(alignment: .leading, spacing: 5) {
                        RoundedRectangle(cornerRadius: 2).fill(a).frame(width: 22, height: 5)
                        HStack(spacing: 2) {
                            ForEach(0..<4, id: \.self) { i in
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(i == 1 ? a : p.key)
                                    .overlay(RoundedRectangle(cornerRadius: 1.5).strokeBorder(p.keyStroke, lineWidth: 0.5))
                                    .frame(width: 7, height: 7)
                            }
                        }
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(p.panel)
                }
                .frame(width: 62, height: 40)
                .background(p.background)
                .overlay(alignment: .bottomTrailing) {
                    if id.forcedScheme == .dark {
                        Image(systemName: "moon.fill").font(.system(size: 8)).foregroundStyle(p.textSecondary).padding(4)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(p.panelStroke))
                .padding(2)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(selected ? current.accent : Color.clear, lineWidth: 2))
                Text(id.name)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? current.palette.textPrimary : current.palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 68)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(id.blurb)
        .accessibilityLabel("\(id.name) theme")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func dot(_ choice: AccentChoice) -> some View {
        let color = choice.color(dark: theme.palette(for: scheme).isDark)
        let selected = choice == accent
        return Button { accent = choice } label: {
            ZStack {
                Circle().fill(color).frame(width: 20, height: 20)
                if selected {
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                }
            }
            .padding(2)
            .overlay(Circle().strokeBorder(selected ? color : Color.clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .help(choice.name)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// "New user…" on the "Who's practising?" screen: a name, an optional password and a look.
/// Adding the user opens them straight away.
struct NewUserSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles

    @Local private var name = ""
    @Local private var password = ""
    @Local private var confirm = ""
    /// nil until chosen: the look in use now.
    @Local private var chosenTheme: ThemeID?
    @Local private var chosenAccent: AccentChoice?
    @Local private var problem: String?
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var nameTaken: Bool { profiles.isNameTaken(trimmedName) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New user").font(.system(size: 18, weight: .semibold))

            VStack(alignment: .leading, spacing: 6) {
                TextField("Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($nameFocused)
                if nameTaken {
                    NameTakenLabel(name: trimmedName)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                SecureField("Password (optional, at least \(ProfileDirectory.minimumPasswordLength) characters)", text: $password)
                    .textFieldStyle(.roundedBorder)
                SecureField("Type it again", text: $confirm)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(create)
                Text("A password keeps others from opening this user's progress by accident. It isn't strong security.")
                    .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LookPicker(theme: themeBinding, accent: accentBinding)

            if let problem {
                Label(problem, systemImage: "exclamationmark.circle").font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add and open", action: create)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmedName.isEmpty || nameTaken)
            }
        }
        .padding(22)
        .frame(width: 480)
        .onAppear { nameFocused = true }
    }

    private var themeBinding: Binding<ThemeID> {
        Binding(get: { chosenTheme ?? settings.themeID }, set: { chosenTheme = $0 })
    }

    private var accentBinding: Binding<AccentChoice> {
        Binding(get: { chosenAccent ?? settings.accent }, set: { chosenAccent = $0 })
    }

    private func create() {
        let name = trimmedName
        guard !name.isEmpty, !nameTaken else { return }
        if !password.isEmpty || !confirm.isEmpty {
            guard password.count >= ProfileDirectory.minimumPasswordLength else {
                problem = String(localized: "Use at least \(ProfileDirectory.minimumPasswordLength) characters.")
                return
            }
            guard password == confirm else {
                problem = String(localized: "The two passwords don't match.")
                return
            }
        }
        let profile = profiles.add(name: name, theme: themeBinding.wrappedValue.rawValue,
                                   accent: accentBinding.wrappedValue.rawValue)
        if !password.isEmpty { profiles.setPassword(password, for: profile.id) }
        dismiss()
        model.openProfile(profile.id, profiles: profiles, store: store)
    }
}

/// Shown under a new user's name when another user already has it.
struct NameTakenLabel: View {
    @Environment(\.theme) private var theme
    let name: String

    var body: some View {
        Label("There's already a user called \(name).", systemImage: "exclamationmark.circle")
            .font(.system(size: 12)).foregroundStyle(theme.palette.error)
    }
}
