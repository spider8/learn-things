import Foundation
import LearnCore

/// O resultado de uma rodada do Rust, do Go ou do Shell no formato que o Explicar manda ao modelo.
public extension ErrorReport {
    /// Não compilou (ou o `bash -n` recusou): só os erros, sem os avisos.
    static func compile(_ diagnostics: [Diagnostic], exercise: Exercise, code: String, course: CourseID) -> ErrorReport {
        let errors = diagnostics.filter { $0.level == .error }
        let problems = (errors.isEmpty ? diagnostics : errors).map { d -> Problem in
            let place = d.source == .tests ? exercise.language.t(
                "The student's file compiles. This error is in the test file, which uses it: ",
                "O arquivo do aluno compila. Este erro está no arquivo de testes, que o usa: ") : ""
            return Problem(code: d.code, message: place + d.message, line: d.line(in: exercise.fileName), rendered: d.rendered == d.message ? nil : d.rendered)
        }
        return ErrorReport(course: course, exercise: exercise.title, statement: exercise.summary, fileName: exercise.fileName,
                           code: code, failure: .compile(problems))
    }

    /// Um teste que falhou ou passou do tempo, com o que o painel mostra dele. `call` é a função
    /// que ele chama ou a linha de comando do script, como o painel escreve.
    static func test(_ run: TestResult, call: String?, timeLimit: Int, exercise: Exercise, code: String, course: CourseID,
                     language lang: AppLanguage) -> ErrorReport {
        let t = lang.t
        var facts: [Fact] = []
        if run.outcome == .timedOut {
            facts.append(Fact(t("Time limit", "Limite de tempo"),
                              TestAdvice.timeout(test: run.test.program, limit: timeLimit, in: lang).map {
                                  t("It took longer than \(timeLimit) s and was stopped. ", "Passou de \(timeLimit) s e foi interrompido. ") + $0
                              } ?? t("It took longer than \(timeLimit) s and was stopped: probably a loop that never ends.",
                                     "Passou de \(timeLimit) s e foi interrompido: provavelmente um laço que não termina.")))
        }
        if run.outcome == .printedTooMuch {
            facts.append(Fact(t("Output limit", "Limite de saída"),
                              t("It printed too much and was stopped: it may be a loop that never ends.",
                                "Imprimiu demais e foi interrompido: pode ser um laço que não termina.")))
            if let stdout = run.process?.stdout, !stdout.isEmpty {
                facts.append(Fact(t("How the output starts", "Como a saída começa"), OutputHead(stdout, size: .endless).text))
            }
        }
        if let failure = run.failure { facts.append(Fact(t("The test could not run", "O teste não rodou"), failure)) }
        for mismatch in run.mismatches {
            switch mismatch {
            case .stdout(let expected, let got):
                facts.append(Fact(t("Expected output", "Saída esperada"), expected))
                facts.append(Fact(t("Actual output", "Saída obtida"), got.isEmpty ? t("(nothing)", "(nada)") : got))
            case .status(let expected, let got):
                facts.append(Fact(t("Exit status", "Código de saída"), t("expected \(expected.text(in: lang)), got \(got)", "esperado \(expected.text(in: lang)), veio \(got)")))
            case .stderr(let expected, _):
                facts.append(Fact(t("Standard error should mention", "A saída de erro devia citar"), expected))
            case .file(let name, let expected, let got):
                facts.append(Fact(t("Expected contents of \(name)", "Conteúdo esperado de \(name)"), expected))
                facts.append(Fact(t("Actual contents of \(name)", "Conteúdo obtido de \(name)"), got))
            case .missing(let name, let expected, let existed):
                facts.append(Fact(t("Expected contents of \(name)", "Conteúdo esperado de \(name)"), expected))
                facts.append(Fact(t("Actual contents of \(name)", "Conteúdo obtido de \(name)"), existed
                    ? t("(the script removed or renamed the file)", "(o script apagou o arquivo ou trocou o nome dele)")
                    : t("(the file was not created)", "(o arquivo não foi criado)")))
            case .leftover(let name, let existed):
                facts.append(Fact(existed ? t("File that should have been removed or renamed", "Arquivo que devia ter sido apagado ou trocado de nome")
                                      : t("File that should not have been created", "Arquivo que não devia ter sido criado"), name))
            }
        }
        for comparison in run.comparisons {
            let of = comparison.what.map { t(" from ", " de ") + $0 } ?? ""
            facts.append(Fact(t("Expected", "Esperado") + of, comparison.expected))
            facts.append(Fact(t("Actual", "Obtido") + of, comparison.obtained))
        }
        if let message = run.message, !message.isEmpty {
            var label = run.fatal ? t("Fatal error", "Erro fatal") : run.panicked ? t("Panic", "Pânico") : t("What the test said", "O que o teste disse")
            if let location = run.location, location.file != exercise.fileName {
                label += t(" (\(location.file), line \(location.line), in the test file)", " (\(location.file), linha \(location.line), no arquivo de testes)")
            }
            facts.append(Fact(label, message))
        }
        if let stderr = run.process?.stderr, !stderr.isEmpty {
            facts.append(Fact(t("Standard error", "Saída de erro"), stderr))
        }
        if run.process == nil, !run.output.isEmpty {
            facts.append(Fact(t("What the code printed", "O que o código imprimiu"), run.output))
        }
        if let code = exercise.testCode(of: run.test) {
            let failed = run.location.flatMap { $0.file == exercise.fileName ? nil : $0.line }
            facts.append(Fact(t("Code of the test", "Código do teste"), code.numbered(marking: failed)))
        }
        let line = run.location.flatMap { $0.file == exercise.fileName ? $0.line : nil }
            ?? run.diagnostics.lazy.compactMap { $0.line(in: exercise.fileName) }.first
        let test = FailedTest(name: run.test.title, call: call, facts: facts, line: line, timedOut: run.outcome == .timedOut)
        return ErrorReport(course: course, exercise: exercise.title, statement: exercise.summary, fileName: exercise.fileName,
                           code: code, failure: .test(test))
    }
}
