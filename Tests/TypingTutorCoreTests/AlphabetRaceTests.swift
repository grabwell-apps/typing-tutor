import Foundation
import Testing
@testable import TypingTutorCore

struct AlphabetRaceTests {
    @Test func alphabetsFollowTheLanguage() {
        let us = KeyboardLayoutMap.usQWERTY
        #expect(String(AlphabetRace.alphabet(for: .english, layout: us)) == "abcdefghijklmnopqrstuvwxyz")
        // The built-in U.S. map has no Option sequences, so ñ is left out rather than shown and untypeable.
        #expect(!AlphabetRace.alphabet(for: .spanish, layout: us).contains("ñ"))
    }

    @Test func raceTimesPressesAndPenalties() {
        var race = AlphabetRace(letters: Array("abc"), seed: 1)
        let t0 = Date(timeIntervalSinceReferenceDate: 1000)
        #expect(race.press("x", at: t0) == .ignored)          // before the start: nothing counts
        #expect(race.time(at: t0.addingTimeInterval(5)) == 0)
        #expect(race.press("A", at: t0) == .correct)          // case doesn't matter; the clock starts
        #expect(race.press("c", at: t0.addingTimeInterval(0.5)) == .wrong)
        #expect(race.press(" ", at: t0.addingTimeInterval(0.6)) == .ignored)
        #expect(race.press("b", at: t0.addingTimeInterval(1)) == .correct)
        #expect(race.press("c", at: t0.addingTimeInterval(2)) == .correct)
        #expect(race.isFinished && race.nextLetter == nil)
        #expect(race.time(at: t0.addingTimeInterval(60)) == 2 + AlphabetRace.penalty)
        #expect(race.scoreCentiseconds(at: t0) == 300)
        #expect(race.press("d", at: t0.addingTimeInterval(3)) == .ignored)
    }

    @Test func backwardRacesAndBubblesDontOverlap() {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let race = AlphabetRace(letters: letters, direction: .backward, seed: 7)
        #expect(race.nextLetter == "z")
        #expect(race.positions.count == 26)
        // Each bubble sits in its own grid cell.
        let cells = Set(race.positions.map { "\(Int($0.x * 7)),\(Int($0.y * 4))" })
        #expect(cells.count == 26)
        #expect(race.positions.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        #expect(AlphabetRace.scoreID(direction: .backward, language: .spanish) == "alphabet-race-back-es")
    }
}
