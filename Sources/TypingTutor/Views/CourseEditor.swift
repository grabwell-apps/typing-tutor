import TypingTutorCore
import SwiftUI
import UniformTypeIdentifiers

/// Edits one of the user's courses: the course's details, a list of its lessons, and the selected lesson with its
/// steps. Changes are saved shortly after each edit.
struct CourseEditor: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Local private var draft: CustomCourse
    @Local private var selectedLesson: UUID?
    @Local private var showDetails = false
    @Local private var keyCheck: KeyCheckReport?
    @Local private var saveTask: Task<Void, Never>?
    @Local private var confirmDelete = false
    @Local private var confirmReset = false
    var onDelete: () -> Void

    init(course: CustomCourse, onDelete: @escaping () -> Void) {
        _draft = Local(wrappedValue: course)
        _selectedLesson = Local(wrappedValue: course.lessons.first?.id)
        self.onDelete = onDelete
    }

    private var selectedIndex: Int? {
        draft.lessons.firstIndex { $0.id == selectedLesson } ?? (draft.lessons.isEmpty ? nil : 0)
    }

    var body: some View {
        // Fits the main window's minimum (about 780 wide inside the panel) without scrolling as a whole: only the
        // lesson list and the selected lesson's step list scroll.
        VStack(alignment: .leading, spacing: 12) {
            header
            HStack(alignment: .top, spacing: 14) {
                lessonList
                    .frame(width: 220)
                    .frame(maxHeight: .infinity, alignment: .top)
                if let index = selectedIndex {
                    LessonEditor(lesson: lessonBinding(draft.lessons[index].id), course: draft, index: index,
                                 run: { step, preview, single in run(lesson: index, step: step, preview: preview, single: single) })
                        .id(draft.lessons[index].id)
                } else {
                    Text("Add a lesson to start.")
                        .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(theme.palette.panelStroke))
        .onChange(of: draft) { _, newValue in scheduleSave(newValue) }
        .onDisappear { saveNow() }
        .sheet(isPresented: $showDetails) { CourseDetailsSheet(course: $draft) }
        .sheet(item: $keyCheck) { report in
            KeyCheckSheet(report: report) { lessonIndex in
                if draft.lessons.indices.contains(lessonIndex) { selectedLesson = draft.lessons[lessonIndex].id }
            }
        }
        .confirmationDialog("Delete “\(draft.title)”?", isPresented: $confirmDelete) {
            Button("Delete course", role: .destructive) {
                saveTask?.cancel()
                store.removeCustomCourse(id: draft.id)
                onDelete()
            }
        } message: {
            Text("Its lessons and progress are removed. This can't be undone.")
        }
        .confirmationDialog("Start “\(draft.title)” again?", isPresented: $confirmReset) {
            Button("Reset progress", role: .destructive) { store.resetProgress(of: draft) }
        } message: {
            Text("Every lesson and step is marked not done. Your sessions stay in Statistics.")
        }
    }

    // MARK: - Header

    /// The course name on its own line, a line about the course, then the course's buttons on a row of their own,
    /// so the name keeps the full width.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Course name", text: $draft.title)
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(theme.palette.textPrimary)
            Text(verbatim: detailsLine)
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let keyboard = draft.keyboard, !model.layout.id.isEmpty, keyboard.id != model.layout.id {
                Label("This course is written for the \(keyboard.name) keyboard. You're using \(model.layout.name).",
                      systemImage: "keyboard.badge.exclamationmark")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .center, spacing: 10) {
                Button { showDetails = true } label: { Label("Details…", systemImage: "slider.horizontal.3") }
                    .help("Description, keyboard, language, lesson time and goals")
                Button { checkKeys() } label: { Label("Check keys", systemImage: "checklist") }
                    .help("Checks that every drill and check uses only keys introduced so far.")
                Menu {
                    Button("Print…") { saveNow(); CoursePlanPrinter.print(draft) }
                    Button("Save as PDF…") { saveNow(); CoursePlanPrinter.savePDF(draft) }
                } label: {
                    Label("Lesson plan", systemImage: "printer")
                }
                .fixedSize()
                .help("Print the course plan, with each lesson's steps and teacher notes.")
                Menu {
                    Button("Export…") { exportCourse() }
                    Button("Reset progress…") { confirmReset = true }
                    Divider()
                    Button("Delete course…", role: .destructive) { confirmDelete = true }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .fixedSize()
                Spacer(minLength: 8)
                Button {
                    saveNow()
                    model.continueCustomCourse(draft, store: store, settings: settings)
                } label: {
                    Label(!store.hasStarted(draft) ? "Start the course"
                          : store.nextStep(in: draft) == nil ? "Start again" : "Continue course", systemImage: "play.fill")
                }
                .buttonStyle(AccentButtonStyle())
                .disabled(!draft.lessons.indices.contains { draft.firstUsableStep(lesson: $0) != nil })
            }
            .padding(.top, 2)
        }
    }

    /// "1 step · about 2 min"; the time only once the steps have something to type.
    static func stepsLine(count: Int, minutes: Int) -> String {
        let steps = count == 1 ? String(localized: "1 step") : String(localized: "\(count) steps")
        return minutes > 0 ? String(localized: "\(steps) · about \(minutes) min") : steps
    }

    /// "Home row first. · U.S. keyboard · English · 10 min lessons"
    private var detailsLine: String {
        var parts: [String] = []
        let summary = draft.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty { parts.append(summary.replacingOccurrences(of: "\n", with: " ")) }
        parts.append(draft.keyboard.map { String(localized: "\($0.name) keyboard") } ?? String(localized: "Any keyboard"))
        parts.append(draft.language?.name ?? String(localized: "Typing language from Settings"))
        parts.append(String(localized: "\(draft.lessonMinutes) min lessons"))
        return parts.joined(separator: " · ")
    }

    // MARK: - Lessons

    private var lessonList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lessons").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(Array(draft.lessons.enumerated()), id: \.element.id) { index, lesson in
                        lessonRow(index: index, lesson: lesson)
                    }
                }
            }
            HStack(spacing: 6) {
                Button {
                    let lesson = CustomLesson(title: String(localized: "Lesson \(draft.lessons.count + 1)"))
                    let at = selectedIndex.map { $0 + 1 } ?? draft.lessons.count
                    draft.lessons.insert(lesson, at: at)
                    selectedLesson = lesson.id
                } label: { Label("Add lesson", systemImage: "plus") }
                Spacer()
                if let index = selectedIndex {
                    Button { moveLesson(index, by: -1) } label: { Image(systemName: "chevron.up") }
                        .buttonStyle(.borderless).disabled(index == 0).help("Move up")
                    Button { moveLesson(index, by: 1) } label: { Image(systemName: "chevron.down") }
                        .buttonStyle(.borderless).disabled(index == draft.lessons.count - 1).help("Move down")
                    Button { duplicateLesson(index) } label: { Image(systemName: "plus.square.on.square") }
                        .buttonStyle(.borderless).help("Duplicate")
                    Button { removeLesson(index) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless).disabled(draft.lessons.count == 1).help("Remove lesson")
                }
            }
            .font(.system(size: 12))
        }
        .padding(10)
        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func lessonRow(index: Int, lesson: CustomLesson) -> some View {
        let selected = index == selectedIndex
        let done = store.isComplete(lesson, of: draft)
        let minutes = TypingTime.roundedMinutes(draft.estimatedMinutes(lesson: index))
        return HStack(spacing: 8) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 13))
                .foregroundStyle(done ? theme.palette.success : theme.palette.textSecondary.opacity(0.5))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "\(index + 1). \(lesson.title)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.palette.textPrimary)
                    .lineLimit(1)
                Text(verbatim: Self.stepsLine(count: lesson.steps.count, minutes: minutes))
                    .font(.system(size: 11))
                    .foregroundStyle(theme.palette.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? theme.accent.opacity(0.14) : .clear))
        .contentShape(Rectangle())
        .onTapGesture { selectedLesson = lesson.id }
        .contextMenu {
            Button("Move up") { moveLesson(index, by: -1) }.disabled(index == 0)
            Button("Move down") { moveLesson(index, by: 1) }.disabled(index == draft.lessons.count - 1)
            Button("Duplicate") { duplicateLesson(index) }
            Divider()
            Button("Remove lesson", role: .destructive) { removeLesson(index) }.disabled(draft.lessons.count == 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private func lessonBinding(_ id: UUID) -> Binding<CustomLesson> {
        Binding(
            get: { draft.lessons.first { $0.id == id } ?? CustomLesson(title: "", steps: []) },
            set: { newValue in
                if let i = draft.lessons.firstIndex(where: { $0.id == id }) { draft.lessons[i] = newValue }
            })
    }

    private func moveLesson(_ index: Int, by offset: Int) {
        let target = index + offset
        guard draft.lessons.indices.contains(index), draft.lessons.indices.contains(target) else { return }
        draft.lessons.swapAt(index, target)
    }

    private func duplicateLesson(_ index: Int) {
        guard draft.lessons.indices.contains(index) else { return }
        var copy = draft.lessons[index]
        copy.id = UUID()
        copy.title = String(localized: "\(copy.title) (copy)")
        copy.steps = copy.steps.map { $0.duplicated() }
        draft.lessons.insert(copy, at: index + 1)
        selectedLesson = copy.id
    }

    private func removeLesson(_ index: Int) {
        guard draft.lessons.count > 1, draft.lessons.indices.contains(index) else { return }
        draft.lessons.remove(at: index)
        selectedLesson = draft.lessons[min(index, draft.lessons.count - 1)].id
    }

    // MARK: - Actions

    /// Runs a lesson (from `step`) or a single step. Previews save nothing.
    private func run(lesson: Int, step: Int, preview: Bool, single: Bool) {
        saveNow()
        model.startCustomStep(draft, lesson: lesson, step: step, preview: preview, singleStep: single, settings: settings)
    }

    /// The course's keyboard for "Check keys": the layout in use if it's that one, else the installed layout.
    private var courseLayoutMap: KeyboardLayoutMap? {
        guard let keyboard = draft.keyboard else { return nil }
        if keyboard.id == model.layout.id { return model.layout }
        return KeyboardLayoutMap.installed(id: keyboard.id)
    }

    private func checkKeys() {
        keyCheck = KeyCheckReport(problems: CourseVerifier.checkKeys(draft, layout: courseLayoutMap),
                                  introducesKeys: CourseVerifier.introducesKeys(draft))
    }

    private func scheduleSave(_ course: CustomCourse) {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            store.saveCustomCourse(course)
        }
    }

    private func saveNow() {
        saveTask?.cancel()
        // Only a course that still exists is saved: after "Delete course" the editor disappears too.
        guard store.data.customCourses.contains(where: { $0.id == draft.id }) else { return }
        store.saveCustomCourse(draft)
    }

    private func exportCourse() {
        saveNow()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "\(draft.title).json"
        guard panel.runModal() == .OK, let url = panel.url, let data = try? CustomCourseFile.export(draft) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

// MARK: - Lesson

/// The selected lesson: name, keys, time, goals, teacher notes and its steps.
private struct LessonEditor: View {
    @Environment(\.theme) private var theme
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    @Binding var lesson: CustomLesson
    let course: CustomCourse
    let index: Int
    /// Runs from a step: (step, preview, single step).
    let run: (Int, Bool, Bool) -> Void
    @Local private var expanded: Set<UUID> = []

    /// The name, settings and teacher notes stay put; only the step list scrolls (the notes box scrolls inside).
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Lesson name", text: $lesson.title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(theme.palette.textPrimary)
                Spacer(minLength: 8)
                Button { run(0, true, false) } label: { Label("Preview", systemImage: "eye") }
                    .help("Run this lesson without saving results.")
                    .disabled(course.firstUsableStep(lesson: index) == nil)
                Button("Start") { run(firstOpenStep, false, false) }
                    .buttonStyle(AccentButtonStyle(prominent: false))
                    .disabled(course.firstUsableStep(lesson: index) == nil)
            }

            settingsGrid

            steps
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Where "Start" begins: the first step not done yet, or the first step.
    private var firstOpenStep: Int {
        lesson.steps.indices.first { course.isUsable(lesson: index, step: $0) && !store.isComplete(lesson.steps[$0], in: lesson, of: course) } ?? 0
    }

    private var settingsGrid: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 8) {
            GridRow {
                Text("Keys introduced").gridLabel(theme)
                VStack(alignment: .leading, spacing: 3) {
                    TextField("Such as f j", text: $lesson.keys)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(maxWidth: 260)
                    Text("Key introduction steps add their keys too. Check keys uses them.")
                        .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            GridRow {
                Text("Lesson time").gridLabel(theme)
                HStack(spacing: 12) {
                    Toggle("Own time", isOn: Binding(
                        get: { lesson.minutes != nil },
                        set: { lesson.minutes = $0 ? course.lessonMinutes : nil }))
                    if let minutes = lesson.minutes {
                        Stepper("\(minutes) min", value: Binding(get: { minutes }, set: { lesson.minutes = $0 }), in: 1...240)
                    } else {
                        Text("\(course.lessonMinutes) min, as the course").foregroundStyle(theme.palette.textSecondary)
                    }
                    let estimate = TypingTime.roundedMinutes(course.estimatedMinutes(lesson: index))
                    if estimate > 0 {
                        Text("Steps take about \(estimate) min")
                            .foregroundStyle(theme.palette.textSecondary)
                    }
                }
                .font(.system(size: 13))
            }
            GridRow {
                Text("Goals").gridLabel(theme)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        Toggle("Own goals", isOn: Binding(
                            get: { lesson.targetSpeed != nil && lesson.targetAccuracy != nil },
                            set: { on in
                                lesson.targetSpeed = on ? (course.targetSpeed ?? 20) : nil
                                lesson.targetAccuracy = on ? (course.targetAccuracy ?? 94) : nil
                            }))
                        if let speed = lesson.targetSpeed, let accuracy = lesson.targetAccuracy {
                            Stepper("\(Int(speed)) WPM", value: Binding(get: { speed }, set: { lesson.targetSpeed = $0 }),
                                    in: 5...150, step: 1)
                            Stepper("\(Int(accuracy))% accuracy", value: Binding(get: { accuracy }, set: { lesson.targetAccuracy = $0 }),
                                    in: 50...100, step: 1)
                        } else if let speed = course.targetSpeed, let accuracy = course.targetAccuracy {
                            Text("\(Int(speed)) WPM and \(Int(accuracy))% accuracy, as the course")
                                .foregroundStyle(theme.palette.textSecondary)
                        } else {
                            Text("None: finishing is enough").foregroundStyle(theme.palette.textSecondary)
                        }
                    }
                    Text("Goals apply to the lesson check. A lesson without a check applies them to each drill.")
                        .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 13))
            }
            GridRow(alignment: .top) {
                Text("Teacher notes")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.palette.textSecondary)
                    .padding(.top, 7)
                    .gridColumnAlignment(.trailing)
                VStack(alignment: .leading, spacing: 3) {
                    // A fixed-height box that scrolls inside, so long notes don't push the form down.
                    TextEditor(text: $lesson.notes)
                        .font(.system(size: 13))
                        .frame(height: 48)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(theme.palette.panel, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.palette.panelStroke))
                    Text("Learners never see these. They are printed in the lesson plan.")
                        .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Steps").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.accent)
                Spacer()
                Menu {
                    ForEach(CustomStep.Kind.allCases) { kind in
                        Button { addStep(kind) } label: { Label(kind.title, systemImage: kind.symbol) }
                    }
                } label: {
                    Label("Add a step", systemImage: "plus")
                }
                .fixedSize()
            }
            // The step list is the one part of the lesson that scrolls.
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if lesson.steps.isEmpty {
                        Text("No steps yet. Add instructions, a key introduction, drills and a lesson check.")
                            .font(.system(size: 13)).foregroundStyle(theme.palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(Array(lesson.steps.enumerated()), id: \.element.id) { stepIndex, step in
                        StepCard(step: stepBinding(step.id), course: course, lessonIndex: index, stepIndex: stepIndex,
                                 stepCount: lesson.steps.count,
                                 done: store.isComplete(step, in: lesson, of: course),
                                 expanded: Binding(
                                    get: { expanded.contains(step.id) },
                                    set: { if $0 { expanded.insert(step.id) } else { expanded.remove(step.id) } }),
                                 onMove: { moveStep(step.id, by: $0) },
                                 onDuplicate: { duplicateStep(step.id) },
                                 onRemove: { removeStep(step.id) },
                                 onPreview: { run(stepIndex, true, true) })
                    }
                }
                .padding(.trailing, 6)
            }
            .frame(minHeight: 120, maxHeight: .infinity)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func stepBinding(_ id: UUID) -> Binding<CustomStep> {
        Binding(
            get: { lesson.steps.first { $0.id == id } ?? CustomStep(kind: .textDrill) },
            set: { newValue in
                if let i = lesson.steps.firstIndex(where: { $0.id == id }) { lesson.steps[i] = newValue }
            })
    }

    private func addStep(_ kind: CustomStep.Kind) {
        let step: CustomStep
        switch kind {
        case .instructions: step = .instructions()
        case .keyIntro: step = .keyIntro(keys: lesson.keys)
        case .keyDrill: step = .keyDrill(keys: lesson.keys)
        case .textDrill: step = .textDrill("")
        case .check: step = .check()
        }
        lesson.steps.append(step)
        expanded.insert(step.id)
    }

    private func moveStep(_ id: UUID, by offset: Int) {
        guard let i = lesson.steps.firstIndex(where: { $0.id == id }), lesson.steps.indices.contains(i + offset) else { return }
        lesson.steps.swapAt(i, i + offset)
    }

    private func duplicateStep(_ id: UUID) {
        guard let i = lesson.steps.firstIndex(where: { $0.id == id }) else { return }
        let copy = lesson.steps[i].duplicated()
        lesson.steps.insert(copy, at: i + 1)
        expanded.insert(copy.id)
    }

    private func removeStep(_ id: UUID) {
        lesson.steps.removeAll { $0.id == id }
        expanded.remove(id)
    }
}

