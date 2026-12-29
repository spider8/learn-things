import LearnCore
import PieceUI

/// O que o TCP grava além dos checkpoints e das leituras, nas chaves de sempre.
extension PieceProgressStore {
    static let tcpDefaults: [String: JSONValue] = ["myPieces": .bool(false), "challenges": .array([]), "challengePieces": .object([:])]

    /// A Rede de bolso roda com as peças do aluno no lugar das de referência.
    var myPieces: Bool {
        get { extra("myPieces")?.bool ?? false }
        set { setExtra("myPieces", .bool(newValue)) }
    }

    /// Os desafios vencidos com pelo menos uma peça do aluno.
    var challenges: Set<String> {
        Set(extra("challenges")?.array?.compactMap(\.string) ?? [])
    }

    /// Há desafio vencido no arquivo do outro idioma. Lê do disco.
    var hasChallengesInOtherLanguage: Bool { extraInOtherLanguage("challenges")?.array?.isEmpty == false }

    /// Com que versão das peças cada desafio foi vencido. Falta nas vitórias gravadas antes de
    /// este campo existir.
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
