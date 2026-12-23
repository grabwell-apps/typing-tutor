import TypingTutorCore
import SwiftUI

/// Where the review's keys come from.
enum ReviewSource: Hashable {
    case difficult, studied, chosen
}

/// The Review page's choices. Kept in the app model so they are still there after a review run.
@Observable
final class ReviewOptions {
    var manual: Set<Character> = []
    var source = ReviewSource.difficult
    var exercise = ReviewExercise.drill
    var length = ReviewLength.normal
    var wordTheme = WordTheme.everyday
    var wordsToo = true
    var crazy = false
    var pairsToo = true
}

struct ReviewView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    private var options: ReviewOptions { model.reviewOptions }

    var body: some View {
        @Bindable var options = options
        let source = options.source
        let manual = options.manual
        let exercise = options.exercise
        let difficult = store.difficultKeys()
        let studied = store.studiedCharacters(layout: model.layout)
        let focus: [Character] = switch source {
        case .difficult: difficult.compactMap { $0.key.first }
        case .studied: studied
        case .chosen: manual.sorted()
        }
        let pairs = store.difficultBigrams(limit: 6).map(\.pair)
        let usePairs = source == .difficult && exercise == .drill && options.pairsToo && !pairs.isEmpty
        let canStart = !focus.isEmpty || usePairs

        // Two columns that fit the page without scrolling: where the keys come from (its keyboard shrinks to
        // the space left) and the review options.
        VStack(alignment: .leading, spacing: 18) {
            PageHeader(title: "Custom Review", subtitle: "Practise the keys that slow you down.")

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Picker("Keys", selection: $options.source) {
                        Text("My difficult keys").tag(ReviewSource.difficult)
                        Text("Keys I've studied").tag(ReviewSource.studied)
                        Text("Choose keys").tag(ReviewSource.chosen)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 440)

                    switch source {
                    case .difficult:
                        difficultSection(difficult)
                    case .studied:
                        studiedSection(studied)
                    case .chosen:
                        Text("Click keys to add or remove them.").font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                        KeyboardView(layout: model.layout, mode: .picker(selected: manual, onToggle: { c in
                            if options.manual.contains(c) { options.manual.remove(c) } else { options.manual.insert(c) }
                        }), maxWidth: 720)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .panel(padding: 22)

                optionsPanel(pairs: pairs, usePairs: usePairs, focus: focus, canStart: canStart)
                    .frame(width: 300)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Key sources

    @ViewBuilder private func difficultSection(_ difficult: [(key: String, stat: KeyStat)]) -> some View {
        if difficult.isEmpty {
            Text("No difficult keys yet. Complete a few lessons or a typing test, and keys you miss often will appear here.")
                .font(.system(size: 14))
                .foregroundStyle(theme.palette.textSecondary)
        } else {
            // Up to 8 keys; they wrap onto a second row in the narrow column.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8, alignment: .top)],
                      alignment: .leading, spacing: 8) {
                ForEach(difficult, id: \.key) { item in
                    VStack(spacing: 4) {
                        KeyCap(text: item.key)
                        Text("\(Int((item.stat.missRate * 100).rounded()))% missed")
                            .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        if let rating = KeyRating.rating(for: item.stat) {
                            RatingTag(rating: rating)
                        }
                    }
                }
            }
        }
        ratingSummary
        Text("Miss rate by key").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
        KeyboardView(layout: model.layout, mode: .heatmap(store.data.keyStats), maxWidth: 720)
        HeatmapLegend()
    }

    /// How many keys fall into each rating, for keys with enough presses to rate.
    @ViewBuilder private var ratingSummary: some View {
        let ratings = store.data.keyStats.values.compactMap(KeyRating.rating(for:))
        if !ratings.isEmpty {
            let count = { (r: KeyRating) in ratings.filter { $0 == r }.count }
            HStack(spacing: 14) {
                Text("Key ratings").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                ForEach([KeyRating.ok, .difficult, .problematic], id: \.self) { r in
                    HStack(spacing: 5) {
                        RatingTag(rating: r)
                        Text("\(count(r))").font(.system(size: 13, weight: .medium)).monospacedDigit()
                            .foregroundStyle(theme.palette.textPrimary)
                    }
                }
            }
            .help("Keys pressed at least \(KeyRating.minAttempts) times. Difficult: \(Int(KeyRating.difficultRate * 100))% or more missed. Problematic: \(Int(KeyRating.problematicRate * 100))% or more.")
        }
    }

    @ViewBuilder private func studiedSection(_ studied: [Character]) -> some View {
        if studied.isEmpty {
            Text("No keys studied yet. Start the Touch Typing or Junior course, and the keys from the lessons you reach will appear here.")
                .font(.system(size: 14))
                .foregroundStyle(theme.palette.textSecondary)
        } else {
            Text("Every key from the course lessons you've reached (\(studied.count) keys).")
                .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
            KeyboardView(layout: model.layout, mode: .picker(selected: Set(studied), onToggle: { _ in }), maxWidth: 720)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Options

    /// The options column (300 wide): exercise and length stacked, then the drill's toggles, with Start at the foot.
    private func optionsPanel(pairs: [String], usePairs: Bool, focus: [Character], canStart: Bool) -> some View {
        @Bindable var options = options
        let exercise = options.exercise
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Exercise").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                Picker("Exercise", selection: $options.exercise) {
                    ForEach(ReviewExercise.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 240)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Length").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                Picker("Length", selection: $options.length) {
                    ForEach(ReviewLength.allCases) { l in
                        Text(exercise == .game ? DurationText.seconds(l.gameSeconds) : l.title).tag(l)
                    }
                }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 240)
            }

            if exercise == .drill {
                Toggle("Include words that use these keys", isOn: $options.wordsToo)
                    .toggleStyle(.switch)
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if options.wordsToo {
                    Picker("Word list", selection: $options.wordTheme) {
                        ForEach(WordTheme.allCases) { Text($0.title).tag($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 16)
                    .foregroundStyle(theme.palette.textPrimary)
                }
                // Studied keys: sentences only from those letters, which takes most of the keyboard.
                let crazyPossible = options.source != .studied || focus.isEmpty
                    || CrazySentences.canBuild(wordLetters: Set(focus), layout: model.layout, language: settings.typingLanguage)
                Toggle("Add crazy sentences (silly sentences full of these keys)",
                       isOn: Binding(get: { options.crazy && crazyPossible }, set: { options.crazy = $0 }))
                    .toggleStyle(.switch)
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .disabled(!crazyPossible)
                if !crazyPossible {
                    Text("Crazy sentences need more of the keyboard. Keep going with the course.")
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 16)
                }
                if options.source == .difficult && !pairs.isEmpty {
                    Toggle("Also practise my difficult letter pairs: \(pairs.joined(separator: " "))", isOn: $options.pairsToo)
                        .toggleStyle(.switch)
                        .foregroundStyle(theme.palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("A Bubble Pop round where the review keys come up most. Escaped bubbles don't end the round.")
                    .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button {
                // Studied keys: words only from those keys, so nothing untaught turns up.
                model.startReview(keys: focus, wordsToo: options.wordsToo, pairs: usePairs ? pairs : [],
                                  length: options.length, theme: options.wordTheme, crazy: options.crazy,
                                  exercise: exercise, wordLetters: options.source == .studied ? Set(focus) : nil,
                                  language: settings.typingLanguage)
            } label: {
                Label("Start review", systemImage: "play.fill")
            }
            .buttonStyle(AccentButtonStyle())
            .disabled(!canStart || (exercise == .game && focus.isEmpty))
            .opacity(!canStart || (exercise == .game && focus.isEmpty) ? 0.5 : 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel(padding: 22)
    }
}

/// A small label for a key rating, with an icon so it doesn't depend on colour alone.
struct RatingTag: View {
    @Environment(\.theme) private var theme
    let rating: KeyRating

    var body: some View {
        Label(rating.title, systemImage: symbol)
            .font(.system(size: 10, weight: .semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(color)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(color.opacity(0.12), in: Capsule())
    }

    private var symbol: String {
        switch rating {
        case .ok: return "checkmark"
        case .difficult: return "exclamationmark"
        case .problematic: return "exclamationmark.2"
        }
    }

    private var color: Color {
        switch rating {
        case .ok: return theme.palette.success
        case .difficult: return theme.palette.warning
        case .problematic: return theme.palette.error
        }
    }
}

struct HeatmapLegend: View {
    @Environment(\.theme) private var theme

    var body: some View {
        // One line where there's room (Statistics); two lines in the Review page's narrower column.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                scale
                Text(verbatim: "·").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                note
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) { scale }
                note
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var scale: some View {
        Text("0%").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
        LinearGradient(colors: Heatmap.legendStops(dark: theme.palette.isDark), startPoint: .leading, endPoint: .trailing)
            .frame(width: 180, height: 10)
            .clipShape(Capsule())
        Text("\(Int(Heatmap.maxRate * 100))%+ of presses missed").font(.system(size: 11))
            .foregroundStyle(theme.palette.textSecondary)
    }

    private var note: some View {
        Text("Keys with fewer than 5 presses stay plain").font(.system(size: 11))
            .foregroundStyle(theme.palette.textSecondary)
    }
}

/// Legend for the key-speed keyboard: pale keys take your usual time, dark keys twice as long.
struct SpeedLegend: View {
    @Environment(\.theme) private var theme
    let usual: Double?

    var body: some View {
        HStack(spacing: 10) {
            Text("Usual").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            LinearGradient(colors: SpeedScale.legendStops(dark: theme.palette.isDark), startPoint: .leading, endPoint: .trailing)
                .frame(width: 180, height: 10)
                .clipShape(Capsule())
            Text("Twice as long").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
            if let usual {
                Text("· Your usual time per key: \(Int((usual * 1000).rounded())) ms").font(.system(size: 11))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Text("· Keys with fewer than 5 presses stay plain").font(.system(size: 11))
                .foregroundStyle(theme.palette.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}
