import Foundation
import CodeCore
import LearnCore

/// Um script do Rascunho ou de um exemplo de capítulo, depois de rodar.
public struct RunOutcome: Sendable {
    /// Os erros de sintaxe (e aí `process` é nil), ou as reclamações do bash durante a execução e
    /// os avisos do ShellCheck.
    public let diagnostics: [Diagnostic]
    /// Nil quando o bash recusou a sintaxe e o script nem começou.
    public let process: ProcessResult?

    public init(diagnostics: [Diagnostic], process: ProcessResult?) {
        self.diagnostics = diagnostics
        self.process = process
    }

    public var ran: Bool { process != nil }
    public var errors: [Diagnostic] { diagnostics.filter { $0.level == .error } }
    public var warnings: [Diagnostic] { diagnostics.filter { $0.level == .warning } }
}

/// O que não bateu num teste.
public enum Mismatch: Sendable, Hashable {
    case stdout(expected: String, got: String)
    case status(expected: Int32, got: Int32)
    /// A saída de erro devia conter `expected`.
    case stderr(expected: String, got: String)
    /// O arquivo devia existir com este conteúdo; `got` nil quando ele nem existe.
    case file(name: String, expected: String, got: String?)
    /// Um arquivo que devia ter sido apagado continua lá.
    case leftover(name: String)
}

/// O resultado de um teste: uma execução do script.
public struct TestResult: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable {
        case passed, failed, timedOut
    }

    public let index: Int
    public let test: TestCase
    public let outcome: Outcome
    public let mismatches: [Mismatch]
    /// A execução; nil se o app não conseguiu nem abrir o bash.
    public let process: ProcessResult?
    /// As reclamações do bash que apontam uma linha do script.
    public let diagnostics: [Diagnostic]
    /// Falha do app, e não do script.
    public let failure: String?

    public var passed: Bool { outcome == .passed }
}

public enum SuiteOutcome: Sendable {
    case ran([TestResult])
    /// O `bash -n` recusou o script: nenhum teste rodou.
    case syntaxError([Diagnostic])
    /// O código usa o que o exercício proíbe; nem chega a rodar.
    case rejected([Exercise.Violation])
    /// O app não conseguiu rodar (disco cheio, pasta temporária): não é culpa do script.
    case failed(String)
}

/// Uma etapa de um pipeline e o que sai dela.
public struct StageResult: Sendable, Hashable, Identifiable {
    public let index: Int
    public let command: String
    public let process: ProcessResult?
    public var id: Int { index }
}

