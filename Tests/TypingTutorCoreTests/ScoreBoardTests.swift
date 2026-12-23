import Foundation
import Testing
@testable import TypingTutorCore

struct ScoreBoardTests {
    private func score(_ game: String, _ value: Int, day: Double = 0) -> GameScore {
        GameScore(date: Date(timeIntervalSinceReferenceDate: day * 86_400), game: game, score: value, level: 1)
    }

    @Test func everyonesTableMergesUsersBestFirst() {
        let me = ScoreBoard.Player(id: "default", name: "Ana",
                                   scores: [score("kites", 300), score("kites", 90), score("bubbles", 999)])
        let others = [
            ScoreBoard.Player(id: "b", name: "Ben", scores: [score("kites", 500), score("kites", 50)]),
            ScoreBoard.Player(id: "c", name: "Cleo", scores: [score("kites", 300, day: -1)]),
        ]
        let top = ScoreBoard.top(game: "kites", current: me, others: others)
        #expect(top.map(\.score.score) == [500, 300, 300, 90, 50])
        #expect(top.map(\.playerName) == ["Ben", "Cleo", "Ana", "Ana", "Ben"])   // a tie goes to the earlier score
        #expect(top.map(\.isCurrentUser) == [false, false, true, true, false])
        #expect(Set(top.map(\.id)).count == top.count)
    }

    @Test func theTableKeepsTenAndCountsTheCurrentUserOnce() {
        let mine = (1...8).map { score("stones", $0 * 10) }
        let me = ScoreBoard.Player(id: "a", name: "Ana", scores: mine)
        let others = [me, ScoreBoard.Player(id: "b", name: "Ben", scores: (1...8).map { score("stones", $0 * 11) })]
        let top = ScoreBoard.top(game: "stones", current: me, others: others)
        #expect(top.count == 10)
        // 88 80 77 70 66 60 55 50 44 40: Ana's five, each once although she is also among `others`.
        #expect(top.filter { $0.playerID == "a" }.map(\.score.score) == [80, 70, 60, 50, 40])
        #expect(top.first?.score.score == 88)
    }

    @Test func racesRankTheFastestFirst() {
        let me = ScoreBoard.Player(id: "a", name: "Ana", scores: [score("alphabet-race", 1250), score("alphabet-race", 980)])
        let ben = ScoreBoard.Player(id: "b", name: "Ben", scores: [score("alphabet-race", 1100)])
        let top = ScoreBoard.top(game: "alphabet-race", current: me, others: [ben], order: .lowestFirst)
        #expect(top.map(\.score.score) == [980, 1100, 1250])
        #expect(ScoreBoard.top(game: "alphabet-race", in: me.scores, order: .lowestFirst).map(\.score) == [980, 1250])
    }

    @Test func otherUsersAreReadFromTheirProgressFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("kc-scores-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let profiles = ProfileDirectory(folder: folder, defaultName: "Ana")
        let ben = profiles.add(name: "Ben")
        let cleo = profiles.add(name: "Cleo")
        // Ben has played; Cleo has no progress file yet.
        let store = DataStore(fileURL: profiles.progressURL(for: ben))
        store.addGameScore(score("kites", 420))
        store.addGameScore(score("bubbles", 70))
        let before = try Data(contentsOf: #require(profiles.progressURL(for: ben)))

        let players = ScoreBoard.otherPlayers(in: profiles)
        #expect(players.map(\.name) == ["Ben", "Cleo"])
        #expect(players.first { $0.id == ben.id }?.scores.map(\.score).sorted() == [70, 420])
        #expect(players.first { $0.id == cleo.id }?.scores.isEmpty == true)
        // Read-only: the file is untouched.
        #expect(try Data(contentsOf: #require(profiles.progressURL(for: ben))) == before)

        let me = ScoreBoard.Player(id: profiles.currentID, name: profiles.current.name, scores: [score("kites", 100)])
        let top = ScoreBoard.top(game: "kites", current: me, others: players)
        #expect(top.map(\.playerName) == ["Ben", "Ana"])
    }

    @Test func storeTopScoresBreakTiesByDate() {
        let store = DataStore(fileURL: nil)
        store.addGameScore(score("wordrain", 200, day: 2))
        store.addGameScore(score("wordrain", 200, day: 1))
        store.addGameScore(score("wordrain", 300, day: 3))
        let top = store.topScores(game: "wordrain")
        #expect(top.map(\.score) == [300, 200, 200])
        #expect(top[1].date < top[2].date)
    }
}
