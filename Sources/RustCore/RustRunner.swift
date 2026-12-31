import Foundation
import CodeCore
import LearnCore

/// Compiles and runs Rust with the machine's `rustc`. Each run uses its own temporary folder,
/// deleted at the end.
public actor RustRunner: CodeRunner {
    public let toolchain: RustToolchain

    /// Time limit for each test and each program. An endless loop is interrupted here.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)
    static let compileTimeLimit: Duration = .seconds(60)
    public nonisolated var testTimeLimit: Duration { Self.testTimeLimit }
    public nonisolated var runTimeLimit: Duration { Self.runTimeLimit }
    /// The language of the app's own messages (temporary folder, time limit); rustc's are its own.
    public let language: AppLanguage

    public init(toolchain: RustToolchain, language: AppLanguage = .en) {
        self.toolchain = toolchain
        self.language = language
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    // MARK: Exercises

    /// Compiles the learner's file with the test module and runs each test in its own process, so
    /// an endless loop in one test doesn't take the others with it.
    public func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome {
        let violations = RustLanguage().violations(of: exercise, in: code)
        if !violations.isEmpty { return .rejected(violations) }
        let dir: URL
        do { dir = try makeWorkDirectory() } catch { return .failed(t("Could not create the temporary folder: ", "Não deu para criar a pasta temporária: ") + error.localizedDescription) }
        defer { try? FileManager.default.removeItem(at: dir) }

        // The test module goes in on a line at the end: the learner's lines keep the same numbers,
        // and an error in the tests points to `tests.rs`. The line has no quotes, which would close
        // a text the learner left open and create errors that aren't theirs.
        let module = RustLanguage.testModule
        let source = code + (code.hasSuffix("\n") ? "" : "\n")
            + "#[cfg(test)] mod \(module);\n"
        let binary = dir.appendingPathComponent("tests-bin")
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
        // The test module line isn't the learner's: an error on it goes back to the end of their code.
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
        var results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.tests.enumerated() {
                let wrongVersion = exercise.testCode(of: test).flatMap(TestOutput.wrongVersion)
                group.addTask { await Self.runTest(binary, index: i, test: test, wrongVersion: wrongVersion, module: module, in: dir, language: language) }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        results = await callersOfLibraryPanics(results, exercise: exercise, module: module, in: dir)
        var warnings = diagnostics.filter { $0.level == .warning }
        if results.allSatisfy(\.passed), let missing = Self.missingSafety(exercise, in: code, id: (warnings.map(\.id).max() ?? -1) + 1, language: language) {
            warnings.append(missing)
        }
        return RustLanguage().requiring(exercise, in: code, .ran(results, warnings: warnings))
    }

    /// A panic inside the standard library carries its file, not the learner's line. Only then is
    /// it worth compiling again, with line numbers, and searching the backtrace for the call that
    /// left their file.
    private func callersOfLibraryPanics(_ results: [TestResult], exercise: Exercise, module: String, in dir: URL) async -> [TestResult] {
        guard results.contains(where: { $0.location.map(TestOutput.isLibrary) == true }) else { return results }
        let binary = dir.appendingPathComponent("tests-with-lines")
        let compile = try? await rustc(["--test", exercise.fileName, "-C", "debuginfo=line-tables-only", "-o", binary.path], in: dir)
        var out = results
        for (i, result) in results.enumerated() {
            guard let library = result.location, TestOutput.isLibrary(library) else { continue }
            var caller: SourceLocation?
            if compile?.status == 0 {
                let traced = try? await ProcessRunner.run(binary, arguments: ["--exact", "\(module)::\(result.test.function ?? "")", "--test-threads", "1"],
                                                          in: dir, environment: ["RUST_BACKTRACE": "1"], timeout: Self.testTimeLimit, outputLimit: 256 * 1024)
                caller = traced.flatMap { TestOutput.caller(in: $0.stdout, file: exercise.fileName) }
            }
            out[i] = result.calledFrom(caller, library: library, language: language)
        }
        return out
    }

    /// The statement asks for the `// SAFETY:` comment, which no test sees. Its absence is a
    /// warning, not a rejection: the code is right, and whoever had already passed still passes.
    static func missingSafety(_ exercise: Exercise, in code: String, id: Int, language: AppLanguage) -> Diagnostic? {
        guard exercise.options["safetyComment"] == .bool(true) else { return nil }
        let text = code as NSString
        let comments = RustLanguage().highlight(code).filter { $0.kind == .comment }.map { text.substring(with: $0.range) }.joined(separator: "\n")
        guard comments.firstMatch(of: /(?i)\b(?:safety|segurança)\b[^\p{L}]*\p{L}/) == nil else { return nil }
        let lines = RustLanguage().withoutCommentsAndStrings(code).components(separatedBy: "\n")
        return Diagnostic(id: id, level: .warning, source: .checker,
                          message: language.t("The `// SAFETY:` comment the instructions ask for is missing. The code is right and passes; write above the `unsafe` why the pointer is valid, because that is what whoever reviews the block will check.",
                                              "Falta o comentário `// SAFETY:` que o enunciado pede. O código está certo e passa; escreva em cima do `unsafe` por que o ponteiro é válido, porque é isso que vai conferir quem revisar o bloco.")
                            .replacingOccurrences(of: "`", with: ""),
                          file: exercise.fileName, line: lines.firstIndex { $0.contains(/\bunsafe\b/) }.map { $0 + 1 })
    }

    static func runTest(_ binary: URL, index: Int, test: TestCase, wrongVersion: String? = nil, module: String, in dir: URL, language: AppLanguage) async -> TestResult {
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
            // libtest holds what `println!` writes, and here a loop that only prints looks like one
            // that just doesn't finish. Another run, with output uncaptured, shows which of the two
            // it is.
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
                                         wrongVersion: wrongVersion, language: language)
        return TestResult(index: index, test: test, outcome: .failed, message: failure.message, obtained: failure.left,
                          expected: failure.right, location: failure.location, output: failure.output)
    }

    // MARK: Programs

    /// Compiles and runs a program or a suite marked with `// rustc --test`. It's the file name
    /// that appears in the compiler messages.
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

    /// Compiles and runs the Playground project (one or more files, with `rustc` or `Cargo`, in
    /// Debug or Release, with optional standard input).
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
            try write(workspace, to: dir)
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
            // With `#![crate_type = "lib"]`, rustc compiles and writes a library, which isn't a program.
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

            // `cargo test --no-run` can produce executables for `lib.rs` and `main.rs`; we run all of them.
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
        /// The code can't be read: the errors are rustc's, with the line, as in Run.
        case unreadable(RunOutcome)
        case failed(String)
    }

    /// Formats the open file with the `rustfmt` installed next to `rustc`.
    public func format(_ workspace: PlaygroundWorkspace) async -> FormatOutcome {
        guard let rustfmt = toolchain.rustfmt else {
            return .failed(t("rustfmt was not found next to rustc.", "O rustfmt não foi encontrado ao lado do rustc."))
        }
        do {
            let result = try await ProcessRunner.run(
                rustfmt,
                arguments: ["--edition", RustToolchain.edition, "--emit", "stdout"],
                environment: toolchain.environment,
                stdin: workspace.activeCode,
                timeout: .seconds(10),
                outputLimit: 1024 * 1024
            )
            guard result.succeeded else {
                if let unread = await unreadable(workspace) { return .unreadable(unread) }
                let err = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                return .failed(err.isEmpty ? t("rustfmt could not format this code.", "O rustfmt não conseguiu formatar este código.") : err)
            }
            return .formatted(result.stdout)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// What rustc says about the file rustfmt couldn't read. The open file is compiled on its own:
    /// the error is its own, even if another one doesn't compile either.
    private func unreadable(_ workspace: PlaygroundWorkspace) async -> RunOutcome? {
        let clock = ContinuousClock()
        let start = clock.now
        guard let dir = try? makeWorkDirectory() else { return nil }
        defer { try? FileManager.default.removeItem(at: dir) }
        do {
            try write(workspace, to: dir)
            let compile = try await rustc(["--crate-type", "lib", "--emit", "metadata", workspace.activeFile, "-o", dir.appendingPathComponent("lido").path], in: dir)
            let errors = Diagnostic.parseRustc(compile.stderr).filter { $0.level == .error }
            return errors.isEmpty ? nil : RunOutcome(diagnostics: errors, process: nil, compileTime: clock.now - start, panic: nil)
        } catch {
            return nil
        }
    }

    /// Runs `cargo clippy` on the Playground project and returns the diagnostics and idiom
    /// warnings. Clippy only reads the code: `process` is always nil, and errors with `lint` are
    /// its rules, not the compiler's.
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

    // MARK: Support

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

    private func write(_ workspace: PlaygroundWorkspace, to dir: URL) throws {
        for file in workspace.files where file.name != "Cargo.toml" {
            let safeName = URL(fileURLWithPath: file.name).lastPathComponent
            guard !safeName.isEmpty, safeName != ".", safeName != ".." else { continue }
            try file.content.write(to: dir.appendingPathComponent(safeName), atomically: true, encoding: .utf8)
        }
    }

    private func makeWorkDirectory() throws -> URL {
        let dir = LearnResources.temporary("rust/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func appError(_ message: String) -> Diagnostic { .appError(message) }
}

/// Reads what the Rust test executable (libtest) writes.
enum TestOutput {
    struct Failure {
        var message: String?
        var left: String?
        var right: String?
        var location: SourceLocation?
        var output: String
    }

    /// What is wrong with the version a `#[should_panic]` hands the learner, from the test's `//
    /// Versão errada:` (`// Wrong version:`) comment.
    static func wrongVersion(_ test: TestCode) -> String? {
        test.lines.lazy.compactMap { $0.firstMatch(of: /\/\/ (?:Versão errada|Wrong version): (.+)$/) }.first.map { String($0.output.1) }
    }

    /// `library/core/src/iter/traits/accum.rs`: a standard library file, already without the rustc
    /// build folder.
    static func isLibrary(_ location: SourceLocation) -> Bool { location.file.hasPrefix("library/") }

    /// The call closest to the panic that is in file `file`, in a test's backtrace.
    static func caller(in stdout: String, file: String) -> SourceLocation? {
        for line in stdout.split(separator: "\n") {
            guard let match = line.firstMatch(of: /^\s+at (?:\.\/)?(.+?):(\d+):(\d+)$/), match.output.1 == file else { continue }
            return SourceLocation(file: file, line: Int(match.output.2) ?? 0, column: Int(match.output.3))
        }
        return nil
    }

    /// The section between `---- tests::nome stdout ----` and the final summary.
    static func section(_ stdout: String, test: String) -> String? {
        guard let start = stdout.range(of: "---- \(test) stdout ----\n") else { return nil }
        let rest = stdout[start.upperBound...]
        let end = rest.range(of: "\n\nfailures:\n")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// What the test printed before finishing, if it got to print anything.
    static func captured(_ stdout: String, test: String) -> String? {
        // With `--nocapture`, the first printed line comes right after `test nome ... `.
        let start = stdout.range(of: "test \(test)").flatMap { stdout.range(of: " ... ", range: $0.upperBound..<stdout.endIndex) }
        let text = stdout[(start?.upperBound ?? stdout.startIndex)...].trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    static func failure(stdout: String, stderr: String, test: String, status: Int32, wrongVersion: String? = nil,
                        language: AppLanguage = .en) -> Failure {
        guard let section = section(stdout, test: test) else {
            // The process died before the summary: stack overflow, abort, signal.
            let message = stderr.contains("has overflowed its stack")
                ? language.t("Stack overflow: probably a recursion without a base case.",
                             "Estouro de pilha: provavelmente uma recursão sem caso base.")
                : language.t("The test ended abnormally (code \(status)).", "O teste terminou de forma anormal (código \(status)).")
                    + (crash(status).map { " " + $0(language) } ?? "") + (stderr.isEmpty ? "" : "\n" + stderr.trimmingCharacters(in: .whitespacesAndNewlines))
            return Failure(message: message, output: "")
        }
        guard let panic = panic(in: section) else {
            // A `#[should_panic]` gets a wrong version and fails when none of the learner's
            // assertions catches it.
            if section.contains("test did not panic as expected") {
                let version = wrongVersion.map { language.t("this wrong version: \($0)", "esta versão errada: \($0)") }
                    ?? language.t("the wrong version below.", "a versão errada abaixo.")
                return Failure(message: language.t(
                    "Your assertions approved \(version) None of them failed with it. What is missing is an input for which this version and the right one give different answers.",
                    "As suas asserções aprovaram \(version) Nenhuma delas falhou com ela. Falta uma entrada em que esta versão e a certa dão respostas diferentes."), output: "")
            }
            return Failure(message: section.trimmingCharacters(in: .whitespacesAndNewlines), output: "")
        }
        // Whatever comes before the panic line is what the code printed.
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

    /// What an exit code of 128 plus the number of the signal that killed the process means.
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

    /// `thread 'x' (123) panicked at arquivo.rs:6:5:` followed by the message, up to the
    /// `RUST_BACKTRACE` note.
    static func panic(in text: String) -> RunOutcome.Panic? {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let i = lines.firstIndex(where: { $0.hasPrefix("thread '") && $0.contains("panicked at") }) else { return nil }
        let header = lines[i]
        var location: SourceLocation?
        if let match = header.firstMatch(of: /panicked at (.+?):(\d+):(\d+):?$/) {
            location = SourceLocation(file: Diagnostic.withoutBuildPath(String(match.output.1)), line: Int(match.output.2) ?? 0, column: Int(match.output.3) ?? 0)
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

private extension TestResult {
    /// The same result, pointing at the call in the learner's file, if it was found, and saying
    /// that the panic came from inside the standard library.
    func calledFrom(_ caller: SourceLocation?, library: SourceLocation, language: AppLanguage) -> TestResult {
        let file = library.file.dropFirst("library/".count)
        let origin = caller == nil
            ? language.t("The panic came from inside the standard library (\(file)), in something your code called.",
                         "O pânico veio de dentro da biblioteca padrão (\(file)), de algo que o seu código chamou.")
            : language.t("The panic came from inside the standard library (\(file)), called by this line of yours.",
                         "O pânico veio de dentro da biblioteca padrão (\(file)), chamada por esta linha sua.")
        return TestResult(index: index, test: test, outcome: outcome, message: [message ?? "", origin].filter { !$0.isEmpty }.joined(separator: "\n"),
                          comparisons: comparisons, location: caller, panicked: panicked, fatal: fatal, output: output)
    }
}
