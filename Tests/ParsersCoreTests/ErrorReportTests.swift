import Foundation
import Testing
@testable import ParsersCore
import LearnCore

/// A conversão dos erros do Parsers para o Explicar, com rodadas de verdade no JavaScriptCore.
@Suite struct ParsersErrorReportTests {
    let book = try! ExerciseBook.load(from: ResourceLocator.directory(for: .pt))
    let runner = ExerciseRunner(sources: try! RuntimeSources.load(for: .pt), language: .pt)

    private func run(_ code: String, _ exercise: Exercise) async -> ([TestOutcome], CompileError?) {
        var results: [TestOutcome] = []
        var compileError: CompileError?
        for await event in runner.suite(code: code, exercise: exercise) {
            switch event {
            case .test(let t): results.append(t)
            case .compileFailed(let e): compileError = e
            case .finished: break
            }
        }
        return (results, compileError)
    }

    @Test func compileErrorKeepsItsLine() async throws {
        let exercise = try #require(book.exercises.first)
        let code = exercise.starter + "\nfunction (\n"
        let (_, error) = await run(code, exercise)
        let compileError = try #require(error)
        let report = ErrorReport.parsers(compileError, exercise: exercise, code: code, language: .pt)
        #expect(report.course == .parsers)
        guard case .compile(let problems) = report.failure else { Issue.record("esperava compile"); return }
        #expect(problems.first?.message == compileError.message)
        #expect(problems.first?.line == compileError.line)
        #expect(ExplainPrompt.instructions(for: report.course, in: .pt).contains("TypeScript"))
    }

    @Test func failedTestCarriesInputExpectedAndActual() async throws {
        let exercise = try #require(book.exercises.first { !$0.grammar.isEmpty })
        let (results, error) = await run(exercise.starter, exercise)
        #expect(error == nil)
        let failed = try #require(results.first { !$0.passed })
        let test = exercise.tests[failed.index]
        let report = ErrorReport.parsers(failed, test: test, exercise: exercise, code: exercise.starter, ruleLine: nil, language: .pt)
        #expect(report.statement.contains("Gramática:"))
        guard case .test(let item) = report.failure else { Issue.record("esperava test"); return }
        #expect(item.facts.first == .init("Entrada dada a parse()", test.input))
        #expect(item.facts.contains { $0.label == "Esperado" })
        #expect(item.facts.contains { $0.label == "Obtido" })
        let prompt = ExplainPrompt.prompt(for: report, in: .pt)
        #expect(!prompt.contains(exercise.solution))
        #expect(!exercise.hints.contains { prompt.contains($0) })
    }
}
