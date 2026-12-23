import TypingTutorCore
import SwiftUI

struct LessonsView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    /// The chosen course, or the touch course if the typing language doesn't offer it (Accents in English).
    private var course: Course {
        let available = Course.available(for: settings.typingLanguage)
        return available.first { $0.id == settings.course } ?? .touch
    }

    var body: some View {
        if settings.myCourses {
            // My Courses draws the page header itself: its course pop-up and "New course" sit in the header.
            CustomCoursesView()
                .padding(24)
        } else {
            courseBody
        }
    }

    private var courseBody: some View {
        let course = course
        // Sized to fit the window's minimum without a page scroll: only the lesson list (a list) and the book's
        // chapter list scroll.
        return VStack(alignment: .leading, spacing: 14) {
            CourseHeader(title: course.title, subtitle: headerText(course)) {
                // Copies this built-in course into My Courses, to change it there.
                CopyCourseButton(courseID: course.id)
                if let next = store.nextExercise(in: course.id) {
                    Button {
                        model.selectedLesson = next.lesson
                        model.startLesson(course.id, next.lesson, next.kind, settings: settings, store: store)
                    } label: {
                        Label(store.completedCount(course: course.id, lesson: 0) == 0 && next.lesson == 0
                              ? "Start the course" : "Continue course", systemImage: "play.fill")
                    }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
                }
            }

            if course.usesKeypad {
                notice("This course is typed on the numeric keypad, so it needs a keyboard with a number pad.",
                       symbol: "number.square")
            } else {
                LayoutNotice()
                if course.id == .junior {
                    notice("For ages 10–13: the same keys as the Touch Typing Course in shorter lessons, with easier checks and a Bubble Pop round to finish each lesson.",
                           symbol: "backpack")
                }
                if course.id == .boost && BoostCourse.focus(store.difficultKeys().compactMap(\.key.first), layout: model.layout).isEmpty {
                    notice("No difficult keys stand out yet, so the drills use the common words as they come. After a few lessons or tests, this course aims at the keys you miss most.",
                           symbol: "info.circle")
                }
                if course.id == .speed && store.courseProgress < 0.7 {
                    notice("Speed Building uses every letter, capitals and punctuation. It works best after most of the Touch Typing Course.",
                           symbol: "info.circle")
                }
            }

            HStack(alignment: .top, spacing: 16) {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(course.lessons) { lesson in
                            LessonRow(course: course, lesson: lesson, selected: selectedLesson == lesson.id)
                                .onTapGesture { model.selectedLesson = lesson.id }
                        }
                        if course.id == .reading, let book {
                            BookRow(book: book, selected: showsBook)
                                .onTapGesture { model.selectedLesson = course.lessons.count }
                        }
                    }
                    .padding(10)
                }
                .frame(width: 280)
                .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))

                if showsBook, let book {
                    BookPanel(book: book)
                } else {
                    LessonDetail(course: course, lesson: course.lessons[selectedLesson])
                }
            }
        }
        .padding(24)
        .onAppear(perform: selectNextLesson)
        .onChange(of: settings.course) { _, _ in selectNextLesson() }
    }

    /// The selected lesson, clamped to this course (courses have different lesson counts).
    private var selectedLesson: Int { min(max(0, model.selectedLesson), course.lessons.count - 1) }

    /// The Reading course lists its book after the levels, as one more row.
    private var showsBook: Bool { course.id == .reading && book != nil && model.selectedLesson == course.lessons.count }

    private var book: Book? { Book.forLanguage(settings.typingLanguage) }

    private func selectNextLesson() {
        model.selectedLesson = store.nextExercise(in: settings.course)?.lesson ?? 0
    }

    /// "13 lessons · Layout: U.S. · Goal: Standard (94% accuracy) · Studied 1 hr, 5 min of about 3 hr, 15 min ·
    /// About 2 hr, 10 min left", or "… · Course done" once every exercise is.
    private func headerText(_ course: Course) -> String {
        var parts = [String(localized: "\(course.lessons.count) lessons"), String(localized: "Layout: \(model.layout.name)"),
                     goalText(course)]
        let seconds = store.timeStudied(course: course.id)
        // The estimate: every lesson at the length set in Settings.
        let minutes = Double(course.lessons.count) * settings.lessonLength.minutesPerLesson
        let total = DurationText.minutes(minutes)
        if seconds >= 60 {
            parts.append(String(localized: "Studied \(DurationText.minutes(seconds / 60)) of about \(total)"))
        } else {
            parts.append(String(localized: "About \(total) in all"))
        }
        // What's left: the share of exercises not done yet, so it never goes below zero for a slower learner.
        let exercises = store.exercisesDone(course: course.id)
        let left = StudyTime.minutesLeft(estimate: minutes, done: exercises.done, total: exercises.total, studied: seconds / 60)
        if left <= 0 {
            parts.append(String(localized: "Course done"))
        } else if exercises.done > 0 || seconds >= 60 {
            parts.append(String(localized: "About \(DurationText.minutes(left)) left"))
        }
        return parts.joined(separator: " · ")
    }

    /// "Goal: Standard (94% accuracy)", or the junior course's easier check when it is lower.
    private func goalText(_ course: Course) -> String {
        guard settings.goal.hasGoals else { return String(localized: "No goals") }
        let required = course.requiredAccuracy(goal: settings.goal.accuracy)
        if required < settings.goal.accuracy { return String(localized: "Junior checks: \(Int(required))% accuracy") }
        return String(localized: "Goal: \(settings.goal.label) (\(Int(required))% accuracy)")
    }

        private func notice(_ text: LocalizedStringKey, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.system(size: 13))
            .foregroundStyle(theme.palette.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// The Reading course's book, listed after its levels.
private struct BookRow: View {
    @Environment(\.theme) private var theme
    @Environment(DataStore.self) private var store
    let book: Book
    let selected: Bool

    var body: some View {
        let read = store.pagesRead(of: book)
        let total = book.pageCount
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(theme.palette.grid, lineWidth: 4)
                Circle().trim(from: 0, to: Double(read) / Double(max(total, 1)))
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "text.book.closed").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: book.title).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Book · \(read) of \(total) pages").font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(selected ? theme.accent.opacity(0.12) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(selected ? theme.accent.opacity(0.6) : .clear))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct LessonRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(AppSettings.self) private var settings
    let course: Course
    let lesson: LessonPlan
    let selected: Bool

    var body: some View {
        let done = store.completedCount(course: course.id, lesson: lesson.id)
        let total = course.exercises.count
        let unlocked = model.isUnlocked(course: course.id, lesson: lesson.id, store: store, settings: settings)
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(theme.palette.grid, lineWidth: 4)
                Circle().trim(from: 0, to: Double(done) / Double(total))
                    .stroke(theme.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if !unlocked {
                    Image(systemName: "lock.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                } else if done == total {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(theme.accent)
                } else {
                    Text("\(lesson.id + 1)").font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                }
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.palette.textPrimary)
                Text(keysSummary).font(.system(size: 12, design: .monospaced)).foregroundStyle(theme.palette.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .opacity(unlocked ? 1 : 0.6)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(selected ? theme.accent.opacity(0.12) : .clear))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(selected ? theme.accent.opacity(0.6) : .clear))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(unlocked ? "" : "Locked")
    }

    private var keysSummary: String {
        let chars = course.newCharacters(lesson: lesson.id, layout: model.layout, language: settings.typingLanguage)
        switch course.id {
        case .speed:
            if lesson.addsCapitals { return String(localized: "Capitals , .") }
            if chars.isEmpty { return settings.typingLanguage.commonWords.prefix(5).joined(separator: " ") + " …" }
            return chars.map(String.init).joined(separator: " ")
        case .accents:
            return chars.isEmpty ? String(localized: "Every accent") : chars.map(String.init).joined(separator: " ")
        case .reading:
            return ReadingCourse.passages(level: lesson.id, language: settings.typingLanguage).map(\.title).joined(separator: " · ")
        case .boost:
            return BoostCourse.words(lesson: lesson.id, language: settings.typingLanguage).prefix(6).joined(separator: " ") + " …"
        default:
            if lesson.addsCapitals { return String(localized: "Shift + letters") }
            if lesson.addsShiftedSymbols { return String(chars.prefix(14)).map(String.init).joined(separator: " ") }
            return chars.map(String.init).joined(separator: " ")
        }
    }
}

