import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// The conversion of SQL errors for Explicar. None of them needs PostgreSQL.
@Suite struct SQLErrorReportTests {
    let book = try! ExerciseBook.load(from: ResourceLocator.content(.pt))
    let guide = try! Guide.load(from: ResourceLocator.content(.pt))

    @Test func errorNoticeBecomesACompileProblem() throws {
        let exercise = try #require(book.exercises.first)
        let error = PGError(code: "42601", message: "erro de sintaxe em ou próximo a \"FORM\"", hint: "Confira a cláusula.", position: 10)
        let report = ErrorReport.sql(error, line: 2, exercise: exercise, code: "SELECT *\nFORM products;")
        #expect(report.course == .sql)
        #expect(report.exercise == exercise.title)
        guard case .compile(let problems) = report.failure else { Issue.record("esperava compile"); return }
        #expect(problems == [.init(code: "42601", message: "erro de sintaxe em ou próximo a \"FORM\"", line: 2, rendered: "HINT: Confira a cláusula.")])
        let prompt = ExplainPrompt.prompt(for: report, in: .pt)
        #expect(prompt.contains("## O PostgreSQL deu erro ao rodar o código"))
        // The statement is HTML: it goes without the tags, with `código` between backticks.
        #expect(!prompt.contains("<p>"))
        #expect(!prompt.contains("<b>"))
        #expect(!prompt.contains(exercise.solution))
    }

    @Test func failedTestCarriesRowsAndLine() throws {
        let exercise = try #require(book.exercises.first)
        var outcome = TestOutcome(index: 0)
        outcome.why = .rows
        outcome.reason = "Faltam 2 linhas."
        let fields = [PGField(name: "name", type: 25), PGField(name: "stock", type: 23)]
        outcome.expected = PGResult(fields: fields, rows: [["caneca", "3"], ["lápis", nil]])
        outcome.got = PGResult(fields: fields, rows: [])
        let report = ErrorReport.sql(outcome, test: exercise.tests[0], exercise: exercise, code: "SELECT 1;", language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.name == exercise.tests[0].name)
        #expect(failed.facts.contains(.init("Por que falhou", "Faltam 2 linhas.")))
        #expect(failed.facts.contains(.init("Linhas esperadas", "name | stock\ncaneca | 3\nlápis | NULL")))
        #expect(failed.facts.contains(.init("Linhas obtidas", "name | stock\n(nenhuma linha)")))
        #expect(failed.line == nil)

        var broken = TestOutcome(index: 0)
        broken.why = .error
        broken.error = PGError(code: "42703", message: "a coluna \"nme\" não existe", position: 8)
        broken.errorStart = 10
        let code = "SELECT 1;\nSELECT nme FROM products;"
        let withError = ErrorReport.sql(broken, test: exercise.tests[0], exercise: exercise, code: code, language: .en)
        guard case .test(let failedWithError) = withError.failure else { Issue.record("esperava test"); return }
        #expect(failedWithError.line == 2)
        #expect(failedWithError.facts.contains(.init("PostgreSQL error", "42703: a coluna \"nme\" não existe")))
    }

    @Test func longResultsAreCut() {
        let rows = (1...30).map { [String($0)] as [String?] }
        let text = ErrorReport.table(PGResult(fields: [PGField(name: "n", type: 23)], rows: rows), total: 300, .pt)
        #expect(text.contains("\n10\n"))
        #expect(!text.contains("\n11\n"))
        #expect(text.hasSuffix("… 300 linhas ao todo"))
    }

    @Test func guideVerdictWithAnErrorOrWrongRows() throws {
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.check == .result })
        var run = ScriptRun()
        run.error = PGError(code: "42P01", message: "a relação \"pedido\" não existe")
        let broken = ErrorReport.sql(GuideVerdict(ok: false, reason: "erro", user: run), exercise: exercise, code: "SELECT * FROM pedido;", line: 1, language: .pt)
        guard case .compile(let problems) = broken.failure else { Issue.record("esperava compile"); return }
        #expect(problems.first?.code == "42P01")
        #expect(problems.first?.line == 1)

        let expected = PGResult(fields: [PGField(name: "grau", type: 23)], rows: [["7"]])
        let wrong = ErrorReport.sql(GuideVerdict(ok: false, reason: "O resultado não bate.", user: ScriptRun(), expected: expected),
                                    exercise: exercise, code: "SELECT 6 AS grau;", line: nil, language: .pt)
        guard case .test(let failed) = wrong.failure else { Issue.record("esperava test"); return }
        #expect(failed.name == "Verificar")
        #expect(failed.facts.contains(.init("Por que falhou", "O resultado não bate.")))
        #expect(failed.facts.contains(.init("Linhas esperadas", "grau\n7")))
        #expect(!ExplainPrompt.prompt(for: wrong, in: .pt).contains(exercise.solution))
    }

    /// A join has two children: on a single line, the second would look like a child of the first.
    @Test func guidePlanVerdictCarriesTheTree() throws {
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.check == .plan })
        let plan = try #require(Plan(json: """
        [{"Plan": {"Node Type": "Hash Join", "Plans": [
          {"Node Type": "Index Scan", "Relation Name": "items", "Index Name": "items_pkey"},
          {"Node Type": "Hash", "Plans": [{"Node Type": "Seq Scan", "Relation Name": "orders"}]}
        ]}}]
        """))
        let report = ErrorReport.sql(GuideVerdict(ok: false, reason: "Ainda não.", user: ScriptRun(), plan: plan), exercise: exercise, code: "", line: nil, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.facts.contains(.init("Plano obtido", "Hash Join\n  Index Scan [items_pkey] on items\n  Hash\n    Seq Scan on orders")))
    }
}
