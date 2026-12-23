import AppKit
import TypingTutorCore
import SwiftUI

struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(DataStore.self) private var store
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let theme = settings.theme(for: systemScheme)
        Group {
            if let gate = model.gate {
                UserGateView(gate: gate)
            } else if store.needsWelcome {
                WelcomeView().id(store.fileURL)
            } else {
                mainContent(theme)
                    .onAppear { IntroMusic.playAtLaunch(enabled: settings.introMusic) }
            }
        }
        .environment(\.theme, theme)
        .preferredColorScheme(settings.themeID.forcedScheme)
        .tint(theme.accent)
    }

    private func mainContent(_ theme: Theme) -> some View {
        HStack(spacing: 0) {
            Sidebar()
            Group {
                if let run = model.run {
                    if run.isGame {
                        LessonGameView(run: run).id(run.id)
                    } else {
                        RunView(run: run).id(run.id)
                    }
                } else {
                    switch model.route {
                    case .speed: SpeedTestView()
                    case .lessons: LessonsView()
                    case .review: ReviewView()
                    case .test: TestSetupView()
                    case .games: GamesView()
                    case .statistics: StatisticsView()
                    case .settings: SettingsView()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.palette.background)
        }
    }
}

struct Sidebar: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                // The real app icon, so the sidebar matches the Dock, Finder and Spotlight.
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 44, height: 44)
                    .padding(-4) // the icon artwork has a built-in margin
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(AppInfo.name).font(.system(size: 17, weight: .bold))
                    Text("Touch typing coach").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                }
            }
            .padding(.bottom, 18)
            .padding(.top, 8)

            ForEach(Route.allCases) { route in
                SidebarButton(route: route, selected: model.route == route && model.run == nil) {
                    model.navigate(to: route)
                }
            }

            Spacer()

            SidebarCourseProgress()
                .padding(.bottom, 10)

            UserSwitcher()
        }
        .foregroundStyle(theme.palette.sidebarText)
        .padding(16)
        .frame(width: 220)
        .frame(maxHeight: .infinity)
        .background(theme.palette.sidebar)
        .overlay(alignment: .trailing) { Rectangle().fill(theme.palette.panelStroke).frame(width: 1) }
    }
}

/// The sidebar's course and how far along it is: the built-in course chosen, or in My Courses the one open there.
private struct SidebarCourseProgress: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(DataStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if settings.myCourses {
                let courses = store.data.customCourses
                if let course = courses.first(where: { $0.id == model.customCourseSelection }) ?? courses.first {
                    row(title: course.title.isEmpty ? String(localized: "My course") : course.title,
                        progress: store.progress(of: course))
                } else {
                    title(String(localized: "My Courses"))
                    Text("No courses yet").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
                }
            } else {
                row(title: Course.with(settings.course).title, progress: store.progress(of: settings.course))
            }
        }
    }

    @ViewBuilder private func row(title text: String, progress: Double) -> some View {
        title(text)
        ProgressView(value: progress).tint(theme.accent)
        Text("\(Int(progress * 100))% complete").font(.system(size: 11)).foregroundStyle(theme.palette.textSecondary)
    }

    private func title(_ text: String) -> some View {
        Text(verbatim: text).font(.system(size: 11, weight: .semibold))
            .foregroundStyle(theme.palette.textSecondary)
            .lineLimit(1)
    }
}

private struct SidebarButton: View {
    @Environment(\.theme) private var theme
    let route: Route
    let selected: Bool
    let action: () -> Void
    @Local private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: route.symbol).font(.system(size: 15, weight: .medium)).frame(width: 22)
                Text(route.title).font(.system(size: 14, weight: selected ? .semibold : .regular))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .foregroundStyle(selected ? Color.white : theme.palette.sidebarText)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(selected ? theme.accent : (hovering ? theme.accent.opacity(0.1) : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .keyboardShortcut(KeyEquivalent(Character("\((Route.allCases.firstIndex(of: route) ?? 0) + 1)")), modifiers: .command)
        .help("\(route.title) (⌘\((Route.allCases.firstIndex(of: route) ?? 0) + 1))")
    }
}

/// Page header used by every main screen.
struct PageHeader<Trailing: View>: View {
    @Environment(\.theme) private var theme
    let title: Text
    let subtitle: Text
    @ViewBuilder var trailing: Trailing

    init(title: LocalizedStringKey, subtitle: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing) {
        self.title = Text(title)
        self.subtitle = Text(subtitle)
        self.trailing = trailing()
    }

    /// For titles that are already in the interface language, such as a course name.
    @_disfavoredOverload
    init(title: String, subtitle: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing) {
        self.title = Text(verbatim: title)
        self.subtitle = Text(subtitle)
        self.trailing = trailing()
    }

    /// Title and subtitle both already in the interface language.
    @_disfavoredOverload
    init(title: String, subtitleText: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = Text(verbatim: title)
        self.subtitle = Text(verbatim: subtitleText)
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                title.font(.system(size: 26, weight: .bold)).foregroundStyle(theme.palette.textPrimary)
                subtitle.font(.system(size: 14)).foregroundStyle(theme.palette.textSecondary)
            }
            Spacer()
            trailing
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: LocalizedStringKey, subtitle: LocalizedStringKey) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}