private struct LessonDetail: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let course: Course
    let lesson: LessonPlan

    private func lessonCheckText(course: Course, lesson: LessonPlan) -> Text {
        guard let rules = course.checkRules(lesson: lesson.id, goal: settings.goal) else {
            return Text("Lesson check: no goals set, so finishing it completes the lesson")
        }
        let speed = "\(settings.formatSpeed(rules.speed)) \(settings.speedUnit.label)"
        let accuracy = Int(rules.accuracy)
        return settings.rhythmInChecks
            ? Text("Lesson check: \(speed) and \(accuracy)% accuracy, with an even rhythm")
            : Text("Lesson check: \(speed) and \(accuracy)% accuracy")
    }

    var body: some View {
        // The Boost course has no new keys; it shows the learner's difficult keys instead.
        let newChars = course.id == .boost
            ? BoostCourse.focus(store.difficultKeys().compactMap(\.key.first), layout: model.layout)
            : course.newCharacters(lesson: lesson.id, layout: model.layout, language: settings.typingLanguage)
        let unlocked = model.isUnlocked(course: course.id, lesson: lesson.id, store: store, settings: settings)
        // Nothing here scrolls: the keyboard takes the height left over (at least `minKeyboardHeight`), the tip
        // opens from the title line, and "Before you start" folds into a bar when the full card doesn't fit.
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(course.shortTitle) \(lesson.id + 1)").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
                    Spacer(minLength: 8)
                    LessonTipButton(tip: TypingTips.tip(course: course.id, lesson: lesson.id))
                }
                Text(lesson.title).font(.system(size: 22, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(lesson.summary).font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                lessonCheckText(course: course, lesson: lesson)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Label { timeText } icon: { Image(systemName: "clock") }
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The first lesson starts with how to sit and where the hands go, until its first exercise is done.
            if [.touch, .junior].contains(course.id), lesson.id == 0, store.completedCount(course: course.id, lesson: 0) == 0 {
                ViewThatFits(in: .vertical) {
                    GettingReadyCard()
                    GettingReadyBar()
                }
                .layoutPriority(1)
            }

            if !newChars.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Text(course.id == .speed ? "Focus keys" : course.id == .boost ? "Your difficult keys" : "New keys")
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 96, alignment: .leading)
                    if course.usesKeypad {
                        NumpadView(layout: model.layout, mode: .display(highlight: Set(newChars)), maxWidth: 160)
                            .frame(minHeight: Self.minKeyboardHeight + 24)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        KeyboardView(layout: model.layout,
                                     mode: .display(highlight: Set(newChars.map { Character($0.lowercased()) })),
                                     maxWidth: 560)
                            .frame(minHeight: Self.minKeyboardHeight)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            if !unlocked {
                Label("Pass the \(course.shortTitle) \(lesson.id) check to open this lesson.", systemImage: "lock.fill")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 5) {
                ForEach(Array(course.exercises.enumerated()), id: \.element) { index, kind in
                    ExerciseRow(course: course, lesson: lesson.id, kind: kind, index: index)
                }
            }
            .disabled(!unlocked)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
    }

    /// The smallest the "New keys" keyboard gets when the window is at its minimum size.
    static let minKeyboardHeight: CGFloat = 56

    /// The lesson's time: "Studied 12 min of about 15 min · About 5 min left", "About 15 min", or "Lesson done".
    /// The estimate is the lesson length from Settings; what's left is its share of the exercises not done yet.
    private var timeText: Text {
        let estimate = settings.lessonLength.minutesPerLesson
        let done = store.completedCount(course: course.id, lesson: lesson.id)
        let seconds = store.timeStudied(course: course.id, lesson: lesson.id)
        let left = StudyTime.minutesLeft(estimate: estimate, done: done, total: course.exercises.count, studied: seconds / 60)
        let studied = DurationText.minutes(seconds / 60)
        let total = DurationText.minutes(estimate)
        if left <= 0 {
            return seconds >= 60 ? Text("Lesson done · studied \(studied)") : Text("Lesson done")
        }
        let remaining = DurationText.minutes(left)
        if seconds >= 60 { return Text("Studied \(studied) of about \(total) · About \(remaining) left") }
        if done > 0 { return Text("About \(total) in all · About \(remaining) left") }
        return Text("About \(total)")
    }
}