/// Roda scripts com o `/bin/bash` do sistema. Cada rodada usa uma pasta temporária própria, com
/// os arquivos que ela pede, apagada no fim.
public actor ShellRunner {
    /// Prazo de cada teste e de cada script. Um laço sem fim, ou um `read` esperando o teclado,
    /// é interrompido aqui.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)

    /// O idioma das mensagens do próprio app; as do bash são as dele.
    public let language: AppLanguage
    /// O ShellCheck, para os avisos do Rascunho.
    public let shellcheck: URL?

    public init(language: AppLanguage = .en, shellcheck: URL? = nil) {
        self.language = language
        self.shellcheck = shellcheck
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    // MARK: Scripts

    /// Confere a sintaxe com `bash -n` e, se passar, roda. Com `lint`, o ShellCheck (se houver)
    /// roda junto e o que ele aponta volta como aviso.
    public func run(_ code: String, fileName: String = "script.sh", stdin: String? = nil, arguments: [String] = [],
                    files: [String: String] = [:], lint: Bool = false) async -> RunOutcome {
        let dir: URL
        do { dir = try workDirectory(code: code, fileName: fileName, files: files) } catch {
            return RunOutcome(diagnostics: [appError(t("Could not prepare the temporary folder: ", "Não deu para preparar a pasta temporária: ") + error.localizedDescription)],
                              process: nil)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        let syntax = await checkSyntax(fileName: fileName, code: code, in: dir)
        if !syntax.isEmpty { return RunOutcome(diagnostics: syntax, process: nil) }
        async let warnings = lint ? self.lint(fileName: fileName, code: code, in: dir) : []
        do {
            let process = try await ProcessRunner.run(ShellInfo.bash, arguments: [fileName] + arguments, in: dir,
                                                      environment: ShellInfo.environment(home: dir), stdin: stdin,
                                                      timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
            let runtime = Diagnostic.parseBash(process.stderr, file: fileName, source: code, origin: .runtime)
            return RunOutcome(diagnostics: runtime + (await warnings), process: process)
        } catch {
            return RunOutcome(diagnostics: [appError(t("Could not run bash: ", "Não deu para rodar o bash: ") + "\(error)")], process: nil)
        }
    }

    /// Roda cada prefixo do pipeline: só a primeira etapa, as duas primeiras, e assim por diante.
    public func stages(_ trace: PipelineTrace, files: [String: String] = [:]) async -> [StageResult] {
        await withTaskGroup(of: StageResult.self) { group in
            for index in trace.stages.indices {
                group.addTask {
                    let script = trace.script(through: index)
                    let outcome = await self.run(script, fileName: CodeExample.fileName(self.language), files: files)
                    return StageResult(index: index, command: trace.stages[index], process: outcome.process)
                }
            }
            var all: [StageResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
    }

    // MARK: Exercícios

    /// Confere a sintaxe e roda o script uma vez por teste, cada uma numa pasta própria e em
    /// paralelo. Sem `enforcing`, roda mesmo com palavra proibida: é como os testes do pacote
    /// conferem que o script de um exercício de refatorar já funciona.
    public func test(_ exercise: Exercise, code: String, data: [String: String], enforcing: Bool = true) async -> SuiteOutcome {
        let violations = exercise.violations(in: code)
        if enforcing, !violations.isEmpty { return .rejected(violations) }
        let shared = data.filter { exercise.data.contains($0.key) }
        let probe: URL
        do { probe = try workDirectory(code: code, fileName: exercise.fileName, files: [:]) } catch {
            return .failed(t("Could not prepare the temporary folder: ", "Não deu para preparar a pasta temporária: ") + error.localizedDescription)
        }
        let syntax = await checkSyntax(fileName: exercise.fileName, code: code, in: probe)
        try? FileManager.default.removeItem(at: probe)
        if !syntax.isEmpty { return .syntaxError(syntax) }

        let language = language
        let results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.tests.enumerated() {
                group.addTask {
                    await Self.runTest(test, index: i, code: code, fileName: exercise.fileName, files: shared, language: language)
                }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        return .ran(results)
    }

    static func runTest(_ test: TestCase, index: Int, code: String, fileName: String, files: [String: String],
                        language: AppLanguage) async -> TestResult {
        func broken(_ message: String) -> TestResult {
            TestResult(index: index, test: test, outcome: .failed, mismatches: [], process: nil, diagnostics: [], failure: message)
        }
        let dir: URL
        do {
            dir = try makeWorkDirectory(code: code, fileName: fileName, files: files.merging(test.files) { $1 })
        } catch {
            return broken(language.t("Could not prepare the test folder: ", "Não deu para preparar a pasta do teste: ") + error.localizedDescription)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        let process: ProcessResult
        do {
            process = try await ProcessRunner.run(ShellInfo.bash, arguments: [fileName] + test.args, in: dir,
                                                  environment: ShellInfo.environment(home: dir), stdin: test.stdin,
                                                  timeout: testTimeLimit, outputLimit: 64 * 1024)
        } catch {
            return broken(language.t("Could not run bash: ", "Não deu para rodar o bash: ") + "\(error)")
        }
        let diagnostics = Diagnostic.parseBash(process.stderr, file: fileName, source: code, origin: .runtime)
        if process.timedOut {
            return TestResult(index: index, test: test, outcome: .timedOut, mismatches: [], process: process,
                              diagnostics: diagnostics, failure: nil)
        }
        var mismatches: [Mismatch] = []
        if let expected = test.stdout, !sameOutput(expected, process.stdout) {
            mismatches.append(.stdout(expected: expected, got: process.stdout))
        }
        if process.status != test.status {
            mismatches.append(.status(expected: test.status, got: process.status))
        }
        if let expected = test.stderr, !process.stderr.contains(expected) {
            mismatches.append(.stderr(expected: expected, got: process.stderr))
        }
        for (name, expected) in test.filesAfter.sorted(by: { $0.key < $1.key }) {
            let got = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
            if got.map({ !sameOutput(expected, $0) }) ?? true {
                mismatches.append(.file(name: name, expected: expected, got: got))
            }
        }
        for name in test.absent where FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path) {
            mismatches.append(.leftover(name: name))
        }
        return TestResult(index: index, test: test, outcome: mismatches.isEmpty ? .passed : .failed, mismatches: mismatches,
                          process: process, diagnostics: diagnostics, failure: nil)
    }

    /// Iguais, a menos de uma quebra de linha no fim: `printf 'x'` e `echo x` dão o mesmo resultado.
    public static func sameOutput(_ a: String, _ b: String) -> Bool {
        func trimmed(_ s: String) -> Substring { s.hasSuffix("\n") ? s.dropLast() : s[...] }
        return trimmed(a) == trimmed(b)
    }

    // MARK: Apoio

    /// `bash -n`: lê o script inteiro sem rodar nada. Volta vazio quando a sintaxe está certa.
    private func checkSyntax(fileName: String, code: String, in dir: URL) async -> [Diagnostic] {
        guard let result = try? await ProcessRunner.run(ShellInfo.bash, arguments: ["-n", fileName], in: dir,
                                                        environment: ShellInfo.environment(home: dir), timeout: .seconds(5)) else {
            return [appError(t("Could not run bash -n.", "Não deu para rodar o bash -n."))]
        }
        guard result.status != 0 else { return [] }
        let found = Diagnostic.parseBash(result.stderr, file: fileName, source: code, origin: .syntax)
        return found.isEmpty ? [appError(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines))] : found
    }

    private func lint(fileName: String, code: String, in dir: URL) async -> [Diagnostic] {
        guard let shellcheck,
              let result = try? await ProcessRunner.run(shellcheck.path, arguments: ["-f", "gcc", "-s", "bash", "-x", fileName], in: dir,
                                                        environment: ShellInfo.environment(home: dir), timeout: .seconds(10)) else { return [] }
        return Diagnostic.parseShellCheck(result.stdout, file: fileName, source: code)
    }

    private func workDirectory(code: String, fileName: String, files: [String: String]) throws -> URL {
        try Self.makeWorkDirectory(code: code, fileName: fileName, files: files)
    }

    /// Uma pasta nova com o script e os arquivos pedidos (nomes com `/` criam subpastas).
    static func makeWorkDirectory(code: String, fileName: String, files: [String: String]) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LearnShell", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, content) in files {
            let url = dir.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: false, encoding: .utf8)
        }
        try code.write(to: dir.appendingPathComponent(fileName), atomically: false, encoding: .utf8)
        // `realpath`: no macOS a pasta temporária passa por um link (/var → /private/var), e o
        // `pwd` do script mostraria o outro nome.
        return dir.resolvingSymlinksInPath()
    }

    private func appError(_ message: String) -> Diagnostic {
        Diagnostic(id: 0, level: .error, source: .syntax, message: message, file: nil, line: nil, column: nil, rendered: message)
    }
}
