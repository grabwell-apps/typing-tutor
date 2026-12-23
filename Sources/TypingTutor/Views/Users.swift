import TypingTutorCore
import SwiftUI

/// Sidebar footer: who is practising, with a menu to switch users.
struct UserSwitcher: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles

    var body: some View {
        Menu {
            ForEach(profiles.profiles) { profile in
                Button {
                    model.switchProfile(to: profile.id, profiles: profiles, store: store)
                } label: {
                    if profile.id == profiles.currentID {
                        Label(profile.name, systemImage: "checkmark")
                    } else {
                        Text(profile.name)
                    }
                }
            }
            Divider()
            Button("Add or manage users…") {
                model.endRun()
                model.route = .settings
                model.showUsersInSettings = true
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill").font(.system(size: 22)).foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 0) {
                    Text(profiles.current.name)
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(model.layout.name).font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .help("Switch user")
        .accessibilityLabel("User: \(profiles.current.name). Switch user")
    }
}

/// Settings section: rename, add, switch and remove users. Each user has separate progress.
struct UsersEditor: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    @Environment(AppSettings.self) private var settings
    @Local private var newName = ""
    /// The new user's look; nil until chosen, which uses the look in use now.
    @Local private var newTheme: ThemeID?
    @Local private var newAccent: AccentChoice?
    @Local private var pendingRemoval: Profile?
    @Local private var protectedRemoval: Profile?
    @Local private var passwordFor: Profile?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Many users: the list scrolls inside the Settings panel instead of pushing the rest off the window.
            ViewThatFits(in: .vertical) {
                userRows
                ScrollView(.vertical) { userRows.padding(.trailing, 12).frame(maxWidth: .infinity, alignment: .leading) }
            }
            HStack(spacing: 10) {
                TextField("New user's name", text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 250)
                    .onSubmit(add)
                Button("Add user", action: add)
                    .buttonStyle(AccentButtonStyle(prominent: false))
                    .disabled(trimmedNewName.isEmpty || newNameTaken)
            }
            if newNameTaken {
                NameTakenLabel(name: trimmedNewName)
            } else if !trimmedNewName.isEmpty {
                // Offer the new user's look once a name is typed.
                LookPicker(theme: newThemeBinding, accent: newAccentBinding)
                    .padding(12)
                    .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            Text("Each user has their own course progress, statistics, scores and test texts. Your name appears on certificates. A password keeps others from opening your progress by accident; it isn't strong security.")
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sheet(item: $passwordFor) { PasswordSheet(profile: $0) }
        .sheet(item: $protectedRemoval) { RemoveProtectedUserSheet(profile: $0) }
        .confirmationDialog("Remove \(pendingRemoval?.name ?? "")?", isPresented: removalShown, presenting: pendingRemoval) { profile in
            Button("Remove \(profile.name)", role: .destructive) { profiles.remove(profile.id) }
        } message: { profile in
            Text("This deletes \(profile.name)'s progress, statistics and scores from this Mac. It can't be undone.")
        }
    }

    private var userRows: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(profiles.profiles) { profile in
                let isCurrent = profile.id == profiles.currentID
                HStack(spacing: 10) {
                    Image(systemName: isCurrent ? "person.crop.circle.fill" : "person.crop.circle")
                        .font(.system(size: 20))
                        .foregroundStyle(isCurrent ? theme.accent : theme.palette.textSecondary)
                    TextField("Name", text: nameBinding(for: profile))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        // Another user's protected name can't be changed from here.
                        .disabled(!isCurrent && profile.hasPassword)
                    if profile.hasPassword {
                        Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                            .help("Has a password")
                            .accessibilityLabel("Has a password")
                    }
                    if isCurrent {
                        Text("Practising now").font(.system(size: 12, weight: .medium)).foregroundStyle(theme.accent)
                        Button(profile.hasPassword ? "Change password…" : "Set password…") { passwordFor = profile }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    } else {
                        Button("Switch") { model.switchProfile(to: profile.id, profiles: profiles, store: store) }
                            .buttonStyle(AccentButtonStyle(prominent: false))
                        Button {
                            if profile.hasPassword { protectedRemoval = profile } else { pendingRemoval = profile }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(theme.palette.textSecondary)
                        .help("Remove \(profile.name)")
                        .accessibilityLabel("Remove \(profile.name)")
                    }
                }
            }
        }
    }

    private var removalShown: Binding<Bool> {
        Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } })
    }

    private func nameBinding(for profile: Profile) -> Binding<String> {
        Binding(get: { profiles.profiles.first { $0.id == profile.id }?.name ?? "" },
                set: { profiles.rename(profile.id, to: $0) })
    }

    private var trimmedNewName: String { newName.trimmingCharacters(in: .whitespaces) }
    private var newNameTaken: Bool { profiles.isNameTaken(trimmedNewName) }

    private var newThemeBinding: Binding<ThemeID> {
        Binding(get: { newTheme ?? settings.themeID }, set: { newTheme = $0 })
    }

    private var newAccentBinding: Binding<AccentChoice> {
        Binding(get: { newAccent ?? settings.accent }, set: { newAccent = $0 })
    }

    private func add() {
        let name = trimmedNewName
        guard !name.isEmpty, !newNameTaken else { return }
        let profile = profiles.add(name: name, theme: newThemeBinding.wrappedValue.rawValue,
                                   accent: newAccentBinding.wrappedValue.rawValue)
        newName = ""
        newTheme = nil
        newAccent = nil
        model.switchProfile(to: profile.id, profiles: profiles, store: store)
    }
}