/// The lesson's tip as a link in the title line; the tip opens in a popover, with "All tips" for every tip.
private struct LessonTipButton: View {
    @Environment(\.theme) private var theme
    let tip: TypingTip
    @Local private var showing = false
    @Local private var showAll = false

    var body: some View {
        Button { showing = true } label: {
            Label { Text("Tip: \(tip.title)") } icon: { Image(systemName: "lightbulb") }
        }
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(theme.accent)
        .help(tip.body)
        .popover(isPresented: $showing, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Label { Text("Tip: \(tip.title)") } icon: { Image(systemName: "lightbulb").foregroundStyle(theme.accent) }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.palette.textPrimary)
                Text(verbatim: tip.body).font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("All tips") {
                        showing = false
                        showAll = true
                    }
                }
            }
            .padding(16)
            .frame(width: 340)
        }
        .sheet(isPresented: $showAll) { TipsSheet() }
    }
}

/// "Before you start" folded into one bar, for when the full card doesn't fit; the card opens in a popover.
private struct GettingReadyBar: View {
    @Environment(\.theme) private var theme
    @Local private var showing = false

    var body: some View {
        Button { showing = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "checklist").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.accent)
                Text("Before you start").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(theme.accent.opacity(0.35)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(TypingTips.gettingReady.map(\.title).joined(separator: " · "))
        .popover(isPresented: $showing, arrowEdge: .bottom) {
            GettingReadyCard()
                .frame(width: 520)
                .padding(12)
        }
    }
}

