import Foundation
import Testing
@testable import TypingTutorCore

/// Pausing a typing run or a game: time spent paused never counts.
struct PauseTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 10_000)
    private func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    private func type(_ text: String, into session: TypingSession, from start: Double, every step: Double) {
        for (i, c) in text.enumerated() { session.handle(.character(c), at: at(start + Double(i) * step)) }
    }

    @Test func pausedTimeIsLeftOutOfDurationAndSpeed() {
        let session = TypingSession(text: "abcdefghij")
        type("abcde", into: session, from: 0, every: 0.25)   // last key at 1.0 s
        session.pause(at: at(2))
        #expect(session.isPaused)
        #expect(session.elapsed(at: at(2)) == 2)
        #expect(session.elapsed(at: at(500)) == 2)              // the clock stands still
        session.handle(.character("f"), at: at(100))            // keys are ignored while paused
        #expect(session.position == 5)
        session.resume(at: at(302))                             // 300 s away
        #expect(!session.isPaused)
        #expect(session.pausedDuration == 300)
        #expect(session.elapsed(at: at(303)) == 3)
        type("fghij", into: session, from: 302.25, every: 0.25)  // last key at 303.25 s
        #expect(session.isFinished)
        #expect(abs(session.elapsed() - 3.25) < 1e-9)
        let m = session.metrics()
        #expect(abs(m.duration - 3.25) < 1e-9)
        // 10 correct characters = 2 words in 3.25 s.
        #expect(abs(m.netWPM - 2 / (3.25 / 60)) < 1e-6)
    }

    @Test func keyTimesAndRhythmIgnoreThePause() {
        let even = TypingSession(text: "abcdefghijkl")
        type("abcdefghijkl", into: even, from: 0, every: 0.2)

        let paused = TypingSession(text: "abcdefghijkl")
        type("abcdef", into: paused, from: 0, every: 0.2)      // last key at 1.0 s
        paused.pause(at: at(1.1))
        paused.resume(at: at(61.1))
        type("ghijkl", into: paused, from: 61.2, every: 0.2)
        for (a, b) in zip(even.keyTimes, paused.keyTimes) { #expect(abs(a - b) < 1e-9) }
        #expect(even.metrics().rhythm == paused.metrics().rhythm)
        #expect(abs(even.metrics().rhythmScore - paused.metrics().rhythmScore) < 1e-9)
        // The key after the pause is timed from the one before it, without the break.
        let g = paused.keyStats["g"]
        #expect(g.map { abs($0.averageLatency - 0.2) < 1e-9 } == true)
    }

    @Test func theTimeLimitStopsWhilePaused() {
        let session = TypingSession(text: String(repeating: "a ", count: 200), timeLimit: 60)
        session.handle(.character("a"), at: at(0))
        session.pause(at: at(30))
        #expect(session.tick(at: at(90)) == false)               // 90 s on the wall clock, 30 s of typing
        session.resume(at: at(100))                              // 70 s paused
        #expect(session.tick(at: at(129)) == false)              // 59 s of typing
        #expect(session.tick(at: at(131)) == true)
        #expect(session.isFinished)
        #expect(session.elapsed() == 60)
        #expect(session.endDate == at(130))
    }

    @Test func aPauseBeforeTheFirstKeyCostsNothing() {
        let session = TypingSession(text: "abc")
        session.pause(at: at(0))
        session.handle(.character("a"), at: at(1))
        #expect(!session.isStarted)
        session.resume(at: at(50))
        #expect(session.pausedDuration == 0)
        session.handle(.character("a"), at: at(51))
        #expect(session.elapsed(at: at(53)) == 2)
    }

    @Test func finishingWhilePausedEndsAtThePause() {
        let session = TypingSession(text: "abcdef")
        type("abc", into: session, from: 0, every: 1)
        session.pause(at: at(3))
        session.finish(at: at(40))
        #expect(session.isFinished && !session.isPaused)
        #expect(session.elapsed() == 3)
    }

    // MARK: - Games

    @Test func alphabetRaceTimeStopsWhilePaused() {
        var race = AlphabetRace(letters: Array("abc"), seed: 1)
        #expect(race.press("a", at: at(0)) == .correct)
        race.pause(at: at(1))
        #expect(race.press("b", at: at(2)) == .ignored)
        #expect(race.time(at: at(20)) == 1)
        race.resume(at: at(31))
        #expect(race.press("b", at: at(32)) == .correct)
        #expect(race.press("c", at: at(33)) == .correct)
        #expect(race.time(at: at(99)) == 3)
    }

    @Test func steppingStonesStandStillWhilePaused() {
        let game = SteppingStonesGame()
        game.start(words: WordBank.english, seed: 3)
        for c in game.nextStones[0].word { game.handle(.character(c)) }
        let sink = game.sinkLeft
        game.tick(at(0))
        game.tick(at(0.1))
        game.pause()
        #expect(game.isPaused)
        for i in 0..<50 { game.tick(at(0.2 + Double(i) * 0.1)) }
        #expect(game.sinkLeft.map { abs($0 - ((sink ?? 0) - 0.1)) < 1e-9 } == true)
        game.handle(.character("x"))
        #expect(game.input.isEmpty)
        game.resume()
        game.tick(at(10))   // the first tick after a pause only restarts the clock
        #expect(abs(game.elapsed - 0.1) < 1e-9)
        game.tick(at(10.1))
        #expect(abs(game.elapsed - 0.2) < 1e-9)
    }
}
