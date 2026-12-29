import Foundation
import LearnCore
import JavaScriptCore

/// Um passo de um teste: uma ação na peça ou uma verificação.
public struct TestStep: Hashable, Sendable, Decodable {
    public enum Kind: String, Sendable, Decodable {
        case action = "do"
        case check = "expect"
    }

    public let kind: Kind
    public let label: String
    public let ok: Bool
    public let expected: String?
    public let actual: String?
    /// Quando a verificação que falhou compara listas de textos (uma árvore, um desenho), um item por
    /// linha. Numa que passou, só `actualLines`, e só quando a lista é uma árvore.
    public let expectedLines: [String]?
    public let actualLines: [String]?
    /// A exceção que a peça lançou neste passo.
    public private(set) var error: String?
    public let at: Location?
    /// A função pronta em que a exceção nasceu, quando não foi no código do aluno.
    public let within: String?
    /// O estado depois do passo, com a peça do aluno e com a referência, para a tela comparar.
    /// A foto é livre no harness: cada curso lê a forma da sua (a fita do Reassembler, no TCP).
    public let snap: JSONValue?
    public let ref: JSONValue?

    public struct Location: Hashable, Sendable, Decodable {
        public let file: String
        public let line: Int
        public let column: Int
    }

    /// O mesmo passo com a exceção do JavaScriptCore, que vem em inglês, no idioma do app, e com a
    /// função pronta em que ela nasceu. O trecho que o motor cita é do código dela, que o aluno não vê.
    func inWords(of language: AppLanguage) -> TestStep {
        guard let error, let colon = error.firstRange(of: ": ") else { return self }
        var message = String(error[colon.upperBound...])
        if within != nil { message.replace(/\ \(evaluating '.*'\)$/.dotMatchesNewlines(), with: "") }
        var step = self
        let words = JavaScriptErrors.engine(message, language: language)
        step.error = error[..<colon.upperBound] + (within == nil ? words : ReadyMessages.text(words, in: language))
        if let within {
            step.error? += "\n" + language.t(
                "It happened inside \(within), a ready-made function: check the values that reach it.",
                "Foi dentro de \(within), uma função pronta: confira os valores que chegam a ela."
            )
        }
        return step
    }

    /// As duas listas de linhas e onde elas se separam.
    public var difference: LineDifference? {
        guard let expectedLines, let actualLines else { return nil }
        return LineDifference(expected: expectedLines, actual: actualLines)
    }
}

public struct LineDifference: Hashable, Sendable {
    public let expected: [String]
    public let actual: [String]
    /// A primeira linha diferente, contada do 0. Quando uma lista é o começo da outra, é a primeira que
    /// falta nela.
    public let first: Int

    init(expected: [String], actual: [String]) {
        self.expected = expected
        self.actual = actual
        first = zip(expected, actual).enumerated().first { $0.element.0 != $0.element.1 }?.offset ?? min(expected.count, actual.count)
    }

    /// As linhas que cabem na tela: numa lista longa, só as de perto da diferença.
    public func shown(of lines: [String], limit: Int = 16) -> Range<Int> {
        let longest = max(expected.count, actual.count)
        let start = longest <= limit ? 0 : max(0, min(first - 5, longest - limit))
        return min(start, lines.count)..<min(start + limit, lines.count)
    }
}

public struct TestResult: Hashable, Sendable, Identifiable {
    public enum Outcome: Hashable, Sendable {
        case passed, failed
        /// Passou do prazo: provável laço infinito.
        case timedOut
    }

    public let index: Int
    public let name: String
    public let outcome: Outcome
    public let steps: [TestStep]
    public let logs: [String]

    public var id: Int { index }
    public var passed: Bool { outcome == .passed }
    public var firstFailure: TestStep? { steps.first { !$0.ok } }
}

public enum SuiteOutcome: Hashable, Sendable {
    case ran([TestResult])
    case compileFailed(CompileError)
    /// O harness falhou fora de um teste. É defeito do app, não do aluno.
    case failed(String)
}

extension PieceRunner {
    /// Roda os testes de um checkpoint com a peça do aluno; as outras peças são as de referência.
    public func test(_ checkpoint: Checkpoint, code: String, language: AppLanguage) async -> SuiteOutcome {
        await perform { self.executeTests(checkpoint, code: code, language: language) }
    }

    /// Os nomes dos testes, para a lista aparecer antes da primeira rodada.
    public func testNames(_ checkpoint: Checkpoint, language: AppLanguage) async -> [String] {
        await perform {
            (try? self.testContext(checkpoint, user: nil, language: language).context)
                .flatMap { $0.evaluateScript("__tests.names()")?.toString() }
                .flatMap { try? JSONDecoder().decode([String].self, from: Data($0.utf8)) } ?? []
        }
    }

    private struct LoadFailure: Error {
        let outcome: SuiteOutcome
    }

