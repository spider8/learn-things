import Foundation
import LearnCore
import PieceCore
@testable import EditorCore

let resources = EditorSources.resourceDirectory
let sources = try! EditorSources.load(from: resources)
let engine = EditorEngine(sources: sources)

/// The books of the four parts, by language, in course order.
let books: [AppLanguage: [CheckpointBook]] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { language in
    (language, EditorPart.allCases.map { try! CheckpointBook.load(from: resources, sources: sources, part: $0, language: language) })
})

func allCheckpoints(_ language: AppLanguage) -> [Checkpoint] {
    books[language]!.flatMap(\.checkpoints)
}

let allIDs = allCheckpoints(.en).map(\.id)

func checkpoint(_ id: String, _ language: AppLanguage) -> Checkpoint? {
    allCheckpoints(language).first { $0.id == id }
}

func results(_ checkpoint: Checkpoint, _ code: String, language: AppLanguage) async -> [TestResult]? {
    let outcome = await engine.pieces.test(checkpoint, code: code, language: language)
    guard case .ran(let results) = outcome else { return nil }
    return results
}

/// The solutions of all the checkpoints as learner files, the way the pocket editor receives them.
func solutionPieces(_ language: AppLanguage) -> [MinePiece] {
    allCheckpoints(language).map { MinePiece(file: SourceFile(name: $0.id, code: $0.solution), names: $0.pieces) }
}
