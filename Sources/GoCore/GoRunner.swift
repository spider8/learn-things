import Foundation
import CodeCore
import LearnCore

/// Um ponto do código: arquivo, linha e, quando se sabe, coluna.
public struct SourceLocation: Sendable, Hashable {
    public let file: String
    public let line: Int
    public let column: Int?
}

/// O resultado de um `func TestX`.
public struct TestResult: Sendable, Hashable {
    public enum Outcome: Sendable, Hashable {
        case passed, failed, timedOut
    }

    public let index: Int
    public let test: TestCase
    public let outcome: Outcome
    /// O que o teste disse ao falhar (`t.Errorf`), ou a mensagem do pânico.
    public let message: String?
    /// Num `confira(t, …, obtido, esperado)` (`check(t, …, got, want)` no inglês), os dois lados,
    /// como o Go os escreve com `%#v`.
    public let obtained: String?
    public let expected: String?
    /// A linha do arquivo do aluno onde o pânico aconteceu, ou a linha do teste que reclamou.
    public let location: SourceLocation?
    /// Foi um pânico (ou um erro fatal do runtime), e não uma reclamação do teste.
    public let panicked: Bool
    /// O que o código imprimiu durante o teste.
    public let output: String

    public var passed: Bool { outcome == .passed }
}

public enum SuiteOutcome: Sendable {
    case ran([TestResult])
    /// Não compilou, ou o `go vet` que o `go test` roda antes recusou.
    case compileFailed([Diagnostic])
    /// O código usa o que o exercício proíbe; nem chega ao compilador.
    case rejected([Exercise.Violation])
    /// O app não conseguiu rodar (sem Go, disco cheio): não é culpa do código do aluno.
    case failed(String)
}

/// Um programa com `func main`, do Rascunho ou de um exemplo de capítulo.
public struct RunOutcome: Sendable {
    /// Os erros de compilação, ou os avisos do `go vet` de um programa que compilou.
    public let diagnostics: [Diagnostic]
    /// Nil quando não compilou.
    public let process: ProcessResult?
    public let compileTime: Duration
    /// O pânico (ou o erro fatal do runtime) que derrubou o programa, se foi isso.
    public let panic: Panic?

    public struct Panic: Sendable, Hashable {
        public let message: String
        public let location: SourceLocation?
        /// `fatal error:` em vez de `panic:`: um deadlock, por exemplo, que nem `recover` pega.
        public let fatal: Bool
    }

    public var compiled: Bool { process != nil }
    public var errors: [Diagnostic] { diagnostics.filter { $0.level == .error } }
    public var warnings: [Diagnostic] { diagnostics.filter { $0.level == .warning } }
}

