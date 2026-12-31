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

/// Every piece the learner writes exists in the reference: that is what goes into the tests in its place.
@Test func everyPieceIsExportedByTheReference() async throws {
    let exported = Set(try #require(await engine.pieces.perform { try? engine.pieces.exportedNames() }))
    for checkpoint in allCheckpoints(.en) {
        for piece in checkpoint.pieces {
            #expect(exported.contains(piece), "\(checkpoint.id): \(piece) is not in __reference")
        }
    }
}

@Test(arguments: allIDs)
func solutionPassesEveryTestInBothLanguages(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, checkpoint.solution, language: language), "\(id) [\(language.rawValue)] did not run")
        #expect(runs.count >= 6, "\(id) [\(language.rawValue)]")
        for run in runs where !run.passed {
            Issue.record("\(id) [\(language.rawValue)]: \(run.name) failed with the solution: \(String(describing: run.firstFailure))")
        }
    }
}

/// A rectangle with no area changes no pixel: a paint that skips it is correct, and so is one that
/// emits it. A missing border's rectangle still fails, in `wrong-answers.json`.
@Test(arguments: AppLanguage.allCases)
func paintMaySkipWhatDrawsNothing(language: AppLanguage) async throws {
    let paint = try #require(checkpoint("paint", language))
    let guarding = "w > 0 && visible(color)"
    #expect(paint.solution.contains(guarding))
    let skipping = paint.solution.replacingOccurrences(of: guarding, with: "w > 0 && width > 0 && height > 0 && visible(color)")
    let runs = try #require(await results(paint, skipping, language: language))
    for run in runs { #expect(run.passed, "\(run.name): \(String(describing: run.firstFailure))") }
}

/// The tree from a step that passed arrives as lines, indented, and not as a quoted list.
@Test func aRightTreeIsReadInLines() async throws {
    let tree = try #require(checkpoint("tree", .pt))
    let runs = try #require(await results(tree, tree.solution, language: .pt))
    let lines = runs.flatMap(\.steps).compactMap(\.actualLines)
    #expect(!lines.isEmpty)
    #expect(lines.allSatisfy { $0.contains { $0.hasPrefix(" ") } })
}

/// The starter code loads and fails on a check, with expected and actual values, not with an
/// exception or a timeout.
@Test(arguments: allIDs)
func starterFailsOnAnExpectationInBothLanguages(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, checkpoint.starter, language: language), "\(id) [\(language.rawValue)] did not run")
        let failed = runs.filter { !$0.passed }
        #expect(failed.count >= runs.count - 1, "\(id) [\(language.rawValue)]: the starting code passes too many tests")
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
        #expect(wrongAnswers.filter { $0.checkpoint == id }.count >= 3, "\(id): fewer than 3 wrong answers")
    }
}

/// Each plausible mistake is caught by some test, in both languages.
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
