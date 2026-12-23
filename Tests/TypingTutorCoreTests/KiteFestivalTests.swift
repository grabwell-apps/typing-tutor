import Foundation
import Testing
@testable import TypingTutorCore

struct KiteFestivalTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 50_000)

    /// A started game with an empty sky and no kites due for a while.
    private func started(seed: UInt64 = 7) -> KiteFestivalGame {
        let game = KiteFestivalGame()
        game.start(words: WordBank.english, seed: seed)
        return game
    }

    private func type(_ text: String, into game: KiteFestivalGame) {
        for c in text { game.handle(.character(c)) }
    }

    /// Runs the clock for `seconds` in 0.1 s steps, starting at `from`. Returns the time reached.
    @discardableResult
    private func run(_ game: KiteFestivalGame, from: Double = 0, seconds: Double) -> Double {
        var t = from
        game.tick(t0.addingTimeInterval(t))
        while t < from + seconds - 1e-9 {
            t += 0.1
            game.tick(t0.addingTimeInterval(t))
        }
        return t
    }

    @Test func theSameSeedFliesTheSameKites() {
        let a = started(seed: 11), b = started(seed: 11), c = started(seed: 12)
        run(a, seconds: 12)
        run(b, seconds: 12)
        run(c, seconds: 12)
        #expect(!a.kites.isEmpty)
        #expect(a.kites == b.kites)
        #expect(a.kites.map(\.word) != c.kites.map(\.word))
        // Kites come in from the right at the four heights, with words of the first level's length.
        #expect(a.kites.allSatisfy { (0..<KiteFestivalGame.lanes).contains($0.lane) && $0.x <= KiteFestivalGame.entryX })
        #expect(a.kites.allSatisfy { KiteFestivalGame.lengthRange(level: 1).contains($0.word.count) })
        #expect(Set(a.kites.map(\.word)).count == a.kites.count)
    }

    @Test func typingAWordAndSpaceCatchesTheKite() {
        let game = started()
        game.launch(word: "maple", kind: .plain, lane: 1, x: 0.6, speed: 0.05)
        game.launch(word: "river", kind: .plain, lane: 2, x: 0.4, speed: 0.05)
        type("map", into: game)
        #expect(game.inputMatches)
        type("le", into: game)
        #expect(game.kites.count == 2)          // not caught until Space or Return
        game.handle(.character(" "))
        #expect(game.kites.map(\.word) == ["river"])
        #expect(game.score == 50)
        #expect(game.caught == 1 && game.streak == 1)
        #expect(game.input.isEmpty)
        #expect(game.lastEvent == .caught(points: 50, x: 0.6, lane: 1))
        type("river", into: game)
        game.handle(.character("\n"))           // Return works too, and the streak adds 5
        #expect(game.score == 50 + 55)
        #expect(game.streak == 2)
    }

    @Test func spaceWithNoMatchClearsTheInput() {
        let game = started()
        game.launch(word: "maple", kind: .plain, lane: 0, x: 0.5, speed: 0.05)
        type("mapel", into: game)
        #expect(!game.inputMatches)
        game.handle(.character(" "))
        #expect(game.input.isEmpty)
        #expect(game.kites.count == 1)
        #expect(game.score == 0)
        #expect(game.lastEvent == .noMatch)
        game.handle(.character(" "))            // Space on its own does nothing
        #expect(game.lastEvent == .noMatch && game.eventSerial == 1)
    }

    @Test func aKiteOffTheRightEdgeCantBeCaughtYet() {
        let game = started()
        game.launch(word: "maple", kind: .plain, lane: 0, x: 1.08, speed: 0.05)
        type("maple ", into: game)
        #expect(game.kites.count == 1)
        #expect(game.lastEvent == .noMatch)
    }

    @Test func goldenKitesScoreTriple() {
        #expect(KiteFestivalGame.points(word: "maple", kind: .golden, level: 1, streak: 1) == 150)
        #expect(KiteFestivalGame.points(word: "maple", kind: .storm, level: 2, streak: 1) == 100)
        #expect(KiteFestivalGame.points(word: "maple", kind: .plain, level: 1, streak: 30) == 100)  // bonus tops out at 50
        let game = started()
        game.launch(word: "gold", kind: .golden, lane: 0, x: 0.5, speed: 0.05)
        type("gold ", into: game)
        #expect(game.score == 120)
    }

    @Test func stormKitesThatGetAwayAreMissesAndSixEndTheGame() {
        let game = started()
        // Plain kites that get away only break the streak.
        game.launch(word: "maple", kind: .plain, lane: 0, x: 0.5, speed: 0.05)
        type("maple ", into: game)
        game.launch(word: "slow", kind: .plain, lane: 1, x: -0.09, speed: 0.5)
        var t = run(game, seconds: 0.1)
        #expect(game.misses == 0)
        #expect(game.streak == 0)
        #expect(game.state == .playing)
        for i in 0..<KiteFestivalGame.maxMisses {
            game.launch(word: "storm\(i)", kind: .storm, lane: i % 4, x: -0.09, speed: 0.5)
            t = run(game, from: t, seconds: 0.1)
            #expect(game.misses == i + 1)
        }
        #expect(game.state == .over)
        #expect(game.kites.isEmpty)
        game.handle(.character("a"))
        #expect(game.input.isEmpty)
    }

    @Test func tenCatchesRaiseTheLevelWithFasterKitesAndLongerWords() {
        let game = started()
        let ends = Array("bcdefghijk")
        for i in 0..<KiteFestivalGame.catchesPerLevel {
            let word = "aaa" + String(ends[i])
            game.launch(word: word, kind: .plain, lane: 0, x: 0.5, speed: 0.05)
            type(word + " ", into: game)
        }
        #expect(game.caught == 10)
        #expect(game.level == 2)
        #expect(KiteFestivalGame.speed(level: 2) > KiteFestivalGame.speed(level: 1))
        #expect(KiteFestivalGame.lengthRange(level: 6).upperBound > KiteFestivalGame.lengthRange(level: 1).upperBound)
        #expect(KiteFestivalGame.lengthRange(level: 6).lowerBound > KiteFestivalGame.lengthRange(level: 1).lowerBound)
        // New kites at level 2 carry level-2 words.
        run(game, seconds: 12)
        #expect(!game.kites.isEmpty)
        #expect(game.kites.allSatisfy { KiteFestivalGame.lengthRange(level: 2).contains($0.word.count) })
    }

    @Test func kitesAtOneHeightNeverCatchUp() {
        let game = started(seed: 5)
        var t = 0.0
        for _ in 0..<60 {
            t = run(game, from: t, seconds: 1)
            for lane in 0..<KiteFestivalGame.lanes {
                let row = game.kites.filter { $0.lane == lane }.sorted { $0.x < $1.x }
                for (a, b) in zip(row, row.dropFirst()) { #expect(b.x - a.x > 0.15, "lane \(lane)") }
            }
        }
    }

    @Test func pausingStopsTheSky() {
        let game = started()
        game.launch(word: "maple", kind: .storm, lane: 0, x: 0.5, speed: 0.1)
        run(game, seconds: 1)
        let x = game.kites.first { $0.word == "maple" }?.x
        game.pause()
        #expect(game.isPaused)
        run(game, from: 1, seconds: 30)
        #expect(game.kites.first { $0.word == "maple" }?.x == x)
        #expect(game.misses == 0)
        type("maple ", into: game)
        #expect(game.score == 0)
        game.resume()
        type("maple ", into: game)
        #expect(game.caught == 1)
    }

    @Test func stoppingEndsTheGame() {
        let game = started()
        game.launch(word: "maple", kind: .plain, lane: 0, x: 0.5, speed: 0.1)
        game.stop()
        #expect(game.isOver)
        #expect(game.kites.isEmpty)
    }
}
