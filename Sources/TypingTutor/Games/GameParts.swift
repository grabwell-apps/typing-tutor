import TypingTutorCore
import SwiftUI

// Pieces shared by the typing screen and the games: pausing, the "leave partway?" question and top scores.

/// Covers the text or playfield while a run or game is paused.
struct PausedCard: View {
    @Environment(\.theme) private var theme
    var onResume: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "pause.circle.fill").font(.system(size: 36)).foregroundStyle(theme.accent)
            Text("Paused").font(.system(size: 24, weight: .bold))
            Text("Press Space or click Resume to carry on.")
                .font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
            Button(action: onResume) {
                Label("Resume", systemImage: "play.fill")
            }
            .buttonStyle(AccentButtonStyle())
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(28)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
        .transition(.opacity)
    }
}

/// Pause / Resume, for a game's header or a run's side panel.
struct PauseButton: View {
    let isPaused: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if isPaused {
                Label("Resume", systemImage: "play.fill")
            } else {
                Label("Pause", systemImage: "pause.fill")
            }
        }
        .buttonStyle(AccentButtonStyle(prominent: false))
        .help(isPaused ? Text("Resume (Space)") : Text("Pause: the clock stops until you resume"))
    }
}

extension InputEvent {
    /// Space resumes a paused run or game.
    var isSpace: Bool { self == .character(" ") }
}

extension View {
    /// Lets a sidebar click go through `request`, the view's own close-or-ask, instead of leaving at once.
    func asksBeforeLeaving(_ model: AppModel, request: @escaping () -> Void) -> some View {
        onAppear { model.leaveGuards += 1 }
            .onDisappear { model.leaveGuards = max(0, model.leaveGuards - 1) }
            .onChange(of: model.pendingRoute) { _, route in
                if route != nil { request() }
            }
    }

    /// Asks before leaving a run or game partway. "Keep typing" calls `onStay`.
    func leaveConfirmation(isPresented: Binding<Bool>, onLeave: @escaping () -> Void,
                           onStay: @escaping () -> Void) -> some View {
        alert("Leave this exercise?", isPresented: isPresented) {
            Button("Leave", role: .destructive, action: onLeave)
            Button("Keep typing", role: .cancel, action: onStay)
        } message: {
            Text("What you've typed so far won't be saved.")
        }
    }
}

/// A game page's header: the game's name, with the game switcher or the play controls beside it.
/// The rules are on each game's start card (and in the name's help tag), so the header stays one line high
/// and the side panel keeps room for all ten top scores at the minimum window size.
struct GameHeader<Trailing: View>: View {
    @Environment(\.theme) private var theme
    let title: LocalizedStringKey
    let about: LocalizedStringKey
    let trailing: Trailing

    init(title: LocalizedStringKey, about: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.about = about
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title).font(.system(size: 26, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                .help(Text(about))
                .accessibilityAddTraits(.isHeader)
                .accessibilityHint(Text(about))
            Spacer(minLength: 12)
            trailing
        }
        // As tall as the Pause and End buttons, so the page doesn't jump when a game starts.
        .frame(minHeight: 36)
    }
}

/// A game's top scores: the user's own, or everyone's on this Mac with each user's name.
struct TopScoresList: View {
    @Environment(\.theme) private var theme
    @Environment(DataStore.self) private var store
    @Environment(ProfileDirectory.self) private var profiles
    /// Shared by every game, so the choice sticks.
    @AppStorage("topScoresEveryone") private var everyone = false
    /// Other users' scores, read from their progress files when "Everyone" is picked.
    @Local private var others: [ScoreBoard.Player] = []

    let game: String
    var title: LocalizedStringKey = "Top scores"
    var emptyText: LocalizedStringKey = "No scores yet."
    var order: ScoreBoard.Order = .highestFirst
    /// How a score reads: points by default, a time for races.
    var format: (Int) -> String = { "\($0)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
            Picker("Show scores", selection: $everyone) {
                Text("Mine").tag(false)
                Text("Everyone").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Everyone shows the best scores of all users on this Mac")
            // Ten rows set close together like a table, so all ten fit in every game's side panel.
            VStack(alignment: .leading, spacing: 4) {
                if everyone {
                    everyoneRows
                } else {
                    mineRows
                }
            }
        }
        .onChange(of: loadKey, initial: true) {
            others = everyone ? ScoreBoard.otherPlayers(in: profiles) : []
        }
    }

    /// Reload other users' scores when the choice, the user or the list of users changes.
    private var loadKey: String {
        "\(everyone)|\(profiles.currentID)|\(profiles.profiles.map(\.id).joined(separator: ","))"
    }

    @ViewBuilder private var mineRows: some View {
        let top = store.topScores(game: game, order: order)
        if top.isEmpty {
            Text(emptyText).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
        }
        ForEach(Array(top.enumerated()), id: \.element.id) { i, s in
            HStack {
                rank(i)
                Text(format(s.score)).fontWeight(.semibold).monospacedDigit()
                Spacer()
                Text(s.date, format: .dateTime.month().day()).foregroundStyle(theme.palette.textSecondary)
            }
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.textPrimary)
        }
    }

    @ViewBuilder private var everyoneRows: some View {
        let me = ScoreBoard.Player(id: profiles.currentID, name: profiles.current.name, scores: store.data.gameScores)
        let top = ScoreBoard.top(game: game, current: me, others: others, order: order)
        if top.isEmpty {
            Text(emptyText).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
        }
        ForEach(Array(top.enumerated()), id: \.element.id) { i, entry in
            HStack(spacing: 6) {
                rank(i)
                Text(format(entry.score.score)).fontWeight(.semibold).monospacedDigit()
                Spacer(minLength: 6)
                Text(verbatim: entry.playerName)
                    .fontWeight(entry.isCurrentUser ? .semibold : .regular)
                    .foregroundStyle(entry.isCurrentUser ? theme.accent : theme.palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.textPrimary)
            .help(Text(entry.score.date, format: .dateTime.year().month().day()))
        }
    }

    private func rank(_ i: Int) -> some View {
        Text("\(i + 1).").foregroundStyle(theme.palette.textSecondary).frame(width: 22, alignment: .leading)
    }
}
