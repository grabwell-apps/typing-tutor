import TypingTutorCore
import SwiftUI

/// What the Lessons page shows: a built-in course or the user's own courses.
enum CourseChoice: Hashable {
    case course(CourseID)
    case mine
}

extension AppSettings {
    var courseChoice: CourseChoice {
        get { myCourses ? .mine : .course(course) }
        set {
            switch newValue {
            case .course(let id): course = id // also leaves My Courses
            case .mine: myCourses = true
            }
        }
    }
}

/// The Lessons page header: the course's name is a menu for changing course, with "Browse all courses…" for a
/// page that describes each one.
struct CourseHeader<Trailing: View>: View {
    @Environment(\.theme) private var theme
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                CourseMenu(title: title)
                Text(verbatim: subtitle).font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            trailing
        }
    }
}

extension CourseHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// The course name with a chevron; clicking it lists every course, the current one ticked.
private struct CourseMenu: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let title: String
    @Local private var browsing = false
    @Local private var hovering = false

    var body: some View {
        @Bindable var settings = settings
        Menu {
            Picker(selection: $settings.courseChoice) {
                ForEach(Course.available(for: settings.typingLanguage)) { course in
                    Label(Self.menuTitle(course, store: store), systemImage: course.symbol)
                        .tag(CourseChoice.course(course.id))
                }
                Label(String(localized: "My Courses"), systemImage: "square.and.pencil").tag(CourseChoice.mine)
            } label: {
                Text("Course")
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Button("Browse all courses…") { browsing = true }
        } label: {
            HStack(spacing: 8) {
                Text(verbatim: title).font(.system(size: 26, weight: .bold))
                Image(systemName: "chevron.down.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(hovering ? theme.accent : theme.palette.textSecondary)
            }
            .foregroundStyle(theme.palette.textPrimary)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { hovering = $0 }
        .help("Change course")
        .accessibilityLabel(Text("Course: \(title)"))
        .accessibilityHint(Text("Change course"))
        .sheet(isPresented: $browsing) { AllCoursesSheet() }
    }

    /// "Touch Typing — 13 lessons · 20% done".
    static func menuTitle(_ course: Course, store: DataStore) -> String {
        let progress = store.progress(of: course.id)
        let detail = String(localized: "\(course.lessons.count) lessons · \(Int(progress * 100))% done")
        return course.tabTitle + " — " + detail
    }
}

/// Every course with what it's for and how far the user has got; picking one opens it.
struct AllCoursesSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("All courses").font(.system(size: 20, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Course.available(for: settings.typingLanguage)) { course in
                    let progress = store.progress(of: course.id)
                    card(title: course.title, summary: course.summary, symbol: course.symbol,
                         detail: String(localized: "\(course.lessons.count) lessons · \(Int(progress * 100))% done"),
                         progress: progress, choice: .course(course.id))
                }
                card(title: String(localized: "My Courses"),
                     summary: String(localized: "Lessons you write yourself, or import from a course file."),
                     symbol: "square.and.pencil",
                     detail: String(localized: "\(store.data.customCourses.count) courses"), progress: nil, choice: .mine)
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 760)
        .fixedSize(horizontal: false, vertical: true)
        .background(theme.palette.background)
    }

    private func card(title: String, summary: String, symbol: String, detail: String, progress: Double?,
                      choice: CourseChoice) -> some View {
        let selected = settings.courseChoice == choice
        return Button {
            settings.courseChoice = choice
            dismiss()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(theme.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(verbatim: title).font(.system(size: 14, weight: .semibold))
                        Spacer(minLength: 4)
                        if selected {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.accent)
                                .accessibilityLabel(Text("Current course"))
                        }
                    }
                    Text(verbatim: summary)
                        .font(.system(size: 12))
                        .foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 2)
                    Text(verbatim: detail).font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                    if let progress { ProgressView(value: progress).tint(theme.accent) }
                }
            }
            .foregroundStyle(theme.palette.textPrimary)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? theme.accent : theme.palette.panelStroke, lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
