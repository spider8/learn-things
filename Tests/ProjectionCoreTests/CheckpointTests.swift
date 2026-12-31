import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore
@testable import ProjectionUI

@Test(arguments: AppLanguage.allCases)
func checkpointsLoadInOrder(language: AppLanguage) {
    let parts = books[language]!
    let order = [
        ["plane", "line", "motion"],
        ["axes", "iso", "diamond"],
        ["box", "visibility", "light"],
        ["camera", "perspective", "clip"],
        ["signal"],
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

/// The starter code loads and fails every test, on a check with expected and actual values, not
/// with an exception or a timeout.
@Test(arguments: allIDs)
func starterFailsOnAnExpectationInBothLanguages(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, checkpoint.starter, language: language), "\(id) [\(language.rawValue)] did not run")
        let failed = runs.filter { !$0.passed }
        #expect(runs.filter(\.passed).map(\.name) == [], "\(id) [\(language.rawValue)]: the starting code passes with nothing written")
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

/// The four mistakes the course promises to catch: the flipped sign of Z, degrees treated as
/// radians, the swapped vertex order and dividing before clipping.
@Test func theNamedMistakesAreAmongTheWrongAnswers() {
    let expected = [("iso", "/ 2 + z]"), ("axes", "const angle = degrees;"), ("box", "[0, 1, 2, 3],"), ("clip", "a[0] / a[2]")]
    for (id, replacement) in expected {
        #expect(wrongAnswers.contains { $0.checkpoint == id && $0.replace.contains(replacement) }, "\(id): the mistake with \(replacement) is missing")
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