    /// Um contexto com as peças de referência, o harness, os testes e, se houver, o arquivo do aluno.
    private func testContext(_ checkpoint: Checkpoint, user: String?, language: AppLanguage) throws -> (context: JSContext, watchdog: Watchdog) {
        let tests: String
        switch strip(SourceFile(name: "tests-\(checkpoint.id)", code: checkpoint.tests), language: language) {
        case .success(let js): tests = js
        case .failure(let error):
            throw LoadFailure(outcome: .failed(language.t(
                "tests for \(checkpoint.id) failed to compile: \(error.message)",
                "os testes de \(checkpoint.id) não compilam: \(error.message)"
            )))
        }
        guard let context = JSContext(virtualMachine: JSVirtualMachine()) else { throw EngineFailure.noContext }
        let watchdog = Watchdog(context: context)
        for script in references + [harness] { try load(script, into: context) }
        context.objectForKeyedSubscript("__tests")?.objectForKeyedSubscript("setLang")?.call(withArguments: [language.rawValue])
        context.evaluateScript("(function(){" + tests + "\n})();", withSourceURL: URL(string: "tests.ts"))
        if let e = context.exception {
            throw LoadFailure(outcome: .failed(language.t(
                "tests for \(checkpoint.id) failed to load: \(e)",
                "os testes de \(checkpoint.id) não carregaram: \(e)"
            )))
        }
        context.evaluateScript("var __user = [];")

        if let user {
            let names = try exportedNames()
            watchdog.arm(seconds: Self.testTimeLimit)
            context.evaluateScript(Self.wrap(user, names: names, console: "__tests.console"), withSourceURL: URL(string: "user/\(checkpoint.id).ts"))
            watchdog.disarm()
            if watchdog.fired {
                throw LoadFailure(outcome: .compileFailed(CompileError(
                    file: checkpoint.id,
                    message: language.t(
                        "The file did not finish loading: there is an infinite loop outside functions.",
                        "O arquivo não terminou de carregar: há um laço sem fim fora das funções."
                    ),
                    line: nil
                )))
            }
            if let e = context.exception {
                throw LoadFailure(outcome: .compileFailed(Self.compileError(e, file: checkpoint.id, language: language)))
            }
        }
        return (context, watchdog)
    }

    private func executeTests(_ checkpoint: Checkpoint, code: String, language: AppLanguage) -> SuiteOutcome {
        let user: String
        switch strip(SourceFile(name: checkpoint.id, code: code), language: language) {
        case .success(let js): user = js
        case .failure(let error): return .compileFailed(error)
        }

        var loaded: (context: JSContext, watchdog: Watchdog)
        do {
            loaded = try testContext(checkpoint, user: user, language: language)
        } catch let failure as LoadFailure {
            return failure.outcome
        } catch {
            return .failed("\(error)")
        }

        let names = loaded.context.evaluateScript("__tests.names()")?.toString()
            .flatMap { try? JSONDecoder().decode([String].self, from: Data($0.utf8)) } ?? []
        let own = checkpoint.pieces
        var results: [TestResult] = []

        for index in names.indices {
            let (context, watchdog) = loaded
            let tests = context.objectForKeyedSubscript("__tests")!
            // Um prazo para cada metade: a referência não gasta o da peça do aluno.
            watchdog.arm(seconds: Self.testTimeLimit)
            let mine = tests.invokeMethod("runMine", withArguments: [index, context.objectForKeyedSubscript("__user") as Any, own, language.rawValue])
            watchdog.disarm()
            var value: JSValue?
            if !watchdog.fired, context.exception == nil {
                watchdog.arm(seconds: Self.testTimeLimit)
                value = tests.invokeMethod("withReference", withArguments: [mine as Any])
                watchdog.disarm()
            }

            if watchdog.fired {
                results.append(TestResult(index: index, name: names[index], outcome: .timedOut, steps: [], logs: []))
                // O contexto interrompido pode ter ficado pela metade: o teste seguinte começa num novo.
                guard let fresh = try? testContext(checkpoint, user: user, language: language) else { break }
                loaded = fresh
                continue
            }
            if let e = context.exception {
                return .failed(language.t(
                    "the test harness failed on \(names[index]): \(e)",
                    "o harness falhou no teste \(names[index]): \(e)"
                ))
            }
            guard let text = value?.toString(), let run = try? JSONDecoder().decode(Run.self, from: Data(text.utf8)) else {
                return .failed(language.t(
                    "the test harness did not return a result for \(names[index])",
                    "o harness não devolveu o teste \(names[index])"
                ))
            }
            results.append(TestResult(index: index, name: run.name, outcome: run.passed ? .passed : .failed, steps: run.steps.map { $0.inWords(of: language) }, logs: run.logs))
        }
        return .ran(results)
    }

    private struct Run: Decodable {
        let name: String
        let passed: Bool
        let steps: [TestStep]
        let logs: [String]
    }
}
