import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// A course to select when My Courses next opens: set by "Copy to My Courses" on a built-in course's page.
enum CustomCourseSelection {
    static var pending: UUID?
}

/// The user's own courses: the page header picks the course (a pop-up menu) and makes or imports one; the selected
/// course's editor fills the page. The pop-up replaces a side list, so the editor has the full width.
struct CustomCoursesView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Local private var importMessage: String?

    var body: some View {
        let courses = store.data.customCourses
        let current = courses.first(where: { $0.id == model.customCourseSelection }) ?? courses.first
        VStack(alignment: .leading, spacing: 14) {
            CourseHeader(title: String(localized: "My Courses"),
                         subtitle: String(localized: "Lessons you write yourself, or import from a course file.")) {
                HStack(spacing: 10) {
                    if !courses.isEmpty { coursePicker(courses, current: current) }
                    newCourseMenu
                }
            }

            if let importMessage {
                Label(importMessage, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12)).foregroundStyle(theme.palette.error)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let course = current {
                CourseEditor(course: course) { model.customCourseSelection = nil }
                    .id(course.id)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "square.and.pencil").font(.system(size: 34)).foregroundStyle(theme.accent)
                    Text("Write your own lessons").font(.system(size: 17, weight: .semibold))
                    Text("A lesson is a series of steps: instructions, new keys, key drills, texts to type and a lesson check. Start from scratch, copy a built-in course, or import a course file.")
                        .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                        .multilineTextAlignment(.center).frame(maxWidth: 440)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        newCourseButton
                        copyCourseMenu
                        importButton
                    }
                    .padding(.top, 6)
                    Text("No courses yet. Make one, copy a built-in course, or import a course file or a text file.")
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        .multilineTextAlignment(.center).frame(maxWidth: 440)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(theme.palette.textPrimary)
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
            }
        }
        .onAppear {
            if let pending = CustomCourseSelection.pending {
                model.customCourseSelection = pending
                CustomCourseSelection.pending = nil
            }
        }
    }

    // MARK: - Header controls

    /// The course being edited; the menu lists every course with its lessons and how many are done.
    private func coursePicker(_ courses: [CustomCourse], current: CustomCourse?) -> some View {
        let title = current.map { $0.title.isEmpty ? String(localized: "My course") : $0.title } ?? ""
        return Menu {
            Picker(selection: Binding(get: { current?.id }, set: { model.customCourseSelection = $0 })) {
                ForEach(courses) { course in
                    Text(verbatim: Self.menuTitle(course, store: store)).tag(Optional(course.id))
                }
            } label: {
                Text("Course")
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label { Text(verbatim: title) } icon: { Image(systemName: "square.and.pencil") }
        }
        .frame(maxWidth: 240)
        .help("Change course")
        .accessibilityLabel(Text("Course: \(title)"))
    }

    /// "My course — 5 lessons · 2 done".
    static func menuTitle(_ course: CustomCourse, store: DataStore) -> String {
        let done = course.lessons.filter { store.isComplete($0, of: course) }.count
        return course.title + " — " + String(localized: "\(course.lessons.count) lessons · \(done) done")
    }

    /// "New course" makes an empty course; its menu copies a built-in course or imports a file.
    private var newCourseMenu: some View {
        Menu {
            copyCourseItems
            Button { importCourse() } label: { Label("Import…", systemImage: "square.and.arrow.down") }
        } label: {
            Label("New course", systemImage: "plus")
        } primaryAction: {
            newCourse()
        }
        .fixedSize()
    }

    private var newCourseButton: some View {
        Button { newCourse() } label: { Label("New course", systemImage: "plus") }
    }

    private var copyCourseMenu: some View {
        copyCourseItems
            .fixedSize()
            .help("Copies a built-in course's lessons, drills and checks, to change them here.")
    }

    private var copyCourseItems: some View {
        Menu {
            ForEach(Course.available(for: settings.typingLanguage)) { course in
                Button(course.tabTitle) {
                    let copy = CopyCourseButton.makeCopy(of: course.id, model: model, settings: settings, store: store)
                    model.customCourseSelection = copy.id
                }
            }
        } label: {
            Label("New course from a built-in course", systemImage: "doc.on.doc")
        }
    }

    private var importButton: some View {
        Button { importCourse() } label: { Label("Import…", systemImage: "square.and.arrow.down") }
    }

    private func newCourse() {
        let course = CustomCourse(title: String(localized: "My course"),
                                  lessons: [CustomLesson(title: String(localized: "Lesson 1"))])
        store.saveCustomCourse(course)
        model.customCourseSelection = course.id
    }

    private func importCourse() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json, .plainText]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        importMessage = nil
        do {
            let data = try Data(contentsOf: url)
            let course = try CustomCourseFile.importCourse(data, fileName: url.lastPathComponent)
            store.saveCustomCourse(course)
            model.customCourseSelection = course.id
        } catch CustomCourseFile.ImportError.tooLarge {
            importMessage = String(localized: "That file is too large for a course.")
        } catch CustomCourseFile.ImportError.newerVersion {
            importMessage = String(localized: "That course was made by a newer version of Grabwell Typing Tutor.")
        } catch CustomCourseFile.ImportError.empty {
            importMessage = String(localized: "That file has no lessons to type.")
        } catch {
            importMessage = String(localized: "Couldn't read that file as a course or as text.")
        }
    }
}

/// "Copy to My Courses" for a built-in course's page: makes an editable copy on the current keyboard and in the
/// current typing language, then opens it in My Courses.
struct CopyCourseButton: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let courseID: CourseID

    var body: some View {
        Button {
            let copy = Self.makeCopy(of: courseID, model: model, settings: settings, store: store)
            CustomCourseSelection.pending = copy.id
            settings.myCourses = true
        } label: {
            Label("Copy to My Courses", systemImage: "doc.on.doc")
        }
        .buttonStyle(AccentButtonStyle(prominent: false))
        .help("Make a copy of this course in My Courses, to change its lessons.")
    }

    /// Saves a copy of a built-in course in My Courses, titled "<course> (my copy)".
    @discardableResult
    static func makeCopy(of id: CourseID, model: AppModel, settings: AppSettings, store: DataStore) -> CustomCourse {
        let copy = CustomCourse.copy(of: id, layout: model.layout, language: settings.typingLanguage, goal: settings.goal)
        store.saveCustomCourse(copy)
        return copy
    }
}
