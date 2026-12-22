import Foundation
import Testing
import LearnCore
@testable import CodeCore

struct ErrorReportTests {
    private let exercise = Exercise(
        id: "e1", chapter: "c1", language: .pt, fileName: "conta.sh", title: "Contar linhas", concept: "wc", kind: .write,
        summary: "Escreva um script que **conta** linhas.", hints: ["Use wc -l"], starter: "#!/bin/bash\n",
        solution: "wc -l < \"$1\"\n", testSource: "", tests: [], forbidden: [], prediction: nil, data: [], options: [:])

    @Test func compileKeepsOnlyErrorsAndTheirLines() {
        let diagnostics = [
            Diagnostic(id: 1, level: .warning, message: "unused", file: "conta.sh", line: 1),
            Diagnostic(id: 2, level: .error, source: .syntax, message: "syntax error near `fi'", file: "conta.sh", line: 4,
                       code: "SC1089", rendered: "4 │ fi\n  │ ^"),
            Diagnostic(id: 3, level: .error, message: "outro arquivo", file: "lib.sh", line: 9),
        ]
        let report = ErrorReport.compile(diagnostics, exercise: exercise, code: "echo\n", course: .shell)
        #expect(report.course == .shell)
        #expect(report.exercise == "Contar linhas")
        #expect(report.fileName == "conta.sh")
        guard case .compile(let problems) = report.failure else { Issue.record("esperava compile"); return }
        #expect(problems.count == 2)
        #expect(problems[0] == .init(code: "SC1089", message: "syntax error near `fi'", line: 4, rendered: "4 │ fi\n  │ ^"))
        // Uma linha de outro arquivo não é uma linha do código do aluno.
        #expect(problems[1].line == nil)
        #expect(problems[1].rendered == nil)
    }

    @Test func failedScriptTestCarriesTheMismatches() {
        let test = TestCase(title: "conta 3 linhas", program: ProgramTest(args: ["a.txt"], stdout: "3\n"))
        let run = TestResult(index: 0, test: test, outcome: .failed,
                             mismatches: [.stdout(expected: "3\n", got: ""), .status(expected: 0, got: 1), .missing(name: "b.txt", expected: "x", existed: false)],
                             process: ProcessResult(status: 1, stdout: "", stderr: "conta.sh: linha 2: wc: não encontrado\n", timedOut: false, truncated: false, duration: .zero))
        let report = ErrorReport.test(run, call: "$ bash conta.sh a.txt", timeLimit: 3, exercise: exercise, code: "wc\n", course: .shell, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.name == "conta 3 linhas")
        #expect(failed.call == "$ bash conta.sh a.txt")
        #expect(!failed.timedOut)
        let facts = Dictionary(failed.facts.map { ($0.label, $0.text) }, uniquingKeysWith: { a, _ in a })
        #expect(facts["Saída esperada"] == "3\n")
        #expect(facts["Saída obtida"] == "(nada)")
        #expect(facts["Código de saída"] == "esperado 0, veio 1")
        #expect(facts["Conteúdo obtido de b.txt"] == "(o arquivo não foi criado)")
        #expect(facts["Saída de erro"]?.contains("wc: não encontrado") == true)
    }

    @Test func panicPointsAtTheStudentsLine() {
        let test = TestCase(title: "dobro", function: "dobro")
        let run = TestResult(index: 2, test: test, outcome: .failed, message: "index out of bounds", obtained: "5", expected: "6",
                             location: SourceLocation(file: "conta.sh", line: 7), panicked: true)
        let report = ErrorReport.test(run, call: "fn dobro", timeLimit: 3, exercise: exercise, code: "", course: .rust, language: .en)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.line == 7)
        #expect(failed.facts.contains(.init("Panic", "index out of bounds")))
        #expect(failed.facts.contains(.init("Expected", "6")))
        #expect(failed.facts.contains(.init("Actual", "5")))
    }

    @Test func eachFailedComparisonKeepsItsPair() {
        let run = TestResult(index: 0, test: TestCase(title: "bordas", function: "TestBordas"), outcome: .failed,
                             comparisons: [ValueComparison("Conceito(90)", obtained: "\"B\"", expected: "\"A\""),
                                           ValueComparison("Conceito(75)", obtained: "\"C\"", expected: "\"B\"")])
        let report = ErrorReport.test(run, call: nil, timeLimit: 3, exercise: exercise, code: "", course: .go, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.facts == [.init("Esperado de Conceito(90)", "\"A\""), .init("Obtido de Conceito(90)", "\"B\""),
                                 .init("Esperado de Conceito(75)", "\"B\""), .init("Obtido de Conceito(75)", "\"C\"")])
    }

    @Test func complaintInTheTestFileIsNotTheStudentsLine() {
        let run = TestResult(index: 0, test: TestCase(title: "t", function: "f"), outcome: .failed, message: "want 2",
                             location: SourceLocation(file: "conta_test.go", line: 12))
        let report = ErrorReport.test(run, call: nil, timeLimit: 3, exercise: exercise, code: "", course: .go, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.line == nil)
        #expect(failed.facts.first?.label == "O que o teste disse (conta_test.go, linha 12, no arquivo de testes)")
    }

    @Test func timeoutSaysSo() {
        let run = TestResult(index: 0, test: TestCase(title: "laço", function: "f"), outcome: .timedOut)
        let report = ErrorReport.test(run, call: nil, timeLimit: 5, exercise: exercise, code: "", course: .go, language: .pt)
        guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
        #expect(failed.timedOut)
        #expect(failed.facts.first?.text.contains("Passou de 5 s") == true)
    }

    @Test func endlessOutputSaysSo() {
        let flood = ProcessResult(status: 137, stdout: String(repeating: "oi\n", count: 20_000), stderr: "", timedOut: false,
                                  truncated: true, duration: .zero)
        let run = TestResult(index: 0, test: TestCase(title: "laço", function: "f"), outcome: .printedTooMuch, process: flood)
        for (language, words) in [(AppLanguage.pt, "um laço que não termina"), (.en, "a loop that never ends")] {
            let report = ErrorReport.test(run, call: nil, timeLimit: 3, exercise: exercise, code: "", course: .shell, language: language)
            guard case .test(let failed) = report.failure else { Issue.record("esperava test"); return }
            #expect(failed.facts.first?.text.contains(words) == true)
            #expect(failed.facts.last?.text.utf8.count ?? .max <= 2_000)
        }
    }

    /// O pedido leva o enunciado, mas nunca a solução nem as dicas.
    @Test func promptNeverCarriesTheSolutionOrHints() {
        let report = ErrorReport.compile([Diagnostic(id: 1, level: .error, message: "x")], exercise: exercise, code: "echo\n", course: .shell)
        let prompt = ExplainPrompt.prompt(for: report, in: .pt)
        #expect(prompt.contains("Escreva um script que conta linhas."))
        #expect(!prompt.contains("wc -l < "))
        #expect(!prompt.contains("Use wc -l"))
    }
}
