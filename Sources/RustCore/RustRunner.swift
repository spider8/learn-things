import Foundation
import CodeCore
import LearnCore

/// Compila e roda Rust com o `rustc` da máquina. Cada rodada usa uma pasta temporária própria,
/// apagada no fim.
public actor RustRunner: CodeRunner {
    public let toolchain: RustToolchain

    /// Prazo de cada teste e de cada programa. Um laço sem fim é interrompido aqui.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)
    static let compileTimeLimit: Duration = .seconds(60)
    public nonisolated var testTimeLimit: Duration { Self.testTimeLimit }
    public nonisolated var runTimeLimit: Duration { Self.runTimeLimit }
    /// O idioma das mensagens do próprio app (pasta temporária, prazo); as do rustc são as dele.
    public let language: AppLanguage

    public init(toolchain: RustToolchain, language: AppLanguage = .en) {
        self.toolchain = toolchain
        self.language = language
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    // MARK: Exercícios

    /// Compila o arquivo do aluno com o módulo de testes e roda cada teste num processo próprio,
    /// para um laço sem fim num teste não levar os outros junto.
    public func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome {
        let violations = RustLanguage().violations(of: exercise, in: code)
        if !violations.isEmpty { return .rejected(violations) }
        let dir: URL
        do { dir = try makeWorkDirectory() } catch { return .failed(t("Could not create the temporary folder: ", "Não deu para criar a pasta temporária: ") + error.localizedDescription) }
        defer { try? FileManager.default.removeItem(at: dir) }

        // O módulo de testes entra numa linha no fim: as linhas do aluno ficam com os mesmos números,
        // e um erro nos testes aponta para `testes.rs` (`tests.rs` no inglês). A linha não tem aspas,
        // que fechariam um texto que o aluno deixou aberto e criariam erros que não são dele.
        let module = RustLanguage.testModule(exercise)
        let source = code + (code.hasSuffix("\n") ? "" : "\n")
            + "#[cfg(test)] mod \(module);\n"
        let binary = dir.appendingPathComponent("testes-bin")
        do {
            try source.write(to: dir.appendingPathComponent(exercise.fileName), atomically: true, encoding: .utf8)
            try exercise.testSource.write(to: dir.appendingPathComponent(module + ".rs"), atomically: true, encoding: .utf8)
        } catch {
            return .failed(t("Could not save the code: ", "Não deu para gravar o código: ") + error.localizedDescription)
        }

        let compile: ProcessResult
        do {
            compile = try await rustc(["--test", exercise.fileName, "-o", binary.path], in: dir)
        } catch {
            return .failed(t("Could not open rustc at \(toolchain.rustc.path): ", "Não deu para abrir o rustc em \(toolchain.rustc.path): ") + error.localizedDescription)
        }
        // A linha do módulo de testes não é do aluno: um erro nela volta para o fim do código dele.
        let diagnostics = Diagnostic.ofExercise(Diagnostic.parseRustc(compile.stderr).map { $0.within(code, file: exercise.fileName) },
                                                testFiles: [module + ".rs"])
        if compile.timedOut {
            let limit = Self.compileTimeLimit.seconds
            return .failed(t("rustc took longer than \(limit) s and was stopped.", "O rustc passou de \(limit) s e foi interrompido."))
        }
        guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
            let errors = diagnostics.filter { $0.level == .error }
            return errors.isEmpty ? .failed(compile.stderr.isEmpty ? t("rustc failed without saying why.", "O rustc falhou sem dizer por quê.") : compile.stderr) : .compileFailed(diagnostics)
        }

        let language = language
        let results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.tests.enumerated() {
                group.addTask { await Self.runTest(binary, index: i, test: test, module: module, in: dir, language: language) }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        return RustLanguage().requiring(exercise, in: code, .ran(results, warnings: diagnostics.filter { $0.level == .warning }))
    }

    static func runTest(_ binary: URL, index: Int, test: TestCase, module: String, in dir: URL, language: AppLanguage) async -> TestResult {
        let name = "\(module)::\(test.function ?? "")"
        let result = try? await ProcessRunner.run(binary, arguments: ["--exact", name, "--test-threads", "1"],
                                                  in: dir, environment: ["RUST_BACKTRACE": "0"], timeout: testTimeLimit,
                                                  outputLimit: 64 * 1024)
        guard let result else {
            return TestResult(index: index, test: test, outcome: .failed, message: language.t("The test did not start.", "O teste não abriu."))
        }
        if result.truncated {
            return TestResult(index: index, test: test, outcome: .printedTooMuch,
                              output: TestOutput.captured(result.stdout, test: name) ?? result.stderr)
        }
        if result.timedOut {
            // O libtest guarda o que o `println!` escreve, e aqui um laço que só imprime parece um que
            // só não termina. Outra rodada, com a saída solta, mostra qual dos dois é.
            let loose = try? await ProcessRunner.run(binary, arguments: ["--exact", name, "--test-threads", "1", "--nocapture"],
                                                     in: dir, environment: ["RUST_BACKTRACE": "0"], timeout: .seconds(1),
                                                     outputLimit: 64 * 1024)
            return TestResult(index: index, test: test, outcome: loose?.truncated == true ? .printedTooMuch : .timedOut,
                              output: loose.flatMap { TestOutput.captured($0.stdout, test: name) ?? $0.stderr } ?? "")
        }
        if result.status == 0,
           result.stdout.contains("test \(name) ... ok") || result.stdout.contains("test \(name) - should panic ... ok") {
            return TestResult(index: index, test: test, outcome: .passed)
        }
        let failure = TestOutput.failure(stdout: result.stdout, stderr: result.stderr, test: name, status: result.status,
                                         language: language)
        return TestResult(index: index, test: test, outcome: .failed, message: failure.message, obtained: failure.left,
                          expected: failure.right, location: failure.location, output: failure.output)
    }

    // MARK: Programas

    /// Compila e roda um programa ou uma suíte marcada com `// rustc --test`. É o nome do
    /// arquivo que aparece nas mensagens do compilador.
    public func run(_ program: Program) async -> RunOutcome {
        let workspace = PlaygroundWorkspace(files: [PlaygroundFile(name: program.fileName, content: program.code)],
                                            activeFile: program.fileName, stdin: program.stdin ?? "")
        return await runWithRustc(workspace, entryFile: program.fileName, test: RustLanguage.usesTestHarness(program.code))
    }

    public func run(example: CodeExample, course: Course) async -> RunOutcome {
        RustLanguage.localize(await run(Program(code: example.source, fileName: "main.rs")), of: example)
    }

    public func reveal(_ exercise: Exercise, course: Course) async -> RunOutcome {
        await run(Program(code: exercise.starter, fileName: exercise.fileName))
    }

    /// Compila e roda o projeto do Rascunho (um ou vários arquivos, com `rustc` ou `Cargo`,
    /// em Depuração ou Release, com entrada padrão opcional).
    public func runProject(_ workspace: PlaygroundWorkspace, test: Bool = false) async -> RunOutcome {
        switch workspace.engine {
        case .rustc:
            let useTest = test || RustLanguage.usesTestHarness(workspace.mainCode)
            return await runWithRustc(workspace, entryFile: "main.rs", test: useTest)
        case .cargo:
            return await runWithCargo(workspace, test: test)
        }
    }

    private func runWithRustc(_ workspace: PlaygroundWorkspace, entryFile: String, test: Bool) async -> RunOutcome {
        let clock = ContinuousClock()
        let start = clock.now
        guard let dir = try? makeWorkDirectory() else {
            return RunOutcome(diagnostics: [Self.appError(t("Could not create the temporary folder.", "Não deu para criar a pasta temporária."))], process: nil,
                              compileTime: .zero, panic: nil)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        let binary = dir.appendingPathComponent("programa")
        do {
            for file in workspace.files where file.name != "Cargo.toml" {
                let safeName = URL(fileURLWithPath: file.name).lastPathComponent
                guard !safeName.isEmpty, safeName != ".", safeName != ".." else { continue }
                try file.content.write(to: dir.appendingPathComponent(safeName), atomically: true, encoding: .utf8)
            }
            var flags: [String] = []
            if test { flags.append("--test") }
            if workspace.profile == .release { flags.append("-O") }
            let compile = try await rustc(flags + [entryFile, "-o", binary.path], in: dir)
            let diagnostics = Diagnostic.parseRustc(compile.stderr)
            let compileTime = clock.now - start
            guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
                let shown = diagnostics.contains { $0.level == .error } ? diagnostics
                    : diagnostics + [Self.appError(compile.timedOut
                        ? t("rustc ran out of time.", "O rustc passou do prazo.")
                        : t("rustc failed without saying why.", "O rustc falhou sem dizer por quê."))]
                return RunOutcome(diagnostics: shown, process: nil, compileTime: compileTime, panic: nil)
            }
            // Com `#![crate_type = "lib"]`, o rustc compila e grava uma biblioteca, que não é um programa.
            guard FileManager.default.isExecutableFile(atPath: binary.path) else {
                return RunOutcome(diagnostics: diagnostics + [Self.appError(t(
                    "It compiled, but as a library, which can't run: remove the #![crate_type] line. A program needs a fn main.",
                    "Compilou, mas como biblioteca, que não roda: apague a linha #![crate_type]. Um programa precisa de uma fn main."))],
                                  process: nil, compileTime: compileTime, panic: nil)
            }
            let process = try await ProcessRunner.run(binary, in: dir, environment: ["RUST_BACKTRACE": "0"],
                                                      stdin: test ? nil : workspace.stdin,
                                                      timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
            return RunOutcome(diagnostics: diagnostics, process: process, compileTime: compileTime,
                              panic: TestOutput.panic(in: process.stderr))
        } catch {
            return RunOutcome(diagnostics: [Self.appError(t("Could not run rustc: ", "Não deu para rodar o rustc: ") + error.localizedDescription)],
                              process: nil, compileTime: clock.now - start, panic: nil)
        }
    }

    private func runWithCargo(_ workspace: PlaygroundWorkspace, test: Bool) async -> RunOutcome {
        let clock = ContinuousClock()
        let start = clock.now
        guard let cargoURL = toolchain.cargo else {
            return RunOutcome(diagnostics: [Self.appError(t("Cargo was not found next to rustc.", "O cargo não foi encontrado ao lado do rustc."))],
                              process: nil, compileTime: .zero, panic: nil)
        }
        guard let dir = try? makeWorkDirectory() else {
            return RunOutcome(diagnostics: [Self.appError(t("Could not create the temporary folder.", "Não deu para criar a pasta temporária."))],
                              process: nil, compileTime: .zero, panic: nil)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        do {
            try workspace.writeCargoProject(to: dir)
            var args = test ? ["test", "--no-run"] : ["build"]
            args += ["--message-format=json", "--color", "never"]
            if workspace.profile == .release { args.append("--release") }
            if !workspace.hasExternalDependencies { args.append("--offline") }

            var env = toolchain.environment
            let targetDir = LearnResources.temporary("rust-cargo-target")
            try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
            env["CARGO_TARGET_DIR"] = targetDir.path

            let compileTimeout: Duration = workspace.hasExternalDependencies ? .seconds(90) : .seconds(30)
            let compile = try await ProcessRunner.run(cargoURL, arguments: args, in: dir, environment: env,
                                                      timeout: compileTimeout, outputLimit: 2 * 1024 * 1024)
            let parsed = Diagnostic.parseCargo(stdout: compile.stdout, stderr: compile.stderr)
            let compileTime = clock.now - start
            guard compile.status == 0, !parsed.executables.isEmpty else {
                let shown = parsed.diagnostics.contains { $0.level == .error } ? parsed.diagnostics
                    : parsed.diagnostics + [Self.appError(compile.timedOut
                        ? t("cargo ran out of time.", "O cargo passou do prazo.")
                        : t("cargo failed without producing an executable.", "O cargo falhou sem gerar um executável."))]
                return RunOutcome(diagnostics: shown, process: nil, compileTime: compileTime, panic: nil)
            }

            if !test, let binary = parsed.executables.last {
                let process = try await ProcessRunner.run(binary, in: dir, environment: ["RUST_BACKTRACE": "0"],
                                                          stdin: workspace.stdin,
                                                          timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
                return RunOutcome(diagnostics: parsed.diagnostics, process: process, compileTime: compileTime,
                                  panic: TestOutput.panic(in: process.stderr))
            }

            // `cargo test --no-run` pode gerar executáveis para `lib.rs` e `main.rs`; rodamos todos.
            var combinedOut = ""
            var combinedErr = ""
            var finalStatus: Int32 = 0
            var totalDuration: Duration = .zero
            var timedOut = false
            var truncated = false
            for binary in parsed.executables {
                let proc = try await ProcessRunner.run(binary, in: dir, environment: ["RUST_BACKTRACE": "0"],
                                                       timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
                if !combinedOut.isEmpty, !proc.stdout.isEmpty { combinedOut += "\n" }
                combinedOut += proc.stdout
                if !combinedErr.isEmpty, !proc.stderr.isEmpty { combinedErr += "\n" }
                combinedErr += proc.stderr
                totalDuration += proc.duration
                if proc.status != 0 { finalStatus = proc.status }
                if proc.timedOut { timedOut = true; break }
                if proc.truncated { truncated = true; break }
            }
            let process = ProcessResult(status: finalStatus, stdout: combinedOut, stderr: combinedErr,
                                        timedOut: timedOut, truncated: truncated, duration: totalDuration)
            return RunOutcome(diagnostics: parsed.diagnostics, process: process, compileTime: compileTime,
                              panic: TestOutput.panic(in: combinedErr))
        } catch {
            return RunOutcome(diagnostics: [Self.appError(t("Could not run cargo: ", "Não deu para rodar o cargo: ") + error.localizedDescription)],
                              process: nil, compileTime: clock.now - start, panic: nil)
        }
    }

    public enum FormatOutcome: Sendable {
        case formatted(String)
        case failed(String)
    }

    /// Formata código Rust usando o `rustfmt` instalado junto ao `rustc`.
    public func format(_ code: String) async -> FormatOutcome {
        guard let rustfmt = toolchain.rustfmt else {
            return .failed(t("rustfmt was not found next to rustc.", "O rustfmt não foi encontrado ao lado do rustc."))
        }
        do {
            let result = try await ProcessRunner.run(
                rustfmt,
                arguments: ["--edition", RustToolchain.edition, "--emit", "stdout"],
                environment: toolchain.environment,
                stdin: code,
                timeout: .seconds(10),
                outputLimit: 1024 * 1024
            )
            guard result.succeeded else {
                let err = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                return .failed(err.isEmpty ? t("rustfmt could not format this code.", "O rustfmt não conseguiu formatar este código.") : err)
            }
            return .formatted(result.stdout)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Executa `cargo clippy` no projeto do Rascunho e devolve os diagnósticos e avisos idiomáticos.
    /// O Clippy só lê o código: `process` é sempre nil, e os erros com `lint` são regras dele, não do compilador.
    public func clippy(_ workspace: PlaygroundWorkspace) async -> RunOutcome {
        let clock = ContinuousClock()
        let start = clock.now
        guard let cargoURL = toolchain.cargo, toolchain.hasClippy else {
            return RunOutcome(diagnostics: [Self.appError(t("cargo clippy was not found next to rustc.", "O cargo clippy não foi encontrado ao lado do rustc."))],
                              process: nil, compileTime: .zero, panic: nil)
        }
        guard let dir = try? makeWorkDirectory() else {
            return RunOutcome(diagnostics: [Self.appError(t("Could not create the temporary folder.", "Não deu para criar a pasta temporária."))],
                              process: nil, compileTime: .zero, panic: nil)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        do {
            try workspace.writeCargoProject(to: dir)
            var args = ["clippy", "--all-targets", "--message-format=json", "--color", "never"]
            if !workspace.hasExternalDependencies { args.append("--offline") }
            var env = toolchain.environment
            let targetDir = LearnResources.temporary("rust-cargo-target")
            try? FileManager.default.createDirectory(at: targetDir, withIntermediateDirectories: true)
            env["CARGO_TARGET_DIR"] = targetDir.path
            let result = try await ProcessRunner.run(cargoURL, arguments: args, in: dir, environment: env,
                                                     timeout: .seconds(30), outputLimit: 2 * 1024 * 1024)
            let parsed = Diagnostic.parseCargo(stdout: result.stdout, stderr: result.stderr)
            let elapsed = clock.now - start
            guard result.status == 0 else {
                let shown = parsed.diagnostics.contains { $0.level == .error } ? parsed.diagnostics
                    : parsed.diagnostics + [Self.appError(t("cargo clippy failed.", "O cargo clippy falhou."))]
                return RunOutcome(diagnostics: shown, process: nil, compileTime: elapsed, panic: nil)
            }
            return RunOutcome(diagnostics: parsed.diagnostics, process: nil, compileTime: elapsed, panic: nil)
        } catch {
            return RunOutcome(diagnostics: [Self.appError(t("Could not run clippy: ", "Não deu para rodar o clippy: ") + error.localizedDescription)],
                              process: nil, compileTime: clock.now - start, panic: nil)
        }
    }

    // MARK: Apoio

    private func rustc(_ arguments: [String], in dir: URL) async throws -> ProcessResult {
        try await ProcessRunner.run(
            toolchain.rustc,
            arguments: ["--edition", RustToolchain.edition, "--error-format=json", "--color", "never", "-C", "debuginfo=0"] + arguments,
            in: dir,
            environment: toolchain.environment,
            timeout: Self.compileTimeLimit,
            outputLimit: 1024 * 1024
        )
    }

    private func makeWorkDirectory() throws -> URL {
        let dir = LearnResources.temporary("rust/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func appError(_ message: String) -> Diagnostic { .appError(message) }
}

/// Lê o que o executável de testes do Rust (libtest) escreve.
enum TestOutput {
    struct Failure {
        var message: String?
        var left: String?
        var right: String?
        var location: SourceLocation?
        var output: String
    }

    /// O trecho entre `---- testes::nome stdout ----` e o resumo final.
    static func section(_ stdout: String, test: String) -> String? {
        guard let start = stdout.range(of: "---- \(test) stdout ----\n") else { return nil }
        let rest = stdout[start.upperBound...]
        let end = rest.range(of: "\n\nfailures:\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// O que o teste imprimiu antes de terminar, se ele chegou a imprimir.
    static func captured(_ stdout: String, test: String) -> String? {
        // Com `--nocapture`, a primeira linha impressa vem logo depois de `test nome ... `.
        let start = stdout.range(of: "test \(test)").flatMap { stdout.range(of: " ... ", range: $0.upperBound..<stdout.endIndex) }
        let text = stdout[(start?.upperBound ?? stdout.startIndex)...].trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    static func failure(stdout: String, stderr: String, test: String, status: Int32, language: AppLanguage = .en) -> Failure {
        guard let section = section(stdout, test: test) else {
            // O processo morreu antes do resumo: estouro de pilha, abort, sinal.
            let message = stderr.contains("has overflowed its stack")
                ? language.t("Stack overflow: probably a recursion without a base case.",
                             "Estouro de pilha: provavelmente uma recursão sem caso base.")
                : language.t("The test ended abnormally (code \(status)).", "O teste terminou de forma anormal (código \(status)).")
                    + (crash(status).map { " " + $0(language) } ?? "") + (stderr.isEmpty ? "" : "\n" + stderr.trimmingCharacters(in: .whitespacesAndNewlines))
            return Failure(message: message, output: "")
        }
        guard let panic = panic(in: section) else {
            return Failure(message: section.trimmingCharacters(in: .whitespacesAndNewlines), output: "")
        }
        // O que vem antes da linha do panic é o que o código imprimiu.
        let printed = section.components(separatedBy: "\nthread '").first.map { String($0) } ?? ""
        let output = section.hasPrefix("thread '") ? "" : printed.trimmingCharacters(in: .newlines)

        var message: [String] = []
        var failure = Failure(location: panic.location, output: output)
        for line in panic.message.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("  left: ") {
                failure.left = String(line.dropFirst("  left: ".count))
            } else if line.hasPrefix(" right: ") {
                failure.right = String(line.dropFirst(" right: ".count))
            } else {
                message.append(String(line))
            }
        }
        failure.message = message.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return failure
    }

    /// O que quer dizer um código de saída que é 128 mais o número do sinal que matou o processo.
    private static func crash(_ status: Int32) -> ((AppLanguage) -> String)? {
        switch status - 128 {
        case SIGSEGV, SIGBUS:
            { $0.t("That is a segmentation fault: the program touched memory that is not its own. In Rust, the cause is almost always in an `unsafe` block, such as an index past the end or a pointer that is no longer valid.",
                   "Isso é uma falha de segmentação: o programa mexeu numa memória que não é dele. Em Rust, a causa quase sempre está num bloco `unsafe`, como um índice fora do limite ou um ponteiro que já não vale.") }
        case SIGABRT:
            { $0.t("The program aborted itself: a panic while another one was unwinding, a call to `abort`, or heap memory damaged by an `unsafe` block.",
                   "O programa se abortou: um pânico no meio de outro, uma chamada a `abort`, ou memória do heap estragada por um bloco `unsafe`.") }
        case SIGTRAP, SIGILL:
            { $0.t("The program stopped at a check for undefined behavior, which only an `unsafe` block can cause.",
                   "O programa parou numa verificação de comportamento indefinido, que só um bloco `unsafe` pode causar.") }
        default: nil
        }
    }

    /// `thread 'x' (123) panicked at arquivo.rs:6:5:` seguido da mensagem, até a nota do
    /// `RUST_BACKTRACE`.
    static func panic(in text: String) -> RunOutcome.Panic? {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let i = lines.firstIndex(where: { $0.hasPrefix("thread '") && $0.contains("panicked at") }) else { return nil }
        let header = lines[i]
        var location: SourceLocation?
        if let match = header.firstMatch(of: /panicked at (.+?):(\d+):(\d+):?$/) {
            location = SourceLocation(file: String(match.output.1), line: Int(match.output.2) ?? 0, column: Int(match.output.3) ?? 0)
        }
        var body: [String] = []
        for line in lines[(i + 1)...] {
            if line.hasPrefix("note: run with `RUST_BACKTRACE") { break }
            body.append(line)
        }
        let message = body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return RunOutcome.Panic(message: message, location: location)
    }
}
