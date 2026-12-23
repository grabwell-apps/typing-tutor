import AVFoundation
import TypingTutorCore
import Observation
import SwiftUI

/// User preferences, persisted in UserDefaults.
@Observable
final class AppSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard

    /// The users, whose own theme and accent colour come before the app-wide ones. Set once at launch.
    @ObservationIgnored var profiles: ProfileDirectory?

    /// The app-wide look, saved before users had their own: used by users who haven't chosen one.
    private(set) var appThemeID: ThemeID { didSet { defaults.set(appThemeID.rawValue, forKey: "theme") } }
    private(set) var appAccent: AccentChoice { didSet { defaults.set(appAccent.rawValue, forKey: "accent") } }

    /// The current user's theme. Setting it changes only the current user's.
    var themeID: ThemeID {
        get { profiles?.current.theme.flatMap(ThemeID.init(rawValue:)) ?? appThemeID }
        set {
            guard let profiles else { appThemeID = newValue; return }
            profiles.setTheme(newValue.rawValue, for: profiles.currentID)
        }
    }

    /// The current user's accent colour. Setting it changes only the current user's.
    var accent: AccentChoice {
        get { profiles?.current.accent.flatMap(AccentChoice.init(rawValue:)) ?? appAccent }
        set {
            guard let profiles else { appAccent = newValue; return }
            profiles.setAccent(newValue.rawValue, for: profiles.currentID)
        }
    }

    var fingerColors: Bool { didSet { defaults.set(fingerColors, forKey: "fingerColors") } }
    var showKeyboard: Bool { didSet { defaults.set(showKeyboard, forKey: "showKeyboard") } }
    /// How long the on-screen keyboard waits before highlighting the next key.
    var keyHintDelay: KeyHintDelay { didSet { defaults.set(keyHintDelay.rawValue, forKey: "keyHintDelay") } }
    var textSize: Double { didSet { defaults.set(textSize, forKey: "textSize") } }
    var goal: GoalLevel { didSet { defaults.set(goal.rawValue, forKey: "goal") } }
    var speedUnit: SpeedUnit { didSet { defaults.set(speedUnit.rawValue, forKey: "speedUnit") } }
    var sounds: Bool { didSet { defaults.set(sounds, forKey: "sounds") } }
    /// A soft click for each key typed in lessons, tests and games. Off by default.
    var keyClick: Bool { didSet { defaults.set(keyClick, forKey: "keyClick") } }
    /// Play the short intro tune when the app opens.
    var introMusic: Bool { didSet { defaults.set(introMusic, forKey: "introMusic") } }
    /// Only used to name the first profile; profiles hold names from then on.
    var userName: String { didSet { defaults.set(userName, forKey: "userName") } }
    /// nil follows the keyboard macOS reports.
    var keyboardShape: KeyboardShape? { didSet { defaults.set(keyboardShape?.rawValue ?? "auto", forKey: "keyboardShape") } }
    var lessonLength: LessonLength { didSet { defaults.set(lessonLength.rawValue, forKey: "lessonLength") } }
    /// Offer to finish a drill early when speed and accuracy are well above target.
    var adaptiveLength: Bool { didSet { defaults.set(adaptiveLength, forKey: "adaptiveLength") } }
    /// Each lesson opens only after the previous lesson check is passed.
    var lessonsInOrder: Bool { didSet { defaults.set(lessonsInOrder, forKey: "lessonsInOrder") } }
    /// Lesson checks also need an even rhythm (an "Uneven" rhythm fails).
    var rhythmInChecks: Bool { didSet { defaults.set(rhythmInChecks, forKey: "rhythmInChecks") } }
    /// Used for the time-savings estimate after a typing test.
    var dailyTypingMinutes: Int { didSet { defaults.set(dailyTypingMinutes, forKey: "dailyTypingMinutes") } }
    /// Download texts from the online test library (only in builds that have one).
    var onlineLibrary: Bool { didSet { defaults.set(onlineLibrary, forKey: "onlineLibrary") } }
    /// The course shown on the Lessons page.
    var course: CourseID { didSet { defaults.set(course.rawValue, forKey: "course"); myCourses = false } }
    /// The Lessons page shows the user's own courses instead of `course`.
    var myCourses: Bool { didSet { defaults.set(myCourses, forKey: "myCourses") } }
    /// The language of the text being typed: words, sentences, tests and games.
    var typingLanguage: TypingLanguage { didSet { defaults.set(typingLanguage.rawValue, forKey: "typingLanguage") } }
    /// The Speed Test's last choices: timed or counted, its length, punctuation and numbers.
    var speedTest: SpeedTestOptions {
        didSet { if let data = try? JSONEncoder().encode(speedTest) { defaults.set(data, forKey: "speedTest") } }
    }
    /// Grabwell Typing Tutor opens on the Speed Test instead of Lessons.
    var openOnSpeedTest: Bool { didSet { defaults.set(openOnSpeedTest, forKey: "openOnSpeedTest") } }

    init() {
        appThemeID = ThemeID(rawValue: defaults.string(forKey: "theme") ?? "") ?? .classic
        appAccent = AccentChoice(rawValue: defaults.string(forKey: "accent") ?? "") ?? .blue
        fingerColors = defaults.object(forKey: "fingerColors") as? Bool ?? true
        showKeyboard = defaults.object(forKey: "showKeyboard") as? Bool ?? true
        keyHintDelay = KeyHintDelay(rawValue: defaults.string(forKey: "keyHintDelay") ?? "") ?? .immediate
        textSize = defaults.object(forKey: "textSize") as? Double ?? 26
        goal = GoalLevel(rawValue: defaults.string(forKey: "goal") ?? "") ?? .standard
        speedUnit = SpeedUnit(rawValue: defaults.string(forKey: "speedUnit") ?? "") ?? .wpm
        sounds = defaults.object(forKey: "sounds") as? Bool ?? true
        keyClick = defaults.object(forKey: "keyClick") as? Bool ?? false
        introMusic = defaults.object(forKey: "introMusic") as? Bool ?? false
        userName = defaults.string(forKey: "userName") ?? NSFullUserName()
        keyboardShape = KeyboardShape(rawValue: defaults.string(forKey: "keyboardShape") ?? "")
        lessonLength = LessonLength(rawValue: defaults.string(forKey: "lessonLength") ?? "") ?? .standard
        adaptiveLength = defaults.object(forKey: "adaptiveLength") as? Bool ?? true
        lessonsInOrder = defaults.object(forKey: "lessonsInOrder") as? Bool ?? false
        rhythmInChecks = defaults.object(forKey: "rhythmInChecks") as? Bool ?? false
        dailyTypingMinutes = defaults.object(forKey: "dailyTypingMinutes") as? Int ?? 60
        onlineLibrary = defaults.object(forKey: "onlineLibrary") as? Bool ?? true
        course = CourseID(rawValue: defaults.string(forKey: "course") ?? "") ?? .touch
        myCourses = defaults.object(forKey: "myCourses") as? Bool ?? false
        speedTest = defaults.data(forKey: "speedTest").flatMap { try? JSONDecoder().decode(SpeedTestOptions.self, from: $0) }
            .map { SpeedTestOptions(kind: $0.kind, length: $0.length, punctuation: $0.punctuation, numbers: $0.numbers) }
            ?? SpeedTestOptions()
        openOnSpeedTest = defaults.object(forKey: "openOnSpeedTest") as? Bool ?? false
        // Until chosen, type in the interface language when there is content for it.
        let interface = Bundle.main.preferredLocalizations.first.map { String($0.prefix(2)) } ?? "en"
        // A language whose pack was removed falls back to English (packs load before settings).
        let saved = defaults.string(forKey: "typingLanguage").map(TypingLanguage.init(rawValue:))
        let fromInterface = TypingLanguage(rawValue: interface)
        typingLanguage = saved?.resolved ?? (fromInterface.isAvailable ? fromInterface : .english)
    }

    func theme(for scheme: ColorScheme) -> Theme {
        let palette = themeID.palette(for: scheme)
        return Theme(id: themeID, palette: palette, accent: accent.color(dark: palette.isDark), fingerColors: fingerColors)
    }

    /// A training profile's course, lesson goals and lesson order.
    func apply(_ profile: TrainingProfile) {
        course = profile.course
        goal = profile.goal
        lessonsInOrder = profile.lessonsInOrder
    }

    func formatSpeed(_ wpm: Double) -> String {
        String(format: "%.0f", speedUnit.value(fromWPM: wpm))
    }
}

