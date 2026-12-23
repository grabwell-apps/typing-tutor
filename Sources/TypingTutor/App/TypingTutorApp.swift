import Carbon
import TypingTutorCore
import SwiftUI

enum AppInfo {
    static let name = AppIdentity.name
}

@main
struct TypingTutorApp: App {
    @Local private var settings: AppSettings
    @Local private var model: AppModel
    @Local private var profiles: ProfileDirectory
    @Local private var store: DataStore
    @Local private var library = OnlineLibraryModel()
    @Local private var packs: PackStore

    init() {
        // Before anything reads data or settings: the first start after the rename from KeyCoach takes its data over.
        AppIdentity.adoptLegacyData()
        // Installed language packs first: settings check that the saved typing language is still there.
        LanguagePacks.shared.loadBundled()
        LanguagePacks.shared.loadInstalled()
        _packs = Local(wrappedValue: PackStore())
        let settings = AppSettings()
        let folder = DataStore.defaultURL(appName: AppInfo.name).deletingLastPathComponent()
        let profiles = ProfileDirectory(folder: folder, defaultName: settings.userName)
        // Before the first frame, so a user with their own theme never sees the app-wide one flash up.
        settings.profiles = profiles
        _settings = Local(wrappedValue: settings)
        _profiles = Local(wrappedValue: profiles)
        let model = AppModel()
        if AppModel.launchPage == nil, settings.openOnSpeedTest { model.route = .speed }
        if profiles.current.hasPassword { model.gate = .init(target: profiles.currentID, cancellable: false) }
        _model = Local(wrappedValue: model)
        _store = Local(wrappedValue: DataStore(fileURL: profiles.currentProgressURL))
    }

    var body: some Scene {
        Window(AppInfo.name, id: "main") {
            RootView()
                .environment(settings)
                .environment(model)
                .environment(store)
                .environment(profiles)
                .environment(library)
                .environment(packs)
                .environment(\.keyboardShape, settings.keyboardShape ?? model.detectedShape)
                .environment(\.layoutDirection, LanguagePreference.layoutDirection)
                // The size at which every page fits without scrolling as a whole or cutting anything off (the
                // tallest: a lesson with notices, and a lesson result with a tip). The window can't be made smaller.
                .frame(minWidth: 1080, minHeight: 760)
                .onReceive(DistributedNotificationCenter.default().publisher(
                    for: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String))) { _ in
                    model.refreshLayout()
                }
                .onChange(of: settings.typingLanguage, initial: true) { _, language in model.use(language) }
        }
        .defaultSize(width: 1240, height: 820)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