private extension Text {
    func gridLabel(_ theme: Theme) -> some View {
        font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.palette.textSecondary)
            .gridColumnAlignment(.trailing)
    }
}

// MARK: - Course details

/// Description, keyboard, language, lesson time and goals.
private struct CourseDetailsSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @Binding var course: CustomCourse

    /// Any keyboard, the keyboard in use, and the course's own when it is another one.
    private var keyboards: [CourseLayout] {
        var list: [CourseLayout] = []
        if !model.layout.id.isEmpty { list.append(CourseLayout(id: model.layout.id, name: model.layout.name)) }
        if let own = course.keyboard, !list.contains(where: { $0.id == own.id }) { list.append(own) }
        return list
    }

    private var languages: [TypingLanguage] {
        var list = TypingLanguage.available
        if let own = course.language, !list.contains(own) { list.append(own) }
        return list
    }

    /// A fixed-size sheet: every field is always shown (the goal steppers are greyed out while goals are off), so
    /// nothing scrolls and the height doesn't change.
    var body: some View {
        let hasGoals = course.targetSpeed != nil && course.targetAccuracy != nil
        let speed = course.targetSpeed ?? 20
        let accuracy = course.targetAccuracy ?? 94
        VStack(alignment: .leading, spacing: 16) {
            Text("Course details").font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 12) {
                GridRow {
                    Text("Course name").gridLabel(theme)
                    TextField("Course name", text: $course.title)
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                }
                GridRow(alignment: .top) {
                    Text("Description")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.palette.textSecondary)
                        .padding(.top, 5)
                        .gridColumnAlignment(.trailing)
                    // Scrolls inside when the description is long, like a memo.
                    TextEditor(text: $course.summary)
                        .font(.system(size: 13))
                        .frame(height: 80)
                        .scrollContentBackground(.hidden)
                        .padding(4)
                        .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(theme.palette.panelStroke))
                }
                GridRow {
                    Text("Keyboard").gridLabel(theme)
                    Picker("Keyboard", selection: $course.keyboard) {
                        Text("Any keyboard").tag(CourseLayout?.none)
                        ForEach(keyboards, id: \.id) { layout in
                            Text(verbatim: layout.name).tag(Optional(layout))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260, alignment: .leading)
                }
                GridRow {
                    Text("Typing language").gridLabel(theme)
                    Picker("Typing language", selection: $course.language) {
                        Text("As set in Settings").tag(TypingLanguage?.none)
                        ForEach(languages) { language in
                            Text(verbatim: language.name).tag(Optional(language))
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 260, alignment: .leading)
                }
                GridRow {
                    Text("Lesson time").gridLabel(theme)
                    Stepper("Lessons last \(course.lessonMinutes) min", value: $course.lessonMinutes, in: 1...240)
                }
                GridRow {
                    Text("Goals").gridLabel(theme)
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Lessons need a minimum speed and accuracy", isOn: Binding(
                            get: { hasGoals },
                            set: { on in
                                course.targetSpeed = on ? 20 : nil
                                course.targetAccuracy = on ? 94 : nil
                            }))
                        HStack(spacing: 18) {
                            Stepper("\(Int(speed)) WPM", value: Binding(get: { speed }, set: { course.targetSpeed = $0 }),
                                    in: 5...150, step: 1)
                            Stepper("\(Int(accuracy))% accuracy", value: Binding(get: { accuracy }, set: { course.targetAccuracy = $0 }),
                                    in: 50...100, step: 1)
                        }
                        .disabled(!hasGoals)
                    }
                }
            }
            .font(.system(size: 13))
            Text("The keyboard is the layout the lessons are written for: Check keys uses it to allow characters typed with Shift. The language is for the words Grabwell Typing Tutor adds to drills and checks.")
                .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(22)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        .background(theme.palette.panel)
    }
}

