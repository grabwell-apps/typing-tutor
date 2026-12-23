import Foundation

/// Top-score tables: one user's own, or everyone's on this Mac.
public enum ScoreBoard {
    /// Most games rank the highest score first; races that store a time rank the lowest first.
    public enum Order: Sendable {
        case highestFirst, lowestFirst
    }

    /// One user's scores.
    public struct Player: Hashable, Sendable {
        public var id: String
        public var name: String
        public var scores: [GameScore]

        public init(id: String, name: String, scores: [GameScore]) {
            self.id = id
            self.name = name
            self.scores = scores
        }
    }

    /// A score in the shared table, with who made it.
    public struct Entry: Identifiable, Hashable, Sendable {
        public var score: GameScore
        public var playerID: String
        public var playerName: String
        public var isCurrentUser: Bool
        /// Unique even if two progress files share a score (a copied file).
        public var id: String { playerID + "/" + score.id.uuidString }
    }

    /// True if `a` ranks above `b`: the better score, or on a tie the earlier one.
    public static func ranksAbove(_ a: GameScore, _ b: GameScore, order: Order = .highestFirst) -> Bool {
        if a.score != b.score { return order == .highestFirst ? a.score > b.score : a.score < b.score }
        return a.date < b.date
    }

    /// Best first.
    public static func ranked(_ scores: [GameScore], order: Order = .highestFirst) -> [GameScore] {
        scores.sorted { ranksAbove($0, $1, order: order) }
    }

    /// One game's best scores among `scores`.
    public static func top(game: String, in scores: [GameScore], order: Order = .highestFirst, limit: Int = 10) -> [GameScore] {
        Array(ranked(scores.filter { $0.game == game }, order: order).prefix(limit))
    }

    /// One game's best scores across all users: the current user's (from the open progress file) and everyone
    /// else's. A player listed twice (the current user also among `others`) counts once.
    public static func top(game: String, current: Player, others: [Player], order: Order = .highestFirst,
                           limit: Int = 10) -> [Entry] {
        var entries: [Entry] = []
        for player in [current] + others.filter({ $0.id != current.id }) {
            for score in player.scores where score.game == game {
                entries.append(Entry(score: score, playerID: player.id, playerName: player.name,
                                     isCurrentUser: player.id == current.id))
            }
        }
        return Array(entries.sorted { ranksAbove($0.score, $1.score, order: order) }.prefix(limit))
    }

    /// The other users on this Mac, with their game scores read from their progress files. Nothing is written;
    /// a missing or unreadable file gives no scores.
    public static func otherPlayers(in directory: ProfileDirectory) -> [Player] {
        directory.profiles.filter { $0.id != directory.currentID }.map { profile in
            Player(id: profile.id, name: profile.name,
                   scores: directory.progressURL(for: profile).map(gameScores(at:)) ?? [])
        }
    }

    /// The game scores in a progress file, without decoding the rest of it.
    public static func gameScores(at url: URL) -> [GameScore] {
        guard let raw = try? Data(contentsOf: url),
              let file = try? JSONDecoder.iso.decode(ScoresOnly.self, from: raw) else { return [] }
        return file.gameScores ?? []
    }

    private struct ScoresOnly: Decodable {
        var gameScores: [GameScore]?
    }
}
