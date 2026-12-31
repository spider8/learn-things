import Foundation
import FoundationModels
import Testing
@testable import LearnCore

struct ExplainPromptTests {
    private func report(code: String = "fn main() {\n    let s = String::new();\n}\n", failure: ErrorReport.Failure,
                        statement: String = "Conserte o **empréstimo**. Veja [o capítulo](https://example.com).") -> ErrorReport {
        ErrorReport(course: .rust, exercise: "Emprestar", statement: statement, fileName: "main.rs", code: code, failure: failure)
    }

    @Test func instructionsFollowTheLanguageAndTheCourse() {
        let pt = ExplainPrompt.instructions(for: .rust, in: .pt)
        #expect(pt.contains("português do Brasil"))
        #expect(pt.contains("curso de Rust"))
        #expect(pt.contains("não escreva a solução inteira"))
        let en = ExplainPrompt.instructions(for: .sql, in: .en)
        #expect(en.contains("in English"))
        #expect(en.contains("SQL (PostgreSQL)"))
        #expect(!en.contains("português"))
        #expect(ExplainPrompt.instructions(for: .tcp, in: .en).contains("TypeScript"))
        #expect(ExplainPrompt.instructions(for: .parsers, in: .pt).contains("TypeScript"))
        #expect(ExplainPrompt.instructions(for: .shell, in: .pt).contains("bash"))
    }

    @Test func compileErrorCarriesStatementCodeAndErrors() {
        let failure = ErrorReport.Failure.compile([
            .init(code: "E0382", message: "borrow of moved value: `s`", line: 2, rendered: "2 │ let s\n  │     ^"),
        ])
        let prompt = ExplainPrompt.prompt(for: report(failure: failure), in: .pt)
        #expect(prompt.contains("## Exercício: Emprestar"))
        // The statement goes without the Markdown markup.
        #expect(prompt.contains("Conserte o empréstimo. Veja o capítulo."))
        #expect(!prompt.contains("**"))
        #expect(!prompt.contains("https://"))
        #expect(prompt.contains("## Código do aluno (main.rs)"))
        #expect(prompt.contains("2 │     let s = String::new();"))
        #expect(prompt.contains("- Linha 2, E0382: borrow of moved value: `s`"))
        #expect(prompt.contains("2 │ let s\n  │     ^"))
    }

    @Test func atMostThreeErrors() {
        let problems = (1...5).map { (n: Int) in ErrorReport.Problem(message: "erro \(n)", line: n) }
        let prompt = ExplainPrompt.prompt(for: report(failure: .compile(problems)), in: .pt)
        #expect(prompt.contains("erro 3"))
        #expect(!prompt.contains("erro 4"))
        #expect(prompt.contains("mais 2 erros"))
    }

    @Test func failedTestCarriesItsFacts() {
        let test = ErrorReport.FailedTest(name: "dobro de 3", call: "fn dobro", facts: [.init("Esperado", "6"), .init("Obtido", "5")], line: 2)
        let prompt = ExplainPrompt.prompt(for: report(failure: .test(test)), in: .pt)
        #expect(prompt.contains("## Teste que falhou: dobro de 3"))
        #expect(prompt.contains("Ele roda: `fn dobro`"))
        #expect(prompt.contains("Quebrou na linha 2"))
        #expect(prompt.contains("Esperado:\n```\n6\n```"))
        #expect(prompt.contains("Obtido:\n```\n5\n```"))

        let slow = ErrorReport.FailedTest(name: "laço", facts: [], timedOut: true)
        #expect(ExplainPrompt.prompt(for: report(failure: .test(slow)), in: .en).contains("## Test that timed out: laço"))
    }

    @Test func longFactsAndStatementsAreCut() {
        let test = ErrorReport.FailedTest(name: "t", facts: [.init("Saída", String(repeating: "x", count: 2_000))])
        let prompt = ExplainPrompt.prompt(for: report(failure: .test(test), statement: String(repeating: "y", count: 2_000)), in: .pt)
        #expect(!prompt.contains(String(repeating: "x", count: ExplainPrompt.factLimit)))
        #expect(prompt.contains(String(repeating: "x", count: ExplainPrompt.factLimit - 1) + "…"))
        #expect(!prompt.contains(String(repeating: "y", count: ExplainPrompt.statementLimit)))
    }

