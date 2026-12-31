import LearnCore
import PieceUI

/// What TCP saves besides the checkpoints and readings, under the usual keys.
extension PieceProgressStore {
    static let tcpDefaults: [String: JSONValue] = ["myPieces": .bool(false), "challenges": .array([]), "challengePieces": .object([:])]

    /// The pocket network runs with the learner's pieces in place of the reference ones.
    var myPieces: Bool {
        get { extra("myPieces")?.bool ?? false }
        set { setExtra("myPieces", .bool(newValue)) }
    }

    /// The challenges beaten with at least one of the learner's pieces.
    var challenges: Set<String> {
        Set(extra("challenges")?.array?.compactMap(\.string) ?? [])
    }

    /// There is a beaten challenge in the other language's file. Reads from disk.
    var hasChallengesInOtherLanguage: Bool { extraInOtherLanguage("challenges")?.array?.isEmpty == false }

    /// Which version of the pieces each challenge was beaten with. Missing in wins saved before
    /// this field existed.
    var challengePieces: [String: String] {
        guard case .object(let saved) = extra("challengePieces") else { return [:] }
        return saved.compactMapValues(\.string)
    }

    func setChallenge(_ id: String, won: Bool, pieces: String) {
        var wins = challenges
        var versions = challengePieces
        if won { wins.insert(id) } else { wins.remove(id) }
        versions[id] = won ? pieces : nil
        setExtra("challenges", .array(wins.sorted().map(JSONValue.string)))
        setExtra("challengePieces", .object(versions.mapValues(JSONValue.string)))
    }
}