// MARK: - Check keys

struct KeyCheckReport: Identifiable {
    let id = UUID()
    let problems: [CourseKeyProblem]
    let introducesKeys: Bool
}

/// The result of "Check keys": every drill or check with keys its lesson hasn't introduced yet.
private struct KeyCheckSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    let report: KeyCheckReport
    /// Opens a lesson in the editor.
    let show: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Check keys").font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
            if !report.introducesKeys {
                Label("No lesson introduces keys yet. Add keys to a lesson, or a key introduction step, to check its drills against them.",
                      systemImage: "info.circle")
                    .foregroundStyle(theme.palette.textPrimary)
            } else if report.problems.isEmpty {
                Label("Every drill and check uses only keys introduced so far.", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(theme.palette.success)
            } else {
                Text("These steps use keys that aren't introduced in their lesson or an earlier one:")
                    .foregroundStyle(theme.palette.textPrimary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(report.problems) { problem in
                            HStack(alignment: .center, spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: "\(String(localized: "Lesson \(problem.lesson + 1)")): \(problem.lessonTitle)")
                                        .font(.system(size: 13, weight: .semibold))
                                    Text("Step \(problem.step + 1): \(problem.stepTitle)")
                                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                                }
                                Spacer()
                                HStack(spacing: 4) {
                                    ForEach(Array(problem.stray.prefix(12).enumerated()), id: \.offset) { _, c in
                                        KeyCap(text: String(c))
                                    }
                                    if problem.stray.count > 12 { Text(verbatim: "…") }
                                }
                                Button("Show") {
                                    show(problem.lesson)
                                    dismiss()
                                }
                            }
                            .padding(10)
                            .background(theme.palette.raised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .frame(maxHeight: 340)
            }
            Text("Space, Return and capitals of introduced letters are always allowed. When the course has a keyboard, so is anything typed with Shift or Option on introduced keys.")
                .font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(theme.palette.textPrimary)
        .padding(22)
        .frame(width: 540)
        .background(theme.palette.panel)
    }
}
