import Foundation
import Testing
import PieceCore
import LearnCore

/// O arquivo de progresso do TCP como ele era gravado antes de a mecânica sair do TCP: tem de
/// abrir e ser gravado de volta com as mesmas chaves e os mesmos valores.
private let savedByTCP = """
{"checkpoints":{"bytestream":{"code":"class ByteStream {}\\n","solved":true,"passed":11,"total":11,"hintsShown":2,"sawSolution":false},
"reassembler":{"solved":false,"passed":3,"total":12,"hintsShown":0,"sawSolution":true}},
"lastRoute":"checkpoint:reassembler","myPieces":true,"challenges":["desafio-perdas"],"readings":["camadas","perda"]}
"""

private func object(_ data: Data) throws -> NSDictionary {
    try #require(JSONSerialization.jsonObject(with: data) as? NSDictionary)
}

@Test func progressSavedBeforeTheExtractionRoundTrips() throws {
    let state = try JSONDecoder().decode(PieceState.self, from: Data(savedByTCP.utf8))
    #expect(state.lastRoute == "checkpoint:reassembler")
    #expect(state.readings == ["camadas", "perda"])
    #expect(state.checkpoints["bytestream"]?.solved == true)
    #expect(state.checkpoints["bytestream"]?.hintsShown == 2)
    #expect(state.checkpoints["reassembler"]?.code == nil)
    #expect(state.extras == ["myPieces": .bool(true), "challenges": .array([.string("desafio-perdas")])])

    let written = try JSONEncoder().encode(state)
    #expect(try object(written) == object(Data(savedByTCP.utf8)))
}

@Test func missingFieldsFallBackToDefaults() throws {
    let state = try JSONDecoder().decode(PieceState.self, from: Data(#"{"checkpoints":{"x":{"passed":2}}}"#.utf8))
    #expect(state.lastRoute == nil)
    #expect(state.readings.isEmpty)
    #expect(state.extras.isEmpty)
    #expect(state.checkpoints["x"]?.passed == 2)
    #expect(state.checkpoints["x"]?.total == 0)
}

/// Sem `lastRoute`, a chave não aparece, como no `Codable` que o TCP tinha.
@Test func freshStateWritesTheSameKeys() throws {
    let state = PieceState(extras: ["myPieces": .bool(false), "challenges": .array([])])
    let keys = try object(JSONEncoder().encode(state)).allKeys.compactMap { $0 as? String }
    #expect(Set(keys) == ["checkpoints", "readings", "myPieces", "challenges"])
}