/// Compila e roda Go com o `go` da máquina. Cada rodada usa uma pasta temporária própria,
/// apagada no fim; o cache de compilação do Go é o de sempre, então a segunda vez é rápida.
public actor GoRunner {
    public let toolchain: Toolchain

    /// Prazo de cada teste e de cada programa. Um laço sem fim é interrompido aqui.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)
    static let compileTimeLimit: Duration = .seconds(90)
    /// O nome do módulo de tudo o que o app compila.
    static let module = "exercicio"
    /// O idioma das mensagens do próprio app e da função de comparação dos testes; as do Go são
    /// as dele.
    public let language: AppLanguage

    public init(toolchain: Toolchain, language: AppLanguage = .en) {
        self.toolchain = toolchain
        self.language = language
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    // MARK: Exercícios

    /// Compila o arquivo do aluno com os testes (o `go test -c` passa também pelo `go vet`) e
    /// roda cada teste num processo próprio, para um laço sem fim num teste não levar os
    /// outros junto.
    public func test(_ exercise: Exercise, code: String) async -> SuiteOutcome {
        let violations = exercise.violations(in: code)
        if !violations.isEmpty { return .rejected(violations) }
        let dir: URL
        do { dir = try makeWorkDirectory() } catch { return .failed(t("Could not create the temporary folder: ", "Não deu para criar a pasta temporária: ") + error.localizedDescription) }
        defer { try? FileManager.default.removeItem(at: dir) }

        let binary = dir.appendingPathComponent("testes.bin")
        let sources = [exercise.fileName: code, exercise.testFileName: exercise.tests]
        do {
            try writeModule(in: dir)
            for (name, text) in sources {
                try text.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8)
            }
            try Self.helper(language).write(to: dir.appendingPathComponent(Self.helperFile(language)), atomically: true, encoding: .utf8)
        } catch {
            return .failed(t("Could not save the code: ", "Não deu para gravar o código: ") + error.localizedDescription)
        }

        let compile: ProcessResult
        do {
            var arguments = ["test", "-c", "-o", binary.path]
            // Sem clang, os testes rodam sem o detector: os de corrida são escritos para falhar
            // quase sempre mesmo assim, com milhares de goroutines disputando o mesmo dado.
            let race = exercise.race && Toolchain.raceAvailable
            if race { arguments.append("-race") }
            compile = try await go(arguments + ["."], in: dir, race: race)
        } catch {
            return .failed(t("Could not open go at \(toolchain.go.path): ", "Não deu para abrir o go em \(toolchain.go.path): ") + error.localizedDescription)
        }
        if compile.timedOut {
            let limit = Self.compileTimeLimit.seconds
            return .failed(t("go took longer than \(limit) s to compile and was stopped.", "O go passou de \(limit) s compilando e foi interrompido."))
        }
        guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
            let diagnostics = Diagnostic.parse(compile.stderr + "\n" + compile.stdout, sources: sources)
            return diagnostics.isEmpty ? .failed(t("go failed without saying why.", "O go falhou sem dizer por quê.")) : .compileFailed(diagnostics)
        }

        let file = exercise.fileName
        let language = language
        let results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.testCases.enumerated() {
                group.addTask { await Self.runTest(binary, index: i, test: test, studentFile: file, in: dir, language: language) }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        return .ran(results)
    }

    static func runTest(_ binary: URL, index: Int, test: TestCase, studentFile: String, in dir: URL,
                        language: AppLanguage) async -> TestResult {
        let result = try? await ProcessRunner.run(binary, arguments: ["-test.v", "-test.run", "^\(test.function)$"],
                                                  in: dir, environment: ["GOTRACEBACK": "single"], timeout: testTimeLimit,
                                                  outputLimit: 64 * 1024)
        guard let result else {
            return TestResult(index: index, test: test, outcome: .failed, message: language.t("The test did not start.", "O teste não abriu."), obtained: nil,
                              expected: nil, location: nil, panicked: false, output: "")
        }
        let report = TestOutput.read(stdout: result.stdout, stderr: result.stderr, test: test.function, studentFile: studentFile,
                                     language: language)
        if result.timedOut {
            return TestResult(index: index, test: test, outcome: .timedOut, message: nil, obtained: nil, expected: nil,
                              location: nil, panicked: false, output: report.output)
        }
        if result.status == 0, report.passed {
            return TestResult(index: index, test: test, outcome: .passed, message: nil, obtained: nil, expected: nil,
                              location: nil, panicked: false, output: report.output)
        }
        var message = report.message
        if message == nil {
            message = report.failed
                ? language.t("The test failed without saying why.", "O teste falhou sem dizer por quê.")
                : language.t("The program ended in the middle of the test (code \(result.status)). An os.Exit in your code ends the tests too.",
                             "O programa terminou no meio do teste (código \(result.status)). Um os.Exit no seu código encerra os testes também.")
        }
        return TestResult(index: index, test: test, outcome: .failed, message: message, obtained: report.obtained,
                          expected: report.expected, location: report.location, panicked: report.panicked,
                          output: report.output)
    }

    // MARK: Programas

    /// Compila um programa com `func main` e roda; em paralelo, passa o `go vet`, cujas queixas
    /// voltam como avisos. O arquivo se chama `fileName`, e é esse o nome que aparece nas
    /// mensagens.
    public func run(_ code: String, fileName: String = "main.go") async -> RunOutcome {
        let clock = ContinuousClock()
        let start = clock.now
        guard let dir = try? makeWorkDirectory() else {
            return RunOutcome(diagnostics: [Self.appError(t("Could not create the temporary folder.", "Não deu para criar a pasta temporária."))], process: nil,
                              compileTime: .zero, panic: nil)
        }
        defer { try? FileManager.default.removeItem(at: dir) }
        let binary = dir.appendingPathComponent("programa")
        let sources = [fileName: code]
        do {
            try writeModule(in: dir)
            try code.write(to: dir.appendingPathComponent(fileName), atomically: true, encoding: .utf8)
            let compile = try await go(["build", "-o", binary.path, "."], in: dir)
            let compileTime = clock.now - start
            guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
                var diagnostics = Diagnostic.parse(compile.stderr + "\n" + compile.stdout, sources: sources)
                if diagnostics.isEmpty {
                    diagnostics = [Self.appError(compile.timedOut
                        ? t("go ran out of time compiling.", "O go passou do prazo compilando.")
                        : t("go failed without saying why.", "O go falhou sem dizer por quê."))]
                }
                return RunOutcome(diagnostics: diagnostics, process: nil, compileTime: compileTime, panic: nil)
            }
            async let vet = try? go(["vet", "."], in: dir)
            let process = try await ProcessRunner.run(binary, in: dir, environment: ["GOTRACEBACK": "single"],
                                                      timeout: Self.runTimeLimit, outputLimit: 128 * 1024)
            let warnings = await vet.map { Diagnostic.parse($0.stderr, sources: sources, vetIsWarning: true) } ?? []
            return RunOutcome(diagnostics: warnings.filter { $0.file != nil }, process: process, compileTime: compileTime,
                              panic: TestOutput.panic(in: process.stderr, file: fileName))
        } catch {
            return RunOutcome(diagnostics: [Self.appError(t("Could not run go: ", "Não deu para rodar o go: ") + error.localizedDescription)],
                              process: nil, compileTime: clock.now - start, panic: nil)
        }
    }

    // MARK: Apoio

    /// `confira(t, "Dobro(2)", Dobro(2), 4)`, ou `check(t, "Double(2)", Double(2), 4)` no inglês:
    /// compara com `reflect.DeepEqual` e, se diferem, escreve as linhas `obtido:` e `esperado:`
    /// (`got:` e `want:`) que o app lê. Os `%#v` mostram as aspas de um texto e o tipo de um
    /// slice; o prefixo `main.` dos tipos do aluno sai.
    static func helper(_ language: AppLanguage) -> String {
        let (check, what, got, want, show) = language == .en
            ? ("check", "what", "got", "want", "show")
            : ("confira", "oQue", "obtido", "esperado", "mostra")
        return """
        package main

        import (
        \t"fmt"
        \t"reflect"
        \t"strings"
        \t"testing"
        )

        func \(check)[T any](t *testing.T, \(what) string, \(got), \(want) T) {
        \tt.Helper()
        \tif !reflect.DeepEqual(\(got), \(want)) {
        \t\tt.Errorf("%s\\n\(got): %s\\n\(want): %s", \(what), \(show)(\(got)), \(show)(\(want)))
        \t}
        }

        func \(show)(v any) string {
        \treturn strings.ReplaceAll(fmt.Sprintf("%#v", v), "main.", "")
        }

        """
    }

    static func helperFile(_ language: AppLanguage) -> String {
        language.t("helper_test.go", "apoio_test.go")
    }

    private func writeModule(in dir: URL) throws {
        try "module \(Self.module)\n\ngo \(Toolchain.languageVersion)\n"
            .write(to: dir.appendingPathComponent("go.mod"), atomically: true, encoding: .utf8)
    }

    private func go(_ arguments: [String], in dir: URL, race: Bool = false) async throws -> ProcessResult {
        try await ProcessRunner.run(
            toolchain.go,
            arguments: arguments,
            in: dir,
            environment: toolchain.environment(race: race),
            timeout: Self.compileTimeLimit,
            outputLimit: 1024 * 1024
        )
    }

    private func makeWorkDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LearnGo", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func appError(_ message: String) -> Diagnostic {
        Diagnostic(id: 0, level: .error, source: .compiler, message: message, file: nil, line: nil, column: nil,
                   rendered: message)
    }
}

