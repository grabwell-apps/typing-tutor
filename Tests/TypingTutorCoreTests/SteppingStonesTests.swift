import Foundation
import Testing
@testable import TypingTutorCore

struct SteppingStonesTests {
    private func started(seed: UInt64 = 42) -> SteppingStonesGame {
        let game = SteppingStonesGame()
        game.start(words: WordBank.english, seed: seed)
        return game
    }

    private func type(_ word: String, into game: SteppingStonesGame) {
        for c in word { game.handle(.character(c)) }
    }

    @Test func everyRowHasThreeUnambiguousStones() {
        let game = started()
        #expect(game.rows.count == SteppingStonesGame.rowsToCross + 1)
        #expect(game.rows[0].isEmpty)
        for (index, row) in game.rows.enumerated().dropFirst() {
            #expect(row.count == SteppingStonesGame.lanes, "row \(index)")
            let words = row.map(\.word)
            #expect(Set(words.compactMap(\.first)).count == words.count, "row \(index): \(words)")
            for a in words { for b in words where a != b { #expect(!a.hasPrefix(b), "\(a) / \(b)") } }
            let range = SteppingStonesGame.lengthRange(row: index)
            for stone in row where !stone.golden { #expect(range.contains(stone.word.count), "\(stone.word) in row \(index)") }
        }
    }

    @Test func typingAWordHopsAndStartsTheStoneSinking() {
        let game = started()
        #expect(game.sinkLeft == nil) // safe on the bank
        let target = game.nextStones[2]
        type(target.word, into: game)
        #expect(game.row == 1)
        #expect(game.lane == 2)
        #expect(game.input.isEmpty)
        #expect(game.score >= target.word.count * 10)
        #expect(game.sinkLeft == SteppingStonesGame.sinkTime(row: 1))
        #expect(game.lastEvent == .hop(points: game.score))
    }

    @Test func aWrongWordCostsTime() {
        let game = started()
        type(game.nextStones[0].word, into: game)
        let before = game.sinkLeft ?? 0
        type("zzq", into: game)
        #expect(!game.inputMatches)
        game.handle(.character(" "))
        #expect(game.input.isEmpty)
        #expect(abs((game.sinkLeft ?? 0) - (before - 0.5)) < 1e-9)
        #expect(game.lastEvent == .miss)
    }

    @Test func sinkingCostsALifeAndThreeSplashesEndTheGame() {
        let game = started()
        type(game.nextStones[1].word, into: game)
        let oldNext = game.nextStones.map(\.word)
        var t = Date(timeIntervalSince1970: 0)
        game.tick(t)
        // 0.1 s steps (the game clamps longer gaps) until the first splash.
        while game.livesLeft == SteppingStonesGame.lives { t += 0.1; game.tick(t) }
        #expect(game.livesLeft == SteppingStonesGame.lives - 1)
        #expect(game.state == .playing)
        #expect(game.row == 1)
        #expect(game.nextStones.map(\.word) != oldNext || game.nextStones.count == 3)
        while game.state == .playing { t += 0.1; game.tick(t) }
        #expect(game.state == .lost)
        #expect(game.livesLeft == 0)
    }

    @Test func crossingTheRiverWins() {
        let game = started()
        while game.state == .playing { type(game.nextStones[0].word, into: game) }
        #expect(game.state == .won)
        #expect(game.row == SteppingStonesGame.rowsToCross)
        #expect(game.hops == SteppingStonesGame.rowsToCross)
        #expect(game.score > 500 + SteppingStonesGame.lives * 200)
    }

    @Test func stonesSinkFasterFurtherAcross() {
        #expect(SteppingStonesGame.sinkTime(row: 1) > SteppingStonesGame.sinkTime(row: 10))
        #expect(SteppingStonesGame.sinkTime(row: 20) >= 2.8)
    }

    @Test func backspaceEditsAndInputMatchesPrefixes() {
        let game = started()
        let word = game.nextStones[0].word
        game.handle(.character(word.first!))
        #expect(game.inputMatches)
        game.handle(.character("#"))
        #expect(!game.inputMatches)
        game.handle(.backspace)
        #expect(game.input == String(word.first!))
    }
}