enum Sounds {
    static func error(enabled: Bool) { if enabled { NSSound(named: "Tink")?.play() } }
    static func done(enabled: Bool) { if enabled { NSSound(named: "Glass")?.play() } }
    /// A short, soft click for one typed key, right or wrong. Call it on the main thread.
    static func keyClick(enabled: Bool) { if enabled { KeyClickPlayer.shared.play() } }
}

/// Plays Grabwell Typing Tutor's own key click: a few milliseconds of a decaying tone mixed with a little noise, synthesised
/// once into a buffer. An audio engine kept running plays it with low latency, so typing never waits on it.
final class KeyClickPlayer {
    static let shared = KeyClickPlayer()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let buffer: AVAudioPCMBuffer?

    private init() {
        let sampleRate = 44_100.0
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
        buffer = format.flatMap { KeyClickPlayer.render(format: $0, sampleRate: sampleRate) }
        guard let format else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    func play() {
        guard let buffer else { return }
        // The engine stops when the output device changes; start it again then.
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        // Interrupting the previous click keeps fast typing from queueing clicks up.
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    /// About 7 ms: a 0.3 ms fade-in, then a quick exponential decay. Quiet, so it sits under the other sounds.
    private static func render(format: AVAudioFormat, sampleRate: Double) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(sampleRate * 0.007)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var seed: UInt32 = 0x2545F491
        var smoothed: Float = 0
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let attack = min(1, t / 0.0003)
            let decay = exp(-t / 0.0013)
            // Fixed-seed noise, lightly smoothed so the click sounds soft rather than hissy.
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Float(seed >> 8) / Float(1 << 24) * 2 - 1
            smoothed += (noise - smoothed) * 0.35
            let tone = Float(sin(2 * Double.pi * 1_900 * t))
            samples[i] = Float(attack * decay) * (0.6 * tone + 0.4 * smoothed) * 0.22
        }
        return buffer
    }
}

/// How much text each lesson drill has. Times assume about 15 WPM; faster typists finish sooner.
enum LessonLength: String, CaseIterable, Identifiable {
    case standard, longer, longest
    var id: String { rawValue }

    var factor: Double {
        switch self {
        case .standard: return 1
        case .longer: return 1.35
        case .longest: return 1.7
        }
    }

    var title: String {
        switch self {
        case .standard: return String(localized: "About 15 minutes")
        case .longer: return String(localized: "About 20 minutes")
        case .longest: return String(localized: "About 25 minutes")
        }
    }
}
