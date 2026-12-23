import AppKit
import TypingTutorCore
import SwiftUI

/// A page in a lesson of the user's own course: an instructions step (title, picture, text, Continue), or the text a
/// key introduction shows before its keys ("Press Space when you're ready"). Shown by RunView instead of the typing
/// area while `run.customStep?.page` is set.
struct CustomStepPage: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store
    let run: RunContext
    let step: CustomStepRun

    var body: some View {
        if let page = step.page {
            VStack(spacing: 18) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !page.title.trimmingCharacters(in: .whitespaces).isEmpty {
                            Text(verbatim: page.title)
                                .font(.system(size: 24, weight: .bold))
                        }
                        if let data = page.picture, let image = NSImage(data: data) {
                            Image(nsImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 640, maxHeight: 360)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .accessibilityHidden(true)
                        }
                        if !page.text.isEmpty {
                            Text(verbatim: page.text)
                                .font(.system(size: 17))
                                .lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                    }
                    .foregroundStyle(theme.palette.textPrimary)
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                HStack(spacing: 14) {
                    Image(systemName: page.pressSpace ? "space" : "return")
                        .foregroundStyle(theme.accent)
                    Text(page.pressSpace ? "Press Space when you're ready." : "Press Space or Return to continue.")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.palette.textSecondary)
                    Spacer()
                    Button("Continue") { model.continueCustomPage(run, store: store, settings: settings) }
                        .buttonStyle(AccentButtonStyle())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .panel(padding: 28)
            .background(
                KeyCapture(
                    onEvent: { event in
                        guard case .character(let c) = event, c == " " || (c == "\n" && !page.pressSpace) else { return }
                        model.continueCustomPage(run, store: store, settings: settings)
                    },
                    onEscape: { model.endRun() }
                )
            )
        }
    }
}

/// One dot per step of a custom lesson, for the run header, with a Preview badge in previews.
struct CustomStepDots: View {
    @Environment(\.theme) private var theme
    @Environment(DataStore.self) private var store
    let run: RunContext
    let step: CustomStepRun

    var body: some View {
        HStack(spacing: 10) {
            if run.isPreview {
                Text("Preview")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .foregroundStyle(theme.accent)
                    .background(theme.accent.opacity(0.12), in: Capsule())
                    .help("Results of a preview aren't saved.")
            }
            HStack(spacing: 6) {
                ForEach(0..<step.stepCount, id: \.self) { i in
                    Capsule()
                        .fill(fill(i))
                        .frame(width: i == step.stepIndex ? 26 : 14, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Step \(step.stepIndex + 1) of \(step.stepCount)"))
        }
    }

    private func fill(_ i: Int) -> Color {
        if i == step.stepIndex { return theme.accent }
        guard let course = store.data.customCourses.first(where: { $0.id == step.courseID }),
              let lesson = course.lessons.first(where: { $0.id == step.lessonID }), lesson.steps.indices.contains(i) else {
            return theme.palette.grid
        }
        return store.isComplete(lesson.steps[i], in: lesson, of: course) ? theme.accent.opacity(0.45) : theme.palette.grid
    }
}
