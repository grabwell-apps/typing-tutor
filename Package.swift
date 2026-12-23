// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "KeyCoach",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "KeyCoach", targets: ["KeyCoach"]),
        .executable(name: "kcpack", targets: ["kcpack"]),
    ],
    targets: [
        // Typing engine, keyboard model, curriculum and content. No UI.
        .target(name: "KeyCoachCore"),
        // SwiftUI app.
        .executableTarget(name: "KeyCoach", dependencies: ["KeyCoachCore"]),
        // Developer tool: compiles LanguagePacks/<code>/ sources into .kcpack files and index.json. Not shipped.
        .executableTarget(name: "kcpack", dependencies: ["KeyCoachCore"]),
        .testTarget(name: "KeyCoachCoreTests", dependencies: ["KeyCoachCore"]),
    ]
)
