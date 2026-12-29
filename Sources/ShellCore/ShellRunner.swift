import Foundation
import CodeCore
import LearnCore

/// Roda scripts com o `/bin/bash` do sistema. Cada rodada usa uma pasta temporária própria, com
/// os arquivos que ela pede, apagada no fim.
public actor ShellRunner: CodeRunner {
    /// Prazo de cada teste e de cada script. Um laço sem fim, ou um `read` esperando o teclado,
    /// é interrompido aqui.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)
    public nonisolated var testTimeLimit: Duration { Self.testTimeLimit }
    public nonisolated var runTimeLimit: Duration { Self.runTimeLimit }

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

    public func run(_ program: Program) async -> RunOutcome {
        await run(program.code, fileName: program.fileName, stdin: program.stdin, arguments: program.arguments,
                  files: program.files, lint: program.lint)
    }

    /// Cada exemplo roda numa pasta própria, com os arquivos de exemplo do curso dentro.
    public func run(example: CodeExample, course: Course) async -> RunOutcome {
        let outcome = await run(example.source, fileName: ShellLanguage().exampleFile(in: language), files: course.dataFiles)
        return ShellLanguage.localize(outcome, of: example)
    }

    public func reveal(_ exercise: Exercise, course: Course) async -> RunOutcome {
        await run(exercise.starter, fileName: exercise.fileName, files: course.dataFiles.filter { exercise.data.contains($0.key) })
    }

    public func stages(_ trace: PipelineTrace, course: Course) async -> [StageResult] {
        await stages(trace, files: course.dataFiles)
    }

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
            let process = try await ProcessRunner.run(ShellToolchain.bash, arguments: [fileName] + arguments, in: dir,
                                                      environment: ShellToolchain.environment(home: dir), stdin: stdin,
                                                      timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
            let runtime = Self.complaints(process, fileName: fileName, code: code)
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
                    let outcome = await self.run(script, fileName: ShellLanguage().exampleFile(in: self.language), files: files)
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
    public func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome {
        await test(exercise, code: code, data: course.dataFiles)
    }

    public func test(_ exercise: Exercise, code: String, data: [String: String], enforcing: Bool = true) async -> SuiteOutcome {
        let violations = ShellLanguage().violations(of: exercise, in: code)
        if enforcing, !violations.isEmpty { return .rejected(violations) }
        let shared = data.filter { exercise.data.contains($0.key) }
        let probe: URL
        do { probe = try workDirectory(code: code, fileName: exercise.fileName, files: [:]) } catch {
            return .failed(t("Could not prepare the temporary folder: ", "Não deu para preparar a pasta temporária: ") + error.localizedDescription)
        }
        let syntax = await checkSyntax(fileName: exercise.fileName, code: code, in: probe)
        try? FileManager.default.removeItem(at: probe)
        if !syntax.isEmpty { return .compileFailed(syntax) }

        let language = language
        // Sem `enforcing`, o script inicial ainda usa os programas que o exercício manda tirar.
        let builtinsOnly = enforcing && exercise.options["builtinsOnly"]?.bool == true
        let ignoresIndent = exercise.options["ignoresIndent"]?.bool == true
        let leavesNothing = exercise.options["leavesNothing"]?.bool == true
        let results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.tests.enumerated() {
                group.addTask {
                    await Self.runTest(test, index: i, code: code, fileName: exercise.fileName, files: shared, builtinsOnly: builtinsOnly,
                                       ignoresIndent: ignoresIndent, leavesNothing: leavesNothing, language: language)
                }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        let outcome = SuiteOutcome.ran(results, warnings: [])
        return enforcing ? ShellLanguage().requiring(exercise, in: code, outcome) : outcome
    }

    static func runTest(_ test: TestCase, index: Int, code: String, fileName: String, files: [String: String],
                        builtinsOnly: Bool = false, ignoresIndent: Bool = false, leavesNothing: Bool = false,
                        language: AppLanguage) async -> TestResult {
        let program = test.program ?? ProgramTest()
        func broken(_ message: String) -> TestResult {
            TestResult(index: index, test: test, outcome: .failed, failure: message)
        }
        let initial = files.merging(program.files) { $1 }
        // `absent` também aceita uma pasta.
        func existed(_ name: String) -> Bool { initial.keys.contains { $0 == name || $0.hasPrefix(name + "/") } }
        let dir: URL
        do {
            dir = try makeWorkDirectory(code: code, fileName: fileName, files: initial)
        } catch {
            return broken(language.t("Could not prepare the test folder: ", "Não deu para preparar a pasta do teste: ") + error.localizedDescription)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        let process: ProcessResult
        do {
            process = try await ProcessRunner.run(ShellToolchain.bash, arguments: [fileName] + program.args, in: dir,
                                                  environment: ShellToolchain.environment(home: dir, builtinsOnly: builtinsOnly), stdin: program.stdin,
                                                  timeout: testTimeLimit, outputLimit: outputLimit)
        } catch {
            return broken(language.t("Could not run bash: ", "Não deu para rodar o bash: ") + "\(error)")
        }
        let diagnostics = complaints(process, fileName: fileName, code: code)
        if process.truncated {
            return TestResult(index: index, test: test, outcome: .printedTooMuch, process: process, diagnostics: diagnostics)
        }
        if process.timedOut {
            return TestResult(index: index, test: test, outcome: .timedOut, process: process, diagnostics: diagnostics)
        }
        var mismatches: [Mismatch] = []
        if let expected = program.stdout, !sameOutput(expected, process.stdout, ignoringIndent: ignoresIndent) {
            mismatches.append(.stdout(expected: expected, got: process.stdout))
        }
        if !program.status.accepts(process.status) {
            mismatches.append(.status(expected: program.status, got: process.status))
        }
        if let expected = program.stderr, !process.stderr.contains(expected) {
            mismatches.append(.stderr(expected: expected, got: process.stderr))
        }
        for (name, expected) in program.filesAfter.sorted(by: { $0.key < $1.key }) {
            let url = dir.appendingPathComponent(name)
            if name.hasSuffix("/"), (try? url.checkResourceIsReachable()) == true { continue }
            guard let got = contents(of: url, limit: expected.utf8.count + outputLimit) else {
                mismatches.append(.missing(name: name, expected: expected, existed: existed(name)))
                continue
            }
            if !sameOutput(expected, got) { mismatches.append(.file(name: name, expected: expected, got: got)) }
        }
        for name in program.absent where FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path) {
            mismatches.append(.leftover(name: name, existed: existed(name)))
        }
        if leavesNothing {
            // O nome que o `mktemp` sorteou ninguém sabe antes: sobrou tudo o que não estava lá nem era esperado.
            let known = Set((Array(initial.keys) + program.filesAfter.keys + program.absent + [fileName]).map { $0.prefix { $0 != "/" } })
            for name in ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted() where !known.contains(name[...]) {
                mismatches.append(.leftover(name: name, existed: false))
            }
        }
        // Uma conta que quebra pode cair no ramo certo por acaso: `(( 08 >= 70 ))` dá erro, e o `else` acerta.
        // A mensagem do bash e a linha dela a tela já mostra, pelos `diagnostics`.
        if mismatches.isEmpty, program.status == 0 || program.status == .any, program.stderr == nil, !diagnostics.isEmpty {
            return TestResult(index: index, test: test, outcome: .failed,
                              message: language.t("What came out is right, but bash reported an error while the script ran.",
                                                  "O que saiu está certo, mas o bash acusou um erro enquanto o script rodava."),
                              process: process, diagnostics: diagnostics)
        }
        return TestResult(index: index, test: test, outcome: mismatches.isEmpty ? .passed : .failed, mismatches: mismatches,
                          process: process, diagnostics: diagnostics)
    }

    /// Iguais, a menos de uma quebra de linha no fim: `printf 'x'` e `echo x` dão o mesmo resultado.
    /// Com `ignoringIndent`, os espaços no começo das linhas não contam: cada `uniq -c` alinha a
    /// contagem de um jeito, e quem conta com o `awk` não alinha.
    public static func sameOutput(_ a: String, _ b: String, ignoringIndent: Bool = false) -> Bool {
        func trimmed(_ s: String) -> Substring {
            let s = ignoringIndent ? s.replacing(/(?m)^ +/, with: "") : s
            return s.hasSuffix("\n") ? s.dropLast() : s[...]
        }
        return trimmed(a) == trimmed(b)
    }

    // MARK: Apoio

    /// O que um teste guarda da saída de um script.
    private static let outputLimit = 64 * 1024

    /// O que o bash reclamou enquanto o script rodava. O teto de saída corta a última linha no
    /// meio, e meia mensagem pareceria outra reclamação.
    private static func complaints(_ process: ProcessResult, fileName: String, code: String) -> [Diagnostic] {
        var stderr = process.stderr
        if process.truncated, let end = stderr.lastIndex(of: "\n") { stderr = String(stderr[...end]) }
        return Diagnostic.parseBash(stderr, file: fileName, source: code, origin: .runtime)
    }

    /// O conteúdo de um arquivo que o script deixou, só até o que basta para ver que é outro.
    private static func contents(of file: URL, limit: Int) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        do {
            return String(decoding: try handle.read(upToCount: limit) ?? Data(), as: UTF8.self)
        } catch {
            return nil
        }
    }

    /// `bash -n`: lê o script inteiro sem rodar nada. Volta vazio quando a sintaxe está certa.
    private func checkSyntax(fileName: String, code: String, in dir: URL) async -> [Diagnostic] {
        guard let result = try? await ProcessRunner.run(ShellToolchain.bash, arguments: ["-n", fileName], in: dir,
                                                        environment: ShellToolchain.environment(home: dir), timeout: .seconds(5)) else {
            return [appError(t("Could not run bash -n.", "Não deu para rodar o bash -n."))]
        }
        guard result.status != 0 else { return [] }
        let found = Diagnostic.parseBash(result.stderr, file: fileName, source: code, origin: .syntax)
            .map { $0.within(code, file: fileName) }
        return found.isEmpty ? [appError(result.stderr.trimmingCharacters(in: .whitespacesAndNewlines))] : found
    }

    private func lint(fileName: String, code: String, in dir: URL) async -> [Diagnostic] {
        guard let shellcheck,
              let result = try? await ProcessRunner.run(shellcheck.path, arguments: ["-f", "gcc", "-s", "bash", "-x", fileName], in: dir,
                                                        environment: ShellToolchain.environment(home: dir), timeout: .seconds(10)) else { return [] }
        return Diagnostic.parseShellCheck(result.stdout, file: fileName, source: code)
    }

    private func workDirectory(code: String, fileName: String, files: [String: String]) throws -> URL {
        try Self.makeWorkDirectory(code: code, fileName: fileName, files: files)
    }

    /// Uma pasta nova com o script e os arquivos pedidos (nomes com `/` criam subpastas). Um nome
    /// que termina em `/` é uma pasta vazia, e o conteúdo é só o que a tela mostra dela.
    static func makeWorkDirectory(code: String, fileName: String, files: [String: String]) throws -> URL {
        let dir = LearnResources.temporary("shell/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, content) in files {
            let url = dir.appendingPathComponent(name)
            if name.hasSuffix("/") {
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                continue
            }
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: false, encoding: .utf8)
        }
        try code.write(to: dir.appendingPathComponent(fileName), atomically: false, encoding: .utf8)
        // `realpath`: no macOS a pasta temporária passa por um link (/var → /private/var), e o
        // `pwd` do script mostraria o outro nome.
        return dir.resolvingSymlinksInPath()
    }

    private func appError(_ message: String) -> Diagnostic {
        Diagnostic(id: 0, level: .error, source: .syntax, message: message)
    }
}
