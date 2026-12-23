import TypingTutorCore
import SwiftUI

/// "Who's practising?": pick a user and, if they have one, type their password.
struct UserGateView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    let gate: AppModel.UserGate

    @Local private var selectedID = ""
    @Local private var password = ""
    @Local private var wrong = false
    @Local private var showForgot = false
    @Local private var addingUser = false
    @FocusState private var passwordFocused: Bool

    private var selected: Profile? { profiles.profiles.first { $0.id == selectedID } }

    // Cards wrap into rows of up to five; beyond three rows the card area scrolls, like a list.
    private static let cardSize = CGSize(width: 130, height: 96)
    private static let cardSpacing: CGFloat = 12
    private static let cardsPerRow = 5
    private static let visibleRows = 3

    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable().interpolation(.high).frame(width: 72, height: 72)
                .accessibilityHidden(true)
            Text("Who's practising?").font(.system(size: 26, weight: .bold))

            cards

            VStack(spacing: 10) {
                if let selected, selected.hasPassword {
                    SecureField("Password for \(selected.name)", text: $password)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 280)
                        .focused($passwordFocused)
                        .onSubmit(open)
                    if wrong {
                        Label("That password isn't right.", systemImage: "exclamationmark.circle")
                            .font(.system(size: 13)).foregroundStyle(theme.palette.error)
                    }
                }
                HStack(spacing: 10) {
                    if gate.cancellable {
                        Button("Cancel") { model.gate = nil }
                            .buttonStyle(AccentButtonStyle(prominent: false))
                            .keyboardShortcut(.cancelAction)
                    }
                    Button("Open", action: open)
                        .buttonStyle(AccentButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .disabled(selected == nil)
                }
            }
            .frame(minHeight: 90, alignment: .top)

            VStack(spacing: 6) {
                Text("Passwords keep others from opening your progress by accident. They aren't strong security.")
                Button("Forgot a password?") { showForgot.toggle() }
                    .buttonStyle(.plain).foregroundStyle(theme.accent)
                if showForgot {
                    Text("Passwords are kept only on this Mac. To clear one, quit Grabwell Typing Tutor, open the folder ~/Library/Application Support/Grabwell Typing Tutor, and in profiles.json delete the \"passwordHash\" line for that user.")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 520)
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(theme.palette.textSecondary)
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.palette.background)
        .onAppear {
            selectedID = gate.target
            passwordFocused = true
        }
        .sheet(isPresented: $addingUser) { NewUserSheet() }
    }

    /// Every user's card, then "New user…". One row is centred; more wrap into rows of five, filled from the left.
    @ViewBuilder private var cards: some View {
        let count = profiles.profiles.count + 1
        let columns = Array(repeating: GridItem(.fixed(Self.cardSize.width), spacing: Self.cardSpacing),
                            count: min(count, Self.cardsPerRow))
        let rows = (count + Self.cardsPerRow - 1) / Self.cardsPerRow
        let grid = LazyVGrid(columns: columns, spacing: Self.cardSpacing) {
            ForEach(profiles.profiles) { profile in
                userCard(profile)
            }
            newUserCard
        }
        if rows > Self.visibleRows {
            let rowsHeight = CGFloat(Self.visibleRows) * Self.cardSize.height
                + CGFloat(Self.visibleRows - 1) * Self.cardSpacing
            // A strip of the fourth row peeks out, so it's clear the list goes on.
            ScrollView(.vertical) {
                grid.padding(.vertical, 2)
            }
            .frame(width: CGFloat(Self.cardsPerRow) * (Self.cardSize.width + Self.cardSpacing) + 4,
                   height: rowsHeight + 24)
        } else {
            grid
        }
    }

    /// "New user…": adds a user here and opens them.
    private var newUserCard: some View {
        Button { addingUser = true } label: {
            VStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.plus").font(.system(size: 34))
                    .foregroundStyle(theme.accent)
                Text("New user…").font(.system(size: 14, weight: .semibold)).lineLimit(1)
            }
            .frame(width: Self.cardSize.width, height: Self.cardSize.height)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.palette.panel))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(theme.palette.panelStroke, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Add a user and start practising")
    }

    private func userCard(_ profile: Profile) -> some View {
        let isSelected = profile.id == selectedID
        return Button {
            selectedID = profile.id
            password = ""
            wrong = false
            passwordFocused = true
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill").font(.system(size: 34))
                    .foregroundStyle(isSelected ? theme.accent : theme.palette.textSecondary)
                HStack(spacing: 4) {
                    Text(profile.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    if profile.hasPassword {
                        Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(theme.palette.textSecondary)
                            .accessibilityLabel("Has a password")
                    }
                }
            }
            .frame(width: Self.cardSize.width, height: Self.cardSize.height)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? theme.accent.opacity(0.12) : theme.palette.panel))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? theme.accent : theme.palette.panelStroke))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func open() {
        guard let selected else { return }
        guard profiles.verify(password, for: selected.id) else {
            wrong = true
            password = ""
            return
        }
        model.openProfile(selected.id, profiles: profiles, store: store)
    }
}

