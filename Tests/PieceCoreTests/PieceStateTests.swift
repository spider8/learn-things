import Foundation
import Testing
import PieceCore
import LearnCore

/// TCP's progress file as it was saved before the mechanics left TCP: it has to open and be saved
/// back with the same keys and the same values.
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

/// Without `lastRoute`, the key doesn't appear, as in the `Codable` TCP had.
@Test func freshStateWritesTheSameKeys() throws {
    let state = PieceState(extras: ["myPieces": .bool(false), "challenges": .array([])])
    let keys = try object(JSONEncoder().encode(state)).allKeys.compactMap { $0 as? String }
    #expect(Set(keys) == ["checkpoints", "readings", "myPieces", "challenges"])
}

/// The lab uses the last version that passed every test: a failing run changes the count, but
/// doesn't remove the solved piece or the version that passed.
@Test func aFailingRunKeepsTheLastPassingVersion() {
    var saved = CheckpointProgress()
    saved.record(run: "v1", passed: 5, total: 5, allPassed: true)
    #expect(saved.solved)
    #expect(saved.passingCode == "v1")

    saved.code = "v2"
    saved.record(run: "v2", passed: 3, total: 5, allPassed: false)
    #expect(saved.solved)
    #expect(saved.passingCode == "v1")
    #expect(saved.passed == 3)

    saved.record(run: "v3", passed: 5, total: 5, allPassed: true)
    #expect(saved.passingCode == "v3")
}

/// Progress saved before `passingCode` opens without it, and the solved piece waits for its tests
/// to confirm it before going into the lab. The version that passed round-trips through the file.
@Test func solvedPiecesFromOldFilesWaitForTheirTests() throws {
    let state = try JSONDecoder().decode(PieceState.self, from: Data(savedByTCP.utf8))
    let solved = try #require(state.checkpoints["bytestream"])
    #expect(solved.passingCode == nil)
    #expect(solved.needsPassingCheck)
    #expect(state.checkpoints["reassembler"]?.needsPassingCheck == false)

    var confirmed = solved
    confirmed.passingCode = solved.code
    #expect(!confirmed.needsPassingCheck)
    let again = try JSONDecoder().decode(CheckpointProgress.self, from: JSONEncoder().encode(confirmed))
    #expect(again == confirmed)
}
