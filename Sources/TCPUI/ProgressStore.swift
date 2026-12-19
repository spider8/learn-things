import LearnCore
import PieceUI

/// O que o TCP grava além dos checkpoints e das leituras, nas chaves de sempre.
extension PieceProgressStore {
    static let tcpDefaults: [String: JSONValue] = ["myPieces": .bool(false), "challenges": .array([])]

    /// A Rede de bolso roda com as peças do aluno no lugar das de referência.
    var myPieces: Bool {
        get { extra("myPieces")?.bool ?? false }
        set { setExtra("myPieces", .bool(newValue)) }
    }

    /// Os desafios vencidos com pelo menos uma peça do aluno.
    var challenges: Set<String> {
        Set(extra("challenges")?.array?.compactMap(\.string) ?? [])
    }

    func setChallenge(_ id: String, won: Bool) {
        var next = challenges
        if won { next.insert(id) } else { next.remove(id) }
        guard next != challenges else { return }
        setExtra("challenges", .array(next.sorted().map(JSONValue.string)))
    }
}