/// Sets, changes or removes the current user's password.
struct PasswordSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileDirectory.self) private var profiles
    let profile: Profile

    @Local private var current = ""
    @Local private var new = ""
    @Local private var confirm = ""
    @Local private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(profile.hasPassword ? "Change password" : "Set a password").font(.system(size: 18, weight: .semibold))
            Text("Grabwell Typing Tutor will ask for it when someone opens \(profile.name)'s progress. It keeps others out by accident; it isn't strong security, so don't reuse an important password.")
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if profile.hasPassword {
                SecureField("Current password", text: $current).textFieldStyle(.roundedBorder)
            }
            SecureField("New password (at least \(ProfileDirectory.minimumPasswordLength) characters)", text: $new)
                .textFieldStyle(.roundedBorder)
            SecureField("Type it again", text: $confirm).textFieldStyle(.roundedBorder)
                .onSubmit(save)
            if let problem {
                Label(problem, systemImage: "exclamationmark.circle").font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
            HStack {
                if profile.hasPassword {
                    Button("Remove password", role: .destructive) {
                        guard checkCurrent() else { return }
                        profiles.setPassword(nil, for: profile.id)
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 420)
    }

    private func checkCurrent() -> Bool {
        guard profiles.verify(current, for: profile.id) else {
            problem = String(localized: "The current password isn't right.")
            return false
        }
        return true
    }

    private func save() {
        guard checkCurrent() else { return }
        guard new.count >= ProfileDirectory.minimumPasswordLength else {
            problem = String(localized: "Use at least \(ProfileDirectory.minimumPasswordLength) characters.")
            return
        }
        guard new == confirm else {
            problem = String(localized: "The two new passwords don't match.")
            return
        }
        profiles.setPassword(new, for: profile.id)
        dismiss()
    }
}

/// Asks for a user's password before removing them.
struct RemoveProtectedUserSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileDirectory.self) private var profiles
    let profile: Profile
    @Local private var password = ""
    @Local private var wrong = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Remove \(profile.name)?").font(.system(size: 18, weight: .semibold))
            Text("This deletes \(profile.name)'s progress, statistics and scores from this Mac. It can't be undone. Type \(profile.name)'s password to confirm.")
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            SecureField("Password", text: $password).textFieldStyle(.roundedBorder).onSubmit(remove)
            if wrong {
                Label("That password isn't right.", systemImage: "exclamationmark.circle")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.error)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Remove \(profile.name)", role: .destructive, action: remove).keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 420)
    }

    private func remove() {
        guard profiles.verify(password, for: profile.id) else {
            wrong = true
            password = ""
            return
        }
        profiles.remove(profile.id)
        dismiss()
    }
}
