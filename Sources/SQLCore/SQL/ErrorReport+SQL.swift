import Foundation
import LearnCore

/// Os erros do SQL no formato que o Explicar manda ao modelo.
public extension ErrorReport {
    /// O erro do PostgreSQL que o painel mostra no topo: de sintaxe, ou o mesmo em todos os testes.
    static func sql(_ error: PGError, line: Int?, exercise: Exercise, code: String) -> ErrorReport {
        ErrorReport(course: .sql, exercise: exercise.title, statement: exercise.summary, code: code,
                    failure: .compile([problem(error, line: line)]))
    }

    /// Um teste da prática que falhou: o motivo, o erro ou as linhas esperadas e obtidas.
    static func sql(_ outcome: TestOutcome, test: ExerciseTest, exercise: Exercise, code: String, language lang: AppLanguage) -> ErrorReport {
        let t = lang.t
        var facts: [Fact] = []
        if let detail = test.detail { facts.append(Fact(t("What the test checks", "O que o teste confere"), detail)) }
        if !test.setup.isEmpty { facts.append(Fact(t("Scenario setup, run before the code", "Preparação do cenário, rodada antes do código"), test.setup)) }
        if let verify = test.verify, test.check == .state {
            facts.append(Fact(t("Verification query, run after the code", "Consulta de verificação, rodada depois do código"), verify))
        }
        if !outcome.reason.isEmpty, outcome.why != .error { facts.append(Fact(t("Why it failed", "Por que falhou"), outcome.reason)) }
        if let error = outcome.error { facts.append(Fact(t("PostgreSQL error", "Erro do PostgreSQL"), describe(error))) }
        if let message = outcome.probeMessage { facts.append(Fact(t("Probe", "Sonda"), message)) }
        if let expected = outcome.expected { facts.append(Fact(t("Expected rows", "Linhas esperadas"), table(expected, total: expected.rows.count, lang))) }
        if let got = outcome.got { facts.append(Fact(t("Actual rows", "Linhas obtidas"), table(got, total: outcome.gotTotal, lang))) }
        let line = outcome.errorStart.flatMap { start in
            outcome.error.map { SQLText.lineColumn(code, offset: start + max(0, ($0.position ?? 1) - 1)).line }
        }
        let failed = FailedTest(name: test.name, facts: facts, line: line, timedOut: outcome.why == .timeout)
        return ErrorReport(course: .sql, exercise: exercise.title, statement: exercise.summary, code: code, failure: .test(failed))
    }

    /// Um exercício do guia que não passou no Verificar. `line` é a do erro no editor, como o
    /// cartão a marca (o corretor tira BEGIN e COMMIT antes de rodar, e as posições mudam).
    static func sql(_ verdict: GuideVerdict, exercise: GuideExercise, code: String, line: Int?, language lang: AppLanguage) -> ErrorReport {
        let t = lang.t
        let statement = exercise.task
        if exercise.check != .error, let error = verdict.user?.error {
            return ErrorReport(course: .sql, exercise: exercise.title, statement: statement, code: code,
                               failure: .compile([problem(error, line: line)]))
        }
        var facts = [Fact(t("Why it failed", "Por que falhou"), verdict.reason)]
        if exercise.check == .error, let expected = exercise.expectError {
            facts.append(Fact(t("Expected PostgreSQL error", "Erro esperado do PostgreSQL"), expected))
        }
        if let plan = verdict.plan { facts.append(Fact(t("Actual plan", "Plano obtido"), plan.outline)) }
        if let expected = verdict.expected { facts.append(Fact(t("Expected rows", "Linhas esperadas"), table(expected, total: expected.rows.count, lang))) }
        if verdict.tail != .plan, let got = verdict.user?.last { facts.append(Fact(t("Actual rows", "Linhas obtidas"), table(got, total: got.rows.count, lang))) }
        let failed = FailedTest(name: t("Check", "Verificar"), facts: facts)
        return ErrorReport(course: .sql, exercise: exercise.title, statement: statement, code: code, failure: .test(failed))
    }

    private static func problem(_ error: PGError, line: Int?) -> Problem {
        let extra = [error.detail.map { "DETAIL: \($0)" }, error.hint.map { "HINT: \($0)" }].compactMap { $0 }
        return Problem(code: error.code, message: error.message, line: line, rendered: extra.isEmpty ? nil : extra.joined(separator: "\n"))
    }

    private static func describe(_ error: PGError) -> String {
        ([error.code.map { "\($0): " + error.message } ?? error.message]
            + [error.detail.map { "DETAIL: \($0)" }, error.hint.map { "HINT: \($0)" }].compactMap { $0 })
            .joined(separator: "\n")
    }

    /// As primeiras linhas de um resultado como texto, colunas separadas por `|`.
    static func table(_ result: PGResult, total: Int, _ lang: AppLanguage, limit: Int = 10) -> String {
        var lines = [result.fields.map(\.name).joined(separator: " | ")]
        lines += result.rows.prefix(limit).map { $0.map { $0 ?? "NULL" }.joined(separator: " | ") }
        let count = max(total, result.rows.count)
        if result.rows.isEmpty { lines.append(lang.t("(no rows)", "(nenhuma linha)")) }
        if count > limit { lines.append(lang.t("… \(count) rows in all", "… \(count) linhas ao todo")) }
        return lines.joined(separator: "\n")
    }
}