extension Duration {
    var seconds: Int { Int(components.seconds) }
}

/// Lê o que um executável de testes do Go escreve com `-test.v`.
enum TestOutput {
    struct Report {
        var passed = false
        var failed = false
        var message: String?
        var obtained: String?
        var expected: String?
        var location: SourceLocation?
        var panicked = false
        var output = ""
    }

    static func read(stdout: String, stderr: String, test: String, studentFile: String, language: AppLanguage) -> Report {
        var report = Report()
        var printed: [String] = []
        var entries: [(file: String, line: Int, lines: [String])] = []
        var inPanic = false
        for line in stdout.components(separatedBy: "\n") {
            if inPanic { continue }
            if line.hasPrefix("=== RUN") || line.hasPrefix("=== PAUSE") || line.hasPrefix("=== CONT") || line == "PASS" || line == "FAIL" { continue }
            if line.hasPrefix("--- PASS: \(test) ") { report.passed = true; continue }
            if line.hasPrefix("--- FAIL: \(test) ") { report.failed = true; continue }
            if line.hasPrefix("panic: ") || line.hasPrefix("fatal error: ") { inPanic = true; continue }
            if let m = line.firstMatch(of: /^ {4}([^\s:]+\.go):(\d+): ?(.*)$/) {
                entries.append((String(m.output.1), Int(m.output.2) ?? 0, [String(m.output.3)]))
                continue
            }
            if line.hasPrefix("        "), !entries.isEmpty {
                entries[entries.count - 1].lines.append(String(line.dropFirst(8)))
                continue
            }
            printed.append(line)
        }
        report.output = printed.joined(separator: "\n").trimmingCharacters(in: .newlines)

        // Corrida de dados (com -race): o relatório vai para a saída de erro.
        let all = stdout + "\n" + stderr
        if all.contains("WARNING: DATA RACE") {
            report.failed = true
            report.panicked = true
            report.message = language.t("Data race: two goroutines touched the same variable at the same time, and at least one was writing.",
                                        "Corrida de dados: duas goroutines mexeram na mesma variável ao mesmo tempo, e pelo menos uma escrevia.")
            report.location = frames(in: all, file: studentFile).first
            return report
        }
        if let panic = panic(in: all, file: studentFile) {
            report.failed = true
            report.panicked = true
            report.message = panic.message
            report.location = panic.location
            return report
        }

        var messages: [String] = []
        for entry in entries {
            var rest: [String] = []
            for line in entry.lines {
                let (got, want) = language == .en ? ("got: ", "want: ") : ("obtido: ", "esperado: ")
                if line.hasPrefix(got) {
                    if report.obtained == nil { report.obtained = String(line.dropFirst(got.count)) }
                } else if line.hasPrefix(want) {
                    if report.expected == nil { report.expected = String(line.dropFirst(want.count)) }
                } else {
                    rest.append(line)
                }
            }
            if report.location == nil { report.location = SourceLocation(file: entry.file, line: entry.line, column: nil) }
            let text = rest.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { messages.append(text) }
        }
        if !messages.isEmpty { report.message = messages.joined(separator: "\n") }
        return report
    }

