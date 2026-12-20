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
    // O cache devolve o mesmo rastro, com os mesmos ids de nó.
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
    // Mesmo conteúdo montado em outra ordem: a expressão JS tem de sair igual.
    table.entries = Dictionary(uniqueKeysWithValues: table.entries.sorted { $0.key > $1.key })
    _ = engine.pratt("1 + 2", operators: table)
    #expect(engine.evaluations == count)
}

/// As pontes das derivações e do LR declaravam o mesmo `__slr`; a que fosse instalada depois
/// falhava inteira, e o diagrama LR sumia depois de abrir o capítulo da jornada.
@MainActor
@Test func grammarAndLRBridgesWorkInEitherOrder() throws {
    let grammarFirst = try GuideEngine(language: .en)
    _ = try grammarFirst.syntaxTrees("1 + 2")
    #expect(grammarFirst.slrTables() != nil)
    #expect(try grammarFirst.lrTrace("1 + 2").ok)

    let lrFirst = try GuideEngine(language: .en)
    #expect(lrFirst.slrTables() != nil)
    let derivations = try lrFirst.derivations(of: "1 + 2 * 3")
    #expect(!derivations.left.isEmpty)
    #expect(try lrFirst.syntaxTrees("(1 + 2) * 3").ast.label == "*")
}

@MainActor
@Test(.timeLimit(.minutes(1)), arguments: AppLanguage.allCases)
func theWatchdogStopsARunawayEvaluation(_ language: AppLanguage) throws {
    #expect(Watchdog.isAvailable)
    let engine = try GuideEngine(language: language, timeLimit: 0.2)
    // O prazo é tempo de CPU, então o relógio de parede não diz se ele valeu. O laço só
    // terminaria sozinho em 30 s e devolveria 1: sem o corte, não sai a mensagem do prazo.
    let runaway = "(() => { const end = Date.now() + 30000; while (Date.now() < end) {} return 1; })()"
    let error = try #require(throws: GuideEngineError.self) { try engine.evaluate(runaway, as: Int.self) }
    #expect(error.message.hasPrefix(language.t("The diagram took more than", "O diagrama levou mais de")))

    // A falha fica guardada: o redesenho seguinte não espera o prazo de novo.
    let count = engine.evaluations
    #expect(throws: GuideEngineError.self) { try engine.evaluate(runaway, as: Int.self) }
    #expect(engine.evaluations == count)

    // E o motor continua servindo os outros diagramas.
    #expect(try engine.lrTrace("1 + 2").ok)
}

/// O watchdog fica armado entre uma avaliação e outra: o prazo tem de valer para cada uma, e
/// não para a soma.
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
    // 1 e 2 entram; 1 vem do cache; 3 tira o 1, que é calculado de novo e tira o 2.
    #expect(computed == 4)
    #expect(cache.count == 2)
    #expect(cache[2] == nil)
    #expect(cache[3] == "3")
    #expect(cache[1] == "1")
}
