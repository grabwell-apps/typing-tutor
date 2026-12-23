import Foundation
import TypingTutorCore

// kcpack build <sources> <output>: compiles every LanguagePacks/<code>/ folder into <output>/<code>.kcpack and
// writes <output>/index.json for the pack server. Upload the whole output folder.

let args = CommandLine.arguments
guard args.count == 4, args[1] == "build" else {
    FileHandle.standardError.write(Data("usage: kcpack build <LanguagePacks> <output folder>\n".utf8))
    exit(2)
}
let sources = URL(fileURLWithPath: args[2], isDirectory: true)
let output = URL(fileURLWithPath: args[3], isDirectory: true)
do {
    let packs = try LanguagePack.loadSources(sources)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    var entries: [PackCatalog.Entry] = []
    for pack in packs {
        let data = try pack.fileData()
        // Round trip, so a pack that doesn't read back is never published.
        guard try LanguagePack.read(data) == pack else { throw LanguagePack.FileError.damaged }
        try data.write(to: output.appendingPathComponent("\(pack.code).kcpack"), options: .atomic)
        entries.append(PackCatalog.entry(for: pack, file: data))
        print("\(pack.code)\t\(pack.englishName)\tv\(pack.version)\t\(data.count / 1024) KB")
    }
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(PackCatalog(packs: entries)).write(to: output.appendingPathComponent("index.json"), options: .atomic)
    print("\(entries.count) packs → \(output.path)")
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
