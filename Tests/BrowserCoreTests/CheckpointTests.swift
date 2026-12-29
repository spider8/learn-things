import Foundation
import LearnCore
import PieceCore
import Testing
@testable import BrowserCore
@testable import BrowserUI

@Test(arguments: AppLanguage.allCases)
func checkpointsLoadInOrder(language: AppLanguage) {
    let parts = books[language]!
    let order = [
        ["tokenizer", "tree"],
        ["cssParser", "selectors", "cascade"],
        ["boxes", "blocks", "lines", "inline"],
        ["paint", "hitTest", "navigation"],
    ]
    #expect(parts.map { $0.checkpoints.map(\.id) } == order)
    #expect(allCheckpoints(language).map(\.number) == Array(1...order.joined().count))
    for checkpoint in allCheckpoints(language) {
        #expect(!checkpoint.solution.isEmpty, "\(checkpoint.id)")
        #expect(!checkpoint.solution.contains("---------- Checkpoint"), "\(checkpoint.id)")
        #expect(!checkpoint.pieces.isEmpty, "\(checkpoint.id)")
    }
}

/// Cada peça que o aluno escreve existe na referência: é ela que entra nos testes no lugar dele.
@Test func everyPieceIsExportedByTheReference() async throws {
    let exported = Set(try #require(await engine.pieces.perform { try? engine.pieces.exportedNames() }))
    for checkpoint in allCheckpoints(.en) {
        for piece in checkpoint.pieces {
            #expect(exported.contains(piece), "\(checkpoint.id): \(piece) não está em __reference")
        }
    }
}

@Test(arguments: allIDs)
func solutionPassesEveryTestInBothLanguages(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, checkpoint.solution, language: language), "\(id) [\(language.rawValue)] não rodou")
        #expect(runs.count >= 6, "\(id) [\(language.rawValue)]")
        for run in runs where !run.passed {
            Issue.record("\(id) [\(language.rawValue)]: \(run.name) falhou com a solução: \(String(describing: run.firstFailure))")
        }
    }
}

/// Um retângulo sem área não muda um pixel: uma pintura que o pula está certa, e a que o emite
/// também. O de uma borda que falta continua reprovado, em `wrong-answers.json`.
@Test(arguments: AppLanguage.allCases)
func paintMaySkipWhatDrawsNothing(language: AppLanguage) async throws {
    let paint = try #require(checkpoint("paint", language))
    let guarding = "w > 0 && visible(color)"
    #expect(paint.solution.contains(guarding))
    let skipping = paint.solution.replacingOccurrences(of: guarding, with: "w > 0 && width > 0 && height > 0 && visible(color)")
    let runs = try #require(await results(paint, skipping, language: language))
    for run in runs { #expect(run.passed, "\(run.name): \(String(describing: run.firstFailure))") }
}

/// A árvore de um passo que passou chega em linhas, com o recuo, e não como uma lista entre aspas.
@Test func aRightTreeIsReadInLines() async throws {
    let tree = try #require(checkpoint("tree", .pt))
    let runs = try #require(await results(tree, tree.solution, language: .pt))
    let lines = runs.flatMap(\.steps).compactMap(\.actualLines)
    #expect(!lines.isEmpty)
    #expect(lines.allSatisfy { $0.contains { $0.hasPrefix(" ") } })
}

/// O código inicial carrega e falha numa conferência, com esperado e obtido, e não numa exceção
/// nem por tempo.
@Test(arguments: allIDs)
func starterFailsOnAnExpectationInBothLanguages(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, checkpoint.starter, language: language), "\(id) [\(language.rawValue)] não rodou")
        let failed = runs.filter { !$0.passed }
        #expect(failed.count >= runs.count - 1, "\(id) [\(language.rawValue)]: o código inicial passa em testes demais")
        for run in failed {
            #expect(run.outcome == .failed, "\(id) [\(language.rawValue)]: \(run.name)")
            let step = try #require(run.firstFailure)
            #expect(step.kind == .check, "\(id) [\(language.rawValue)]: \(run.name)")
        }
    }
}

struct WrongAnswer: Decodable, CustomTestStringConvertible, Sendable {
    let checkpoint: String
    let mistake: String
    let find: String
    let replace: String

    var testDescription: String { "\(checkpoint): \(mistake)" }
}

private let wrongAnswers: [WrongAnswer] = {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("WrongAnswers.json")
    return (try? JSONDecoder().decode([WrongAnswer].self, from: Data(contentsOf: url))) ?? []
}()

@Test func everyCheckpointHasWrongAnswers() {
    for id in allIDs {
        #expect(wrongAnswers.filter { $0.checkpoint == id }.count >= 3, "\(id): menos de 3 respostas erradas")
    }
}

/// Cada erro plausível é pego por algum teste, nos dois idiomas.
@Test(arguments: wrongAnswers)
func wrongAnswerFailsSomeTest(_ wrong: WrongAnswer) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(wrong.checkpoint, language))
        #expect(checkpoint.solution.components(separatedBy: wrong.find).count == 2,
                "\(wrong.checkpoint) [\(language.rawValue)]: o trecho precisa aparecer uma vez só na solução")
        let code = checkpoint.solution.replacingOccurrences(of: wrong.find, with: wrong.replace)
        guard let runs = await results(checkpoint, code, language: language) else { continue }
        #expect(runs.contains { !$0.passed }, "\(wrong.checkpoint) [\(language.rawValue)]: \(wrong.mistake) passou em tudo")
    }
}