private struct ExerciseRow: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let course: Course
    let lesson: Int
    let kind: ExerciseKind
    let index: Int
    @Local private var hovering = false

    var body: some View {
        let done = store.isComplete(ExerciseRef(course: course.id, lesson: lesson, kind: kind))
        Button {
            model.startLesson(course.id, lesson, kind, settings: settings, store: store)
        } label: {
            // One line: the name, then what it's for (wrapping onto a second line rather than being cut off).
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : kind.symbol)
                    .font(.system(size: 15))
                    .foregroundStyle(done ? theme.palette.success : theme.accent)
                    .frame(width: 22)
                Text("\(index + 1). \(course.title(for: kind))").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.palette.textPrimary)
                    .fixedSize()
                Group {
                    if course.id == .reading, let passage = ReadingCourse.passage(level: lesson, kind: kind, language: settings.typingLanguage) {
                        Text("\(passage.title) · \(passage.wordCount) words")
                    } else {
                        Text(course.objective(for: kind))
                    }
                }
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(done ? "Done" : "Start")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(done ? theme.palette.textSecondary : theme.accent)
                    .fixedSize()
                Image(systemName: "chevron.forward").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(hovering ? theme.accent.opacity(0.08) : theme.palette.raised))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private extension LessonLength {
    /// The minutes a lesson takes at this length, as its title says.
    var minutesPerLesson: Double {
        switch self {
        case .standard: return 15
        case .longer: return 20
        case .longest: return 25
        }
    }
}
