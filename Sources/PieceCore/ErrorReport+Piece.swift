import Foundation
import LearnCore

/// Os erros dos checkpoints no formato que o Explicar manda ao modelo.
public extension ErrorReport {
    /// A peça do aluno não compilou.
    static func piece(_ error: CompileError, checkpoint: Checkpoint, code: String, course: CourseID) -> ErrorReport {
        ErrorReport(course: course, exercise: checkpoint.title, statement: checkpoint.summary, fileName: checkpoint.fileName, code: code,
                    failure: .compile([Problem(message: error.message, line: error.file == checkpoint.id ? error.line : nil)]))
    }

    /// Um teste que falhou: os passos até o que quebrou, o esperado e o obtido dele, e o console.
    static func piece(_ run: TestResult, checkpoint: Checkpoint, code: String, course: CourseID, timeLimit: Int, language lang: AppLanguage) -> ErrorReport {
        let t = lang.t
        var facts: [Fact] = []
        if run.outcome == .timedOut {
            facts.append(Fact(t("Time limit", "Limite de tempo"),
                              t("It took longer than \(timeLimit) s and was stopped: probably a loop that never ends.",
                                "Passou de \(timeLimit) s e foi interrompido: provavelmente um laço que não termina.")))
        }
        let failing = run.steps.firstIndex { !$0.ok }
        let shown = run.steps.prefix(failing.map { $0 + 1 } ?? run.steps.count)
        // Os passos do fim importam mais: os primeiros saem quando a lista é longa.
        let steps = shown.suffix(12).map { ($0.ok ? "✓ " : "✗ ") + $0.label }
        if !steps.isEmpty {
            facts.append(Fact(t("Steps up to the failure", "Passos até a falha"),
                              (shown.count > steps.count ? "…\n" : "") + steps.joined(separator: "\n")))
        }
        let step = failing.map { run.steps[$0] }
        if let step {
            facts.append(Fact(t("Step that failed", "Passo que falhou"), step.label))
            if let expected = step.expectedLines?.joined(separator: "\n") ?? step.expected { facts.append(Fact(t("Expected", "Esperado"), expected)) }
            if let actual = step.actualLines?.joined(separator: "\n") ?? step.actual { facts.append(Fact(t("Actual", "Obtido"), actual)) }
            if let error = step.error { facts.append(Fact(t("Exception thrown by the piece", "Exceção lançada pela peça"), error)) }
        }
        if !run.logs.isEmpty { facts.append(Fact("console.log", run.logs.joined(separator: "\n"))) }
        // O arquivo do aluno chega pelo id, sem o `.ts`: é o nome que o harness tira da pilha.
        let line = step?.at.flatMap { $0.file == checkpoint.id ? $0.line : nil }
        let failed = FailedTest(name: run.name, facts: facts, line: line, timedOut: run.outcome == .timedOut)
        return ErrorReport(course: course, exercise: checkpoint.title, statement: checkpoint.summary, fileName: checkpoint.fileName, code: code,
                           failure: .test(failed))
    }
}
