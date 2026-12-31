import Foundation
import LearnCore
import PieceCore
import Testing
@testable import EditorCore
@testable import EditorUI

@Test(arguments: AppLanguage.allCases)
func checkpointsLoadInOrder(language: AppLanguage) {
    let parts = books[language]!
    #expect(parts.map { $0.checkpoints.map(\.id) } == [
        ["lines", "gap", "pieces", "lineIndex"],
        ["keys", "cursor", "insert", "view"],
        ["words", "find", "grammar", "ranges", "operators", "textobjects"],
        ["undo", "repeat"],
    ])
    #expect(allCheckpoints(language).map(\.number) == Array(1...16))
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

/// The figure is chosen by the snapshot's shape: every snapshot has to be one of the three, and a
/// checkpoint with its own figure has at least one snapshot of it, in the solution and in the
/// starter code.
@Test(arguments: allIDs)
func picturesHaveAShapeTheScreenDraws(id: String) async throws {
    let checkpoint = try #require(checkpoint(id, .en))
    for code in [checkpoint.solution, checkpoint.starter] {
        let runs = try #require(await results(checkpoint, code, language: .en))
        let snaps = runs.flatMap(\.steps).flatMap { [$0.snap, $0.ref] }.compactMap { $0 }
        for snap in snaps where snap != .null {
            let shapes = [GapShot(snap) != nil, PiecesShot(snap) != nil, ScreenShot(snap) != nil]
            #expect(shapes.filter { $0 }.count == 1, "\(id): snapshot with no known shape \(snap)")
        }
        switch checkpoint.view {
        case "gap": #expect(snaps.contains { GapShot($0) != nil }, "\(id): no snapshot of the gap buffer")
        case "pieces": #expect(snaps.contains { PiecesShot($0) != nil }, "\(id): no snapshot of the piece table")
        case "screen": #expect(snaps.contains { ScreenShot($0) != nil }, "\(id): no snapshot of the screen")
        case nil: break
        case let other: Issue.record("\(id): unknown figure \(other ?? "")")
        }
    }
}

/// An infinite loop in a piece stops only the tests that call it, through each test's deadline.
@Test func infiniteLoopTimesOutOneTestOnly() async throws {
    let checkpoint = try #require(checkpoint("lineIndex", .en))
    let looping = checkpoint.solution.replacingOccurrences(of: "rowOf(offset: number): number {", with: "rowOf(offset: number): number {\n    while (true) {}")
    #expect(looping != checkpoint.solution)
    let runs = try #require(await results(checkpoint, looping, language: .en))
    #expect(runs.contains { $0.outcome == .timedOut })
    #expect(runs.contains { $0.passed }, "the tests that do not call rowOf still pass")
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

/// `i"` up to the last letter, inclusive, is the same range as up to the quote, exclusive: both answers pass.
@Test(arguments: AppLanguage.allCases)
func theInclusiveQuotesAreRightToo(language: AppLanguage) async throws {
    let checkpoint = try #require(checkpoint("textobjects", language))
    let kind = "const kind: Kind = around || count > 1 ? 'inclusive' : 'exclusive';"
    #expect(checkpoint.solution.contains(kind))
    let code = checkpoint.solution.replacingOccurrences(of: kind, with: """
        const inside = !around && count < 2 && end > start;
          if (inside) end--;
          const kind: Kind = inside || around || count > 1 ? 'inclusive' : 'exclusive';
        """)
    let runs = try #require(await results(checkpoint, code, language: language))
    #expect(!runs.isEmpty)
    #expect(runs.filter { !$0.passed }.map(\.name) == [])
}
