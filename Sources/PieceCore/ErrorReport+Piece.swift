import Foundation
import LearnCore

/// The checkpoint errors in the format that Explain sends to the model.
public extension ErrorReport {
    /// The learner's piece didn't compile.
    static func piece(_ error: CompileError, checkpoint: Checkpoint, code: String, course: CourseID) -> ErrorReport {
        ErrorReport(course: course, exercise: checkpoint.title, statement: checkpoint.summary, fileName: checkpoint.fileName, code: code,
                    failure: .compile([Problem(message: error.message, line: error.file == checkpoint.id ? error.line : nil)]))
    }

    /// A failed test: the steps up to the one that broke, its expected and got values, and the console.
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
        // The last steps matter most: the first ones are dropped when the list is long.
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
        // The learner's file arrives by id, without the `.ts`: it's the name the harness takes from
        // the stack.
        let line = step?.at.flatMap { $0.file == checkpoint.id ? $0.line : nil }
        let failed = FailedTest(name: run.name, facts: facts, line: line, timedOut: run.outcome == .timedOut)
        return ErrorReport(course: course, exercise: checkpoint.title, statement: checkpoint.summary, fileName: checkpoint.fileName, code: code,
                           failure: .test(failed))
    }
}