    @Test func longCodeShowsAWindowAroundTheError() {
        let code = (1...300).map { "linha \($0)" }.joined(separator: "\n")
        let prompt = ExplainPrompt.prompt(for: report(code: code, failure: .compile([.init(message: "x", line: 200)])), in: .pt)
        #expect(prompt.contains("200 │ linha 200"))
        #expect(!prompt.contains("  1 │ linha 1\n"))
        #expect(!prompt.contains("300 │ linha 300"))
        #expect(prompt.contains("…\n"))
        #expect(prompt.count <= ExplainPrompt.totalLimit + 200)

        // With no line, the start of the file.
        let start = ExplainPrompt.numbered(code, focus: nil, budget: 10_000)
        #expect(start.hasPrefix("  1 │ linha 1\n"))
        #expect(start.hasSuffix("…"))
        #expect(!start.contains("linha 41"))
    }

    @Test func wideLinesShrinkTheWindowUntilItFits() {
        let code = (1...200).map { "\($0) " + String(repeating: "z", count: 200) }.joined(separator: "\n")
        let shown = ExplainPrompt.numbered(code, focus: 100, budget: 3_000)
        #expect(shown.count <= 3_000)
        #expect(shown.contains("100 │ 100 "))
    }

    @Test func htmlStatementsLoseTheirTagsButNotTheirCode() {
        let plain = ExplainPrompt.plain("<p>Liste os <b>ativos</b> de <code>public.produtos</code> com estoque &lt; 20.</p><p>Use `Vec<String>`.</p>")
        #expect(plain == "Liste os ativos de `public.produtos` com estoque < 20.\n\nUse `Vec<String>`.")
    }

    @Test func shortCodeGoesWhole() {
        let shown = ExplainPrompt.numbered("a\nb\n", focus: 1, budget: 1_000)
        #expect(shown == "1 │ a\n2 │ b")
    }

    /// The solution and hints aren't part of `ErrorReport`: nothing in it carries the answer.
    @Test func reportHasNoSolutionOrHints() {
        let labels = Mirror(reflecting: report(failure: .compile([]))).children.compactMap(\.label)
        #expect(labels == ["course", "exercise", "statement", "fileName", "code", "failure"])
    }
}

struct ExplainAvailabilityTests {
    @Test func mapsTheSystemModel() {
        typealias A = SystemLanguageModel.Availability
        #expect(SystemExplanationModel.map(A.available, speaks: true) == .available)
        #expect(SystemExplanationModel.map(A.available, speaks: false) == .unavailable(.language))
        #expect(SystemExplanationModel.map(A.unavailable(.deviceNotEligible), speaks: true) == .ineligible)
        #expect(SystemExplanationModel.map(A.unavailable(.appleIntelligenceNotEnabled), speaks: true) == .unavailable(.appleIntelligenceOff))
        #expect(SystemExplanationModel.map(A.unavailable(.modelNotReady), speaks: true) == .unavailable(.notReady))
    }

    @Test func unknownErrorsAreAPlainFailure() {
        struct Other: Error {}
        #expect(SystemExplanationModel.problem(for: Other()) == .failed)
    }

    @Test func everyProblemHasAMessageInBothLanguages() {
        for problem in ExplainProblem.allCases {
            let en = problem.message(.en), pt = problem.message(.pt)
            #expect(!en.isEmpty && !pt.isEmpty && en != pt)
        }
        #expect(ExplainProblem.appleIntelligenceOff.message(.pt).contains("Ajustes do Sistema"))
        #expect(ExplainProblem.appleIntelligenceOff.opensSettings)
        #expect(!ExplainProblem.language.canRetry)
        #expect(ExplainProblem.notReady.canRetry)
    }

    @Test func launchOptionPicksTheFakeModel() {
        #expect(ScriptedExplanationModel(launch: nil) == nil)
        #expect(ScriptedExplanationModel(launch: "real") == nil)
        #expect(ScriptedExplanationModel(launch: "fake")?.availability(in: .pt) == .available)
        #expect(ScriptedExplanationModel(launch: "off")?.availability(in: .pt) == .unavailable(.appleIntelligenceOff))
        #expect(ScriptedExplanationModel(launch: "not-ready")?.availability(in: .pt) == .unavailable(.notReady))
        #expect(ScriptedExplanationModel(launch: "language")?.availability(in: .pt) == .unavailable(.language))
        #expect(ScriptedExplanationModel(launch: "INELIGIBLE")?.availability(in: .pt) == .ineligible)
        #expect(ScriptedExplanationModel(launch: "error")?.script == .failure(.failed))
    }

    /// Only the on-device model: the Private Cloud Compute one sends the request off the Mac.
    @Test func nothingUsesTheCloudModel() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Sources")
        let forbidden = "PrivateCloud" + "Compute"
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        #expect(files.count > 100)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains(forbidden), "\(file.lastPathComponent) usa o modelo da nuvem")
        }
    }
}

@MainActor
struct ErrorExplainerTests {
    private let report = ErrorReport(course: .go, exercise: "Dobro", statement: "", code: "package main\n",
                                     failure: .compile([.init(message: "undefined: x", line: 1)]))

