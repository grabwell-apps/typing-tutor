// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "TypingTutor",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "TypingTutor", targets: ["TypingTutor"]),
        .executable(name: "kcpack", targets: ["kcpack"]),
    ],
    targets: [
        // Typing engine, keyboard model, curriculum and content. No UI.
        .target(name: "TypingTutorCore"),
        // SwiftUI app.
        .executableTarget(name: "TypingTutor", dependencies: ["TypingTutorCore"]),
        // Developer tool: compiles LanguagePacks/<code>/ sources into .kcpack files and index.json. Not shipped.
        .executableTarget(name: "kcpack", dependencies: ["TypingTutorCore"]),
        .testTarget(name: "TypingTutorCoreTests", dependencies: ["TypingTutorCore"]),
    ]
)
