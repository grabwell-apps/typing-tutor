import TypingTutorCore
import SwiftUI

/// Warns when the keyboard layout doesn't suit the course: either it can't type the letters a–z
/// (word and sentence drills need them), or it differs from the layout the course was started on.
/// Offers to switch the Mac back, or to carry on with the current layout.
struct LayoutNotice: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Local private var switchFailed = false

    var body: some View {
        if let notice {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(theme.palette.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(notice.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.palette.textPrimary)
                    (switchFailed ? Text("Couldn't switch automatically. Choose the layout from the input menu in the menu bar.") : Text(notice.detail))
                        .font(.system(size: 12)).foregroundStyle(theme.palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if let target = notice.switchTo {
                    Button("Switch to \(target.name)") {
                        switchFailed = !KeyboardLayoutMap.select(inputSourceID: target.id)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { model.refreshLayout() }
                    }
                    .buttonStyle(AccentButtonStyle())
                }
                if notice.canAdopt {
                    Button("Use \(model.layout.name) from now on") {
                        store.setCourseLayout(CourseLayout(id: model.layout.id, name: model.layout.name))
                    }
                    .buttonStyle(AccentButtonStyle(prominent: false))
                }
            }
            .padding(14)
            .background(theme.palette.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.palette.warning.opacity(0.45)))
        }
    }

    private struct Notice {
        var title: LocalizedStringKey
        var detail: LocalizedStringKey
        var switchTo: CourseLayout?
        var canAdopt: Bool
    }

    private var notice: Notice? {
        let current = model.layout
        let course = store.data.courseLayout
        let language = settings.typingLanguage
        if language == .english, !current.hasLatinLetters {
            let target = course.flatMap { $0.id != current.id ? $0 : nil }
                ?? CourseLayout(id: "com.apple.keylayout.US", name: "U.S.")
            return Notice(title: "\(current.name) doesn't type the letters a–z",
                          detail: "Key drills still work, but word and sentence drills use English words and need a layout with Latin letters.",
                          switchTo: target, canAdopt: false)
        }
        // Another typing language: the layout must type that language's letters.
        if language != .english, !current.id.isEmpty, language.content.alphabet.contains(where: { !current.canTypeKeys($0) }) {
            let target = language.suggestedLayouts.lazy.compactMap { id in
                KeyboardLayoutMap.installed(id: id).map { CourseLayout(id: id, name: $0.name) }
            }.first
            return Notice(title: "\(current.name) doesn't type every \(language.content.englishName) letter",
                          detail: "Lessons in \(language.name) need a keyboard layout made for the language.",
                          switchTo: target, canAdopt: false)
        }
        // Languages typed through a scheme (Korean, Chinese…) pick their keyboard themselves.
        if let course, model.typingConverter.isDirect, !current.id.isEmpty, course.id != current.id {
            return Notice(title: "Your keyboard layout changed",
                          detail: "You started this course on \(course.name); your Mac now uses \(current.name). Lessons follow the layout in use, so some keys may be in different places.",
                          switchTo: course, canAdopt: true)
        }
        return nil
    }
}