    private func waitUntil(_ explainer: ErrorExplainer, leaves phase: ErrorExplainer.Phase) async {
        for _ in 0..<400 where explainer.phase == phase {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func partialsArriveInOrderAndFinish() async {
        let model = ScriptedExplanationModel(script: .answer(en: "one two three", pt: "um dois três"), delay: .milliseconds(1))
        let explainer = ErrorExplainer(model: model)
        explainer.explain(report, key: "go/dobro#1/compile", language: .pt)
        #expect(explainer.phase == .generating)
        #expect(explainer.isOpen("go/dobro#1/compile", in: .pt))
        #expect(!explainer.isOpen("go/dobro#1/compile", in: .en))
        await waitUntil(explainer, leaves: .generating)
        #expect(explainer.phase == .done)
        #expect(explainer.text == "um dois três")
        #expect(model.requests.count == 1)
    }

    @Test func stopKeepsTheTextSoFar() async {
        // Long on purpose: with the machine busy, a short answer finished before Stop.
        let answer = Array(repeating: "word", count: 4000).joined(separator: " ")
        let explainer = ErrorExplainer(model: ScriptedExplanationModel(script: .answer(en: answer, pt: answer), delay: .milliseconds(5)))
        explainer.explain(report, key: "k/1", language: .en)
        for _ in 0..<200 where explainer.text.isEmpty { try? await Task.sleep(for: .milliseconds(5)) }
        explainer.stop()
        let text = explainer.text
        #expect(explainer.phase == .stopped)
        #expect(!text.isEmpty)
        try? await Task.sleep(for: .milliseconds(80))
        #expect(explainer.text == text)
        #expect(explainer.text != answer)
    }

    @Test func aSecondRequestReplacesTheFirst() async {
        let explainer = ErrorExplainer(model: ScriptedExplanationModel(script: .answer(en: "first answer here", pt: "primeira"), delay: .milliseconds(10)))
        explainer.explain(report, key: "a/1", language: .en)
        explainer.explain(report, key: "b/1", language: .en)
        #expect(!explainer.isOpen("a/1", in: .en))
        await waitUntil(explainer, leaves: .generating)
        #expect(explainer.isOpen("b/1", in: .en))
        #expect(explainer.text == "first answer here")
    }

    @Test func unavailableDoesNotCallTheModel() {
        let model = ScriptedExplanationModel(state: .unavailable(.appleIntelligenceOff))
        let explainer = ErrorExplainer(model: model)
        #expect(explainer.offers(in: .pt))
        explainer.explain(report, key: "k/1", language: .pt)
        #expect(explainer.phase == .problem(.appleIntelligenceOff))
        #expect(model.requests.count == 0)
    }

    @Test func ineligibleMacHasNoButton() {
        #expect(!ErrorExplainer(model: ScriptedExplanationModel(state: .ineligible)).offers(in: .pt))
    }

    @Test func aFailureBecomesAProblem() async {
        let explainer = ErrorExplainer(model: ScriptedExplanationModel(script: .failure(.busy), delay: .milliseconds(1)))
        explainer.explain(report, key: "k/1", language: .pt)
        await waitUntil(explainer, leaves: .generating)
        #expect(explainer.phase == .problem(.busy))
    }

    @Test func toggleAndScopesClose() async {
        let explainer = ErrorExplainer(model: ScriptedExplanationModel(delay: .milliseconds(1)))
        explainer.toggle(report, key: "rust/e1#2/test0", language: .pt)
        #expect(explainer.key == "rust/e1#2/test0")
        explainer.toggle(report, key: "rust/e1#2/test0", language: .pt)
        #expect(explainer.key == nil)

        explainer.explain(report, key: "rust/e1#2/test0", language: .pt)
        explainer.close(scope: "rust/e1#1")
        #expect(explainer.key != nil)
        // `#2` doesn't close `#20`.
        explainer.explain(report, key: "rust/e1#20/test0", language: .pt)
        explainer.close(scope: "rust/e1#2")
        #expect(explainer.key != nil)
        explainer.close(scope: "rust/e1#20")
        #expect(explainer.key == nil)
        #expect(explainer.text.isEmpty)
    }

    @Test func retryAsksAgain() async {
        let model = ScriptedExplanationModel(script: .answer(en: "a b", pt: "a b"), delay: .milliseconds(1))
        let explainer = ErrorExplainer(model: model)
        explainer.explain(report, key: "k/1", language: .en)
        await waitUntil(explainer, leaves: .generating)
        explainer.retry()
        #expect(explainer.phase == .generating)
        await waitUntil(explainer, leaves: .generating)
        #expect(model.requests.count == 2)
    }
}
