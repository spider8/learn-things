import Foundation
import LearnCore
import PieceCore
import Testing
@testable import DatabaseCore

@Test(arguments: AppLanguage.allCases)
func checkpointsLoadInOrder(language: AppLanguage) {
    let parts = books[language]!
    #expect(parts.map { $0.checkpoints.map(\.id) } == [["varint", "record", "page", "pager"], ["cursor", "insert", "delete", "index"], ["catalog", "operators", "join", "planner"], ["wal", "recovery", "backfill", "snapshot"], ["affinity", "alter", "shm"]])
    #expect(allCheckpoints(language).map(\.number) == Array(1...19))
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

/// Calling a missing piece also throws: a test made only of refusals would pass with an empty file.
@Test(arguments: allIDs)
func emptyFilePassesNoTest(id: String) async throws {
    for language in AppLanguage.allCases {
        let checkpoint = try #require(checkpoint(id, language))
        let runs = try #require(await results(checkpoint, "", language: language), "\(id) [\(language.rawValue)] did not run")
        #expect(runs.filter(\.passed).map(\.name) == [], "\(id) [\(language.rawValue)]")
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
        #expect(failed.count == runs.count, "\(id) [\(language.rawValue)]: the starting code passes some test")
        for run in failed {
            #expect(run.outcome == .failed, "\(id) [\(language.rawValue)]: \(run.name)")
            let step = try #require(run.firstFailure)
            #expect(step.kind == .check, "\(id) [\(language.rawValue)]: \(run.name)")
        }
    }
}

/// Checkpoints with a figure have a picture for every step the test draws.
@Test(arguments: allIDs)
func picturesHaveTheShapeTheScreenDraws(id: String) async throws {
    let checkpoint = try #require(checkpoint(id, .en))
    guard let view = checkpoint.view else { return }
    let runs = try #require(await results(checkpoint, checkpoint.solution, language: .en))
    let snaps = runs.flatMap(\.steps).compactMap(\.snap)
    #expect(!snaps.isEmpty, "\(id): no step with a snapshot")
    for snap in snaps {
        switch view {
        case "page":
            for key in ["start", "header", "pointers", "free", "cells"] {
                #expect(snap[key]?.int != nil, "\(id): \(key) is missing")
            }
            let total = ["start", "header", "pointers", "free", "cells"].compactMap { snap[$0]?.int }.reduce(0, +)
            #expect(total == 4096, "\(id): the areas add up to \(total)")
        case "tree":
            let levels = try #require(snap["levels"]?.array, "\(id): levels is missing")
            #expect(!levels.isEmpty)
            for node in levels.flatMap({ $0.array ?? [] }) {
                #expect(node["page"]?.int != nil && node["leaf"]?.bool != nil && node["keys"]?.array != nil, "\(id): node \(node)")
            }
        default:
            Issue.record("\(id): unknown figure \(view)")
        }
    }
}

@Test func infiniteLoopTimesOutOneTestOnly() async throws {
    let checkpoint = try #require(checkpoint("varint", .en))
    let looping = checkpoint.solution.replacingOccurrences(
        of: "function getVarint(",
        with: "function getVarint(...a: any[]): any { while (true) {} }\nfunction unusedGetVarint("
    )
    #expect(looping != checkpoint.solution)
    let runs = try #require(await results(checkpoint, looping, language: .en))
    #expect(runs.contains { $0.outcome == .timedOut })
    #expect(runs.contains { $0.passed }, "the tests that do not read varints still pass")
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