    /// `panic: …` ou `fatal error: …`, com a primeira linha do arquivo indicado na pilha.
    static func panic(in text: String, file: String) -> RunOutcome.Panic? {
        let lines = text.components(separatedBy: "\n")
        guard let i = lines.firstIndex(where: { $0.hasPrefix("panic: ") || $0.hasPrefix("fatal error: ") }) else { return nil }
        let fatal = lines[i].hasPrefix("fatal error: ")
        var body = [String(lines[i].dropFirst(fatal ? "fatal error: ".count : "panic: ".count))]
        for line in lines[(i + 1)...] {
            if line.isEmpty || line.hasPrefix("goroutine ") || line.hasPrefix("[signal") { break }
            body.append(line)
        }
        let message = body.joined(separator: "\n")
            .replacingOccurrences(of: " [recovered, repanicked]", with: "")
            .replacingOccurrences(of: " [recovered]", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let stack = lines[(i + 1)...].joined(separator: "\n")
        return RunOutcome.Panic(message: message, location: frames(in: stack, file: file).first, fatal: fatal)
    }

    /// As linhas da pilha que caem no arquivo, na ordem: `\t/caminho/dobro.go:7 +0x84`.
    static func frames(in text: String, file: String) -> [SourceLocation] {
        text.components(separatedBy: "\n").compactMap { line in
            guard let m = line.firstMatch(of: /^\s+(?:\S*\/)?([^\/\s]+\.go):(\d+)(?: \+0x[0-9a-f]+)?$/),
                  String(m.output.1) == file else { return nil }
            return SourceLocation(file: file, line: Int(m.output.2) ?? 0, column: nil)
        }
    }
}
