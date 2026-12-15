import Foundation
import LearnCore

/// Os erros dos exercícios do Parsers no formato que o Explicar manda ao modelo.
public extension ErrorReport {
    /// O TypeScript do aluno não compilou.
    static func parsers(_ error: CompileError, exercise: Exercise, code: String, language lang: AppLanguage) -> ErrorReport {
        ErrorReport(course: .parsers, exercise: exercise.title, statement: statement(exercise, lang), code: code,
                    failure: .compile([Problem(message: error.message, line: error.line)]))
    }

    /// Um teste que falhou: a entrada, o que se esperava de `parse` e o que veio.
    static func parsers(_ outcome: TestOutcome, test: ExerciseTest, exercise: Exercise, code: String, ruleLine: Int?,
                        language lang: AppLanguage) -> ErrorReport {
        let t = lang.t
        var facts = [Fact(t("Input given to parse()", "Entrada dada a parse()"), test.input)]
        switch test.kind {
        case .reject:
            facts.append(Fact(t("Expected", "Esperado"), t("reject with ParseError", "rejeitar com ParseError")
                + (test.pos.map { t(" at position \($0)", " na posição \($0)") } ?? "")))
        case .accept:
            facts.append(Fact(t("Expected", "Esperado"), t("accept (any value)", "aceitar (qualquer valor)")))
        case .value:
            facts.append(Fact(t("Expected", "Esperado"), test.expectedPretty ?? test.expectedShort ?? ""))
        }
        if let error = outcome.error {
            let got: String = switch error.kind {
            case "parse": t("ParseError at position \(error.pos.map(String.init) ?? "?"): \(error.message)",
                            "ParseError na posição \(error.pos.map(String.init) ?? "?"): \(error.message)")
            case "runtime": "\(error.name ?? "Error"): \(error.message)"
            default: error.message
            }
            facts.append(Fact(t("Actual", "Obtido"), got))
            if let rule = error.rule { facts.append(Fact(t("Rule where it happened", "Regra onde aconteceu"), rule)) }
        } else if let got = outcome.got {
            facts.append(Fact(t("Actual", "Obtido"), got))
        }
        if !outcome.logs.isEmpty { facts.append(Fact("console.log", outcome.logs.joined(separator: "\n"))) }
        let error = outcome.error
        let line = error.flatMap { $0.kind == "parse" ? nil : ($0.line ?? ($0.fatal == "leftrec" ? ruleLine : nil)) }
        let failed = FailedTest(name: test.input.isEmpty ? t("empty input", "entrada vazia") : "parse(\(Self.quoted(test.input)))",
                                facts: facts, line: line, timedOut: error?.fatal == "timeout")
        return ErrorReport(course: .parsers, exercise: exercise.title, statement: statement(exercise, lang), code: code, failure: .test(failed))
    }

    /// O enunciado e a gramática que o parser segue: sem ela, o modelo não sabe o que é certo.
    private static func statement(_ exercise: Exercise, _ lang: AppLanguage) -> String {
        guard !exercise.grammar.isEmpty else { return exercise.summary }
        return exercise.summary + "\n\n" + lang.t("Grammar:", "Gramática:") + "\n" + exercise.grammar
    }

    private static func quoted(_ input: String) -> String {
        let short = input.count > 60 ? String(input.prefix(59)) + "…" : input
        return "\"" + short.replacingOccurrences(of: "\n", with: "\\n") + "\""
    }
}
