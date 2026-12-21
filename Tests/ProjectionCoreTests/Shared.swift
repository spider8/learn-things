import Foundation
import LearnCore
import PieceCore
@testable import ProjectionCore

let resources = ProjectionSources.resourceDirectory
let sources = try! ProjectionSources.load(from: resources)
let engine = ProjectionEngine(sources: sources)

/// Os livros das partes, por idioma, na ordem do curso.
let books: [AppLanguage: [CheckpointBook]] = Dictionary(uniqueKeysWithValues: AppLanguage.allCases.map { language in
    (language, ProjectionPart.allCases.map { try! CheckpointBook.load(from: resources, sources: sources, part: $0, language: language) })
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
