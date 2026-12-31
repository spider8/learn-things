import Foundation
import Testing
@testable import ParsersCore
import LearnCore

@MainActor
@Test func slrTablesAreBuiltOncePerEngine() throws {
    let engine = try GuideEngine(language: .en)
    let first = try #require(engine.slrTables())
    let before = engine.evaluations
    let again = try #require(engine.slrTables())
    #expect(engine.evaluations == before)
    #expect(again.states.count == first.states.count)
}

@MainActor
@Test func aTraceRunsOncePerInputAndLanguage() throws {
    let engine = try GuideEngine(language: .en)
    let first = try engine.lrTrace("1 + 2 * 3")
    let count = engine.evaluations
    let again = try engine.lrTrace("1 + 2 * 3")
    #expect(engine.evaluations == count)
    // The cache returns the same trace, with the same node ids.
    #expect(again.steps.last?.roots.first?.id == first.steps.last?.roots.first?.id)

    _ = try engine.lrTrace("(1 + 2) * 3")
    #expect(engine.evaluations == count + 1)

    engine.setLanguage(.pt)
    let portuguese = try engine.lrTrace("1 + 2 * 3")
    #expect(engine.evaluations == count + 2)
    #expect(portuguese.steps.last?.msg != first.steps.last?.msg)
}

@MainActor
@Test func operatorTablesWithTheSameEntriesShareTheCache() throws {
    let engine = try GuideEngine(language: .en)
    var table = OperatorTable.standard
    _ = engine.pratt("1 + 2", operators: table)
    let count = engine.evaluations
    // Same content assembled in another order: the JS expression has to come out the same.
    table.entries = Dictionary(uniqueKeysWithValues: table.entries.sorted { $0.key > $1.key })
    _ = engine.pratt("1 + 2", operators: table)
    #expect(engine.evaluations == count)
}

/// Two bridges that declare the same name can't coexist: the one installed second fails entirely,
/// and its diagram vanishes.
@MainActor
@Test func grammarAndLRBridgesWorkInEitherOrder() throws {
    let grammarFirst = try GuideEngine(language: .en)
    _ = try grammarFirst.syntaxTrees("1 + 2")
    #expect(grammarFirst.slrTables() != nil)
    #expect(try grammarFirst.lrTrace("1 + 2").ok)

    let lrFirst = try GuideEngine(language: .en)
    #expect(lrFirst.slrTables() != nil)
    #expect(try lrFirst.syntaxTrees("(1 + 2) * 3").ast.label == "*")
}

@MainActor
@Test(.timeLimit(.minutes(1)), arguments: AppLanguage.allCases)
func theWatchdogStopsARunawayEvaluation(_ language: AppLanguage) throws {
    #expect(Watchdog.isAvailable)
    let engine = try GuideEngine(language: language, timeLimit: 0.2)
    // The deadline is CPU time, so the wall clock doesn't say whether it applied. The loop would
    // only end by itself in 30 s and return 1: without the cut, the deadline message doesn't come
    // out.
    let runaway = "(() => { const end = Date.now() + 30000; while (Date.now() < end) {} return 1; })()"
    let error = try #require(throws: GuideEngineError.self) { try engine.evaluate(runaway, as: Int.self) }
    #expect(error.message.hasPrefix(language.t("The diagram took more than", "O diagrama levou mais de")))

    // The failure is kept: the next redraw doesn't wait out the deadline again.
    let count = engine.evaluations
    #expect(throws: GuideEngineError.self) { try engine.evaluate(runaway, as: Int.self) }
    #expect(engine.evaluations == count)

    // And the engine keeps serving the other diagrams.
    #expect(try engine.lrTrace("1 + 2").ok)
}

/// The watchdog stays armed from one evaluation to the next: the deadline has to apply to each one,
/// not to the sum.
@MainActor
@Test(.timeLimit(.minutes(1))) func theTimeLimitAppliesToEachEvaluation() throws {
    let engine = try GuideEngine(language: .en, timeLimit: 0.4)
    for i in 0..<6 {
        let busy = "(() => { const end = Date.now() + 150; let n = \(i); while (Date.now() < end) n++; return 1; })()"
        #expect(try engine.evaluate(busy, as: Int.self) == 1)
    }
}

@MainActor
@Test func packratGetsMoreTimeThanTheOtherDiagrams() throws {
    let engine = try GuideEngine(language: .en, timeLimit: 0.01)
    #expect(engine.packratCalls().count == 12)
}

@Test func inputLimitsCoverTheGuideExamples() {
    let presets = ["1 + 2 * 3", "(1 + 2) * 3", "8 - 3 - 2", "1 + * 2", "1 + )", "a = b = c", "f(x, y)", "a ? b : c"]
    for preset in presets { #expect(InputLimit.stepByStep.admits(preset)) }
    #expect(InputLimit.prattLab.admits("1 + 2 * 3 ^ 2 ^ 2 - 4"))
    #expect(InputLimit.stepByStep.admits(String(repeating: "1", count: 60)))
    #expect(!InputLimit.stepByStep.admits(String(repeating: "1", count: 61)))
}

@Test(arguments: AppLanguage.allCases)
func anInputOverTheLimitIsNotRun(_ language: AppLanguage) throws {
    let limit = InputLimit(maxLength: 5)
    var calls = 0
    let long = limit.run("1 + 2 + 3", language: language) { _ in calls += 1; return 0 }
    #expect(calls == 0)
    guard case .failure(let error) = long else { Issue.record("expected a failure"); return }
    #expect(error.message.contains("9"))
    #expect(error.message.contains("5"))
    #expect(error.message.hasPrefix(language.t("The input has", "A entrada tem")))

    let short = limit.run("1 + 2", language: language) { source in calls += 1; return source.count }
    #expect(calls == 1)
    #expect(try short.get() == 5)
    #expect(limit.violation("1 + 2", language: language) == nil)
}

@Test func anEngineErrorFromTheBodyReachesTheResult() {
    let result: Result<Int, GuideEngineError> = InputLimit.stepByStep.run("1", language: .en) { _ in
        throw GuideEngineError(message: "boom")
    }
    #expect(throws: GuideEngineError.self) { try result.get() }
}

@Test func boundedCacheDropsTheOldestEntry() {
    let cache = BoundedCache<Int, String>(capacity: 2)
    var computed = 0
    for key in [1, 2, 1, 3, 1] {
        _ = cache.value(for: key) { computed += 1; return "\(key)" }
    }
    // 1 and 2 go in; 1 comes from the cache; 3 evicts 1, which is computed again and evicts 2.
    #expect(computed == 4)
    #expect(cache.count == 2)
    #expect(cache[2] == nil)
    #expect(cache[3] == "3")
    #expect(cache[1] == "1")
}
