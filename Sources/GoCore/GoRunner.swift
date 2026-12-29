import Foundation
import CodeCore
import LearnCore

/// Compila e roda Go com o `go` da máquina. Cada rodada usa uma pasta temporária própria,
/// apagada no fim; o cache de compilação do Go é o de sempre, então a segunda vez é rápida.
public actor GoRunner: CodeRunner {
    public let toolchain: GoToolchain

    /// Prazo de cada teste e de cada programa. Um laço sem fim é interrompido aqui.
    public static let testTimeLimit: Duration = .seconds(3)
    public static let runTimeLimit: Duration = .seconds(5)
    static let compileTimeLimit: Duration = .seconds(90)
    public nonisolated var testTimeLimit: Duration { Self.testTimeLimit }
    public nonisolated var runTimeLimit: Duration { Self.runTimeLimit }
    /// O nome do módulo de tudo o que o app compila.
    static let module = "exercicio"
    /// O idioma das mensagens do próprio app e da função de comparação dos testes; as do Go são
    /// as dele.
    public let language: AppLanguage

    public init(toolchain: GoToolchain, language: AppLanguage = .en) {
        self.toolchain = toolchain
        self.language = language
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    // MARK: Exercícios

    /// Compila o arquivo do aluno com os testes (o `go test -c` passa também pelo `go vet`) e
    /// roda cada teste num processo próprio, para um laço sem fim num teste não levar os
    /// outros junto.
    public func test(_ exercise: Exercise, code: String, course: Course) async -> SuiteOutcome {
        let violations = GoLanguage().violations(of: exercise, in: code)
        if !violations.isEmpty { return .rejected(violations) }
        if let other = Self.notMain(code, fileName: exercise.fileName) { return .compileFailed([other]) }
        let dir: URL
        do { dir = try makeWorkDirectory() } catch { return .failed(t("Could not create the temporary folder: ", "Não deu para criar a pasta temporária: ") + error.localizedDescription) }
        defer { try? FileManager.default.removeItem(at: dir) }

        let binary = dir.appendingPathComponent("testes.bin")
        let sources = [exercise.fileName: code, GoLanguage.testFileName(exercise): exercise.testSource]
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
            if exercise.options["race"]?.bool == true { arguments.append("-race") }
            compile = try await go(arguments + ["."], in: dir)
        } catch {
            return .failed(t("Could not open go at \(toolchain.go.path): ", "Não deu para abrir o go em \(toolchain.go.path): ") + error.localizedDescription)
        }
        if compile.timedOut {
            let limit = Self.compileTimeLimit.seconds
            return .failed(t("go took longer than \(limit) s to compile and was stopped.", "O go passou de \(limit) s compilando e foi interrompido."))
        }
        guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
            let diagnostics = Diagnostic.ofExercise(Diagnostic.parseGo(compile.stderr + "\n" + compile.stdout, sources: sources),
                                                    testFiles: [GoLanguage.testFileName(exercise)])
            return diagnostics.isEmpty ? .failed(t("go failed without saying why.", "O go falhou sem dizer por quê.")) : .compileFailed(diagnostics)
        }

        // O `go test` só passa um pedaço do vet, sem o aviso de mutex copiado: aqui passa o inteiro.
        async let vet = try? go(["vet", "."], in: dir)
        let file = exercise.fileName
        let language = language
        let results = await withTaskGroup(of: TestResult.self) { group in
            for (i, test) in exercise.tests.enumerated() {
                group.addTask { await Self.runTest(binary, index: i, test: test, studentFile: file, source: code, in: dir, language: language) }
            }
            var all: [TestResult] = []
            for await result in group { all.append(result) }
            return all.sorted { $0.index < $1.index }
        }
        let warnings = await vet.map { Diagnostic.parseGo($0.stderr, sources: sources, vetIsWarning: true) } ?? []
        return GoLanguage().requiring(exercise, in: code, .ran(results, warnings: warnings.filter { $0.file == file }))
    }

    static func runTest(_ binary: URL, index: Int, test: TestCase, studentFile: String, source: String, in dir: URL,
                        language: AppLanguage) async -> TestResult {
        let result = try? await ProcessRunner.run(binary, arguments: ["-test.v", "-test.run", "^\(test.function ?? "")$"],
                                                  in: dir, environment: ["GOTRACEBACK": "single"], timeout: testTimeLimit,
                                                  outputLimit: 64 * 1024)
        guard let result = result.map(TestOutput.withoutFloodedStack) else {
            return TestResult(index: index, test: test, outcome: .failed, message: language.t("The test did not start.", "O teste não abriu."), obtained: nil,
                              expected: nil, location: nil, panicked: false, output: "")
        }
        let report = TestOutput.read(stdout: result.stdout, stderr: result.stderr, test: test.function ?? "", studentFile: studentFile,
                                     source: source, language: language)
        if result.truncated {
            return TestResult(index: index, test: test, outcome: .printedTooMuch,
                              output: report.output.isEmpty ? result.stderr : report.output)
        }
        if result.timedOut {
            return TestResult(index: index, test: test, outcome: .timedOut, message: nil, obtained: nil, expected: nil,
                              location: nil, panicked: false, output: report.output)
        }
        if result.status == 0, report.passed {
            return TestResult(index: index, test: test, outcome: .passed, message: nil, obtained: nil, expected: nil,
                              location: nil, panicked: false, output: report.output)
        }
        var message = report.message
        if message == nil, report.comparisons.isEmpty {
            message = report.failed
                ? language.t("The test failed without saying why.", "O teste falhou sem dizer por quê.")
                : language.t("The program ended in the middle of the test (code \(result.status)). An os.Exit in your code ends the tests too.",
                             "O programa terminou no meio do teste (código \(result.status)). Um os.Exit no seu código encerra os testes também.")
        }
        return TestResult(index: index, test: test, outcome: .failed, message: message, obtained: report.obtained,
                          expected: report.expected, comparisons: report.comparisons, location: report.location, panicked: report.panicked,
                          fatal: report.fatal, output: report.output)
    }

    // MARK: Programas

    /// Compila um programa com `func main` e roda; em paralelo, passa o `go vet`, cujas queixas
    /// voltam como avisos. O arquivo se chama `fileName`, e é esse o nome que aparece nas
    /// mensagens.
    public func run(_ program: Program) async -> RunOutcome {
        await run(program.code, fileName: program.fileName, race: GoLanguage.usesRaceDetector(program.code))
    }

    public func run(example: CodeExample, course: Course) async -> RunOutcome {
        example.localize(await run(example.source, race: CodeExample.tags(example.info).contains("corrida"), shownLine: { line in
            example.shownLine.indices.contains(line - 1) ? example.shownLine[line - 1].map { $0 + 1 } : nil
        }))
    }

    public func reveal(_ exercise: Exercise, course: Course) async -> RunOutcome {
        await run(exercise.starter, fileName: exercise.fileName)
    }

    func run(_ code: String, fileName: String = "main.go", race: Bool = false, shownLine: (Int) -> Int? = { $0 }) async -> RunOutcome {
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
            let compile = try await go(["build", "-o", binary.path] + (race ? ["-race"] : []) + ["."], in: dir)
            let compileTime = clock.now - start
            guard compile.status == 0, FileManager.default.fileExists(atPath: binary.path) else {
                var diagnostics = Diagnostic.parseGo(compile.stderr + "\n" + compile.stdout, sources: sources)
                if diagnostics.isEmpty {
                    diagnostics = [Self.appError(compile.timedOut
                        ? t("go ran out of time compiling.", "O go passou do prazo compilando.")
                        : t("go failed without saying why.", "O go falhou sem dizer por quê."))]
                }
                return RunOutcome(diagnostics: diagnostics, process: nil, compileTime: compileTime, panic: nil)
            }
            // De outro pacote, o `go build` compila e grava um arquivo que não é um programa.
            if let other = Self.notMain(code, fileName: fileName) {
                return RunOutcome(diagnostics: [other], process: nil, compileTime: compileTime, panic: nil)
            }
            async let vet = try? go(["vet", "."], in: dir)
            var process = TestOutput.withoutFloodedStack(
                try await ProcessRunner.run(binary, in: dir, environment: ["GOTRACEBACK": "single"],
                                            timeout: Self.runTimeLimit, outputLimit: 128 * 1024))
            if race { process = TestOutput.withoutFolder(dir, process) }
            let warnings = await vet.map { Diagnostic.parseGo($0.stderr, sources: sources, vetIsWarning: true) } ?? []
            let finding = race ? DataRace(in: process.stderr, file: fileName, source: code)?.renumbered(shownLine) : nil
            return RunOutcome(diagnostics: warnings.filter { $0.file != nil }, process: process, compileTime: compileTime,
                              panic: TestOutput.panic(in: process.stderr, file: fileName, language: language),
                              finding: finding.map { race in
                                  RunOutcome.Finding(message: race.message(in: language),
                                                     location: race.culprit.map { SourceLocation(file: fileName, line: $0.line, column: nil) })
                              })
        } catch {
            return RunOutcome(diagnostics: [Self.appError(t("Could not run go: ", "Não deu para rodar o go: ") + error.localizedDescription)],
                              process: nil, compileTime: clock.now - start, panic: nil)
        }
    }

    // MARK: Apoio

    /// O arquivo é de outro pacote. A frase é a do `go run`, que o `go build` e o `go test` não dizem.
    static func notMain(_ code: String, fileName: String) -> Diagnostic? {
        let lines = GoLanguage().withoutCommentsAndStrings(code).components(separatedBy: "\n")
        guard let index = lines.firstIndex(where: { !$0.allSatisfy(\.isWhitespace) }),
              let match = lines[index].firstMatch(of: /^\s*package\s+([\p{L}_][\p{L}\p{N}_]*)/), match.output.1 != "main" else { return nil }
        let column = lines[index].prefix(upTo: match.output.1.startIndex).utf8.count + 1
        return Diagnostic(id: 0, level: .error, source: .compiler, message: "package \(match.output.1) is not a main package",
                          file: fileName, line: index + 1, column: column,
                          rendered: Diagnostic.snippet(code, line: index + 1, column: column, counting: .bytes) ?? "")
    }

    /// `confira(t, "Dobro(2)", Dobro(2), 4)`, ou `check(t, "Double(2)", Double(2), 4)` no inglês:
    /// compara com `reflect.DeepEqual` e, se diferem, escreve as linhas `obtido:` e `esperado:`
    /// (`got:` e `want:`) que o app lê. Os `%#v` mostram as aspas de um texto e o tipo de um
    /// slice; o prefixo `main.` dos tipos do aluno sai. Dois `error` saem pelo texto deles, a não ser
    /// que seja o mesmo: `&errors.errorString{s:"…"}` é o Go por dentro.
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
        \tif reflect.DeepEqual(\(got), \(want)) {
        \t\treturn
        \t}
        \tg, w := \(show)(\(got)), \(show)(\(want))
        \tif _, ok := any(&\(got)).(*error); ok {
        \t\ttext := func(v any) (s string) {
        \t\t\tdefer func() {
        \t\t\t\tif recover() != nil {
        \t\t\t\t\ts = \(show)(v)
        \t\t\t\t}
        \t\t\t}()
        \t\t\tif err, ok := v.(error); ok {
        \t\t\t\treturn fmt.Sprintf("%q", err.Error())
        \t\t\t}
        \t\t\treturn "nil"
        \t\t}
        \t\tif a, b := text(\(got)), text(\(want)); a != b {
        \t\t\tg, w = a, b
        \t\t}
        \t}
        \tt.Errorf("%s\\n\(got): %s\\n\(want): %s", \(what), g, w)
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
        try "module \(Self.module)\n\ngo \(GoToolchain.languageVersion)\n"
            .write(to: dir.appendingPathComponent("go.mod"), atomically: true, encoding: .utf8)
    }

    private func go(_ arguments: [String], in dir: URL) async throws -> ProcessResult {
        TestOutput.withoutFolder(dir, try await ProcessRunner.run(
            toolchain.go,
            arguments: arguments,
            in: dir,
            environment: toolchain.environment(),
            timeout: Self.compileTimeLimit,
            outputLimit: 1024 * 1024
        ))
    }

    private func makeWorkDirectory() throws -> URL {
        let dir = LearnResources.temporary("go/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func appError(_ message: String) -> Diagnostic { .appError(message) }
}

/// Lê o que um executável de testes do Go escreve com `-test.v`.
enum TestOutput {
    struct Report {
        var passed = false
        var failed = false
        var message: String?
        var obtained: String?
        var expected: String?
        var comparisons: [ValueComparison] = []
        var location: SourceLocation?
        var panicked = false
        var fatal = false
        var output = ""
    }

    static func read(stdout: String, stderr: String, test: String, studentFile: String, source: String, language: AppLanguage) -> Report {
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
        if let race = DataRace(in: all, file: studentFile, source: source) {
            report.failed = true
            report.message = race.message(in: language)
            report.location = race.culprit.map { SourceLocation(file: studentFile, line: $0.line, column: nil) }
            return report
        }
        if let panic = panic(in: all, file: studentFile, language: language) {
            report.failed = true
            report.panicked = true
            report.fatal = panic.fatal
            report.message = panic.message
            report.location = panic.location
            return report
        }

        var messages: [String] = []
        for entry in entries {
            var rest: [String] = []
            var obtained: String?
            var expected: String?
            for line in entry.lines {
                let (got, want) = language == .en ? ("got: ", "want: ") : ("obtido: ", "esperado: ")
                if line.hasPrefix(got) {
                    if obtained == nil { obtained = String(line.dropFirst(got.count)) }
                } else if line.hasPrefix(want) {
                    if expected == nil { expected = String(line.dropFirst(want.count)) }
                } else {
                    rest.append(line)
                }
            }
            if report.location == nil { report.location = SourceLocation(file: entry.file, line: entry.line, column: nil) }
            let text = rest.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            // Cada `t.Errorf` com os dois valores é uma comparação, e o texto dele diz de quê.
            if let obtained, let expected {
                report.comparisons.append(ValueComparison(text.isEmpty ? nil : text, obtained: obtained, expected: expected))
            } else {
                report.obtained = report.obtained ?? obtained
                report.expected = report.expected ?? expected
                if !text.isEmpty { messages.append(text) }
            }
        }
        if let first = report.comparisons.first { (report.obtained, report.expected) = (first.obtained, first.expected) }
        if !messages.isEmpty { report.message = messages.joined(separator: "\n") }
        return report
    }

    /// Num deadlock, o Go escreve a pilha de todas as goroutines, e mil delas passam do teto de
    /// saída. O programa já tinha acabado: o resultado volta como o de qualquer erro fatal, e não
    /// como o de um laço que imprime sem parar.
    static func withoutFloodedStack(_ result: ProcessResult) -> ProcessResult {
        guard result.truncated, let crash = result.stderr.firstMatch(of: /(?m)^(?:fatal error|panic): .*$/),
              result.stderr[crash.range.upperBound...].contains("\ngoroutine ") else { return result }
        // A última pilha foi cortada, e `saque.go:1` podia ser a linha 17.
        let end = result.stderr.range(of: "\n\ngoroutine ", options: .backwards)?.lowerBound ?? result.stderr.endIndex
        return ProcessResult(status: 2, stdout: result.stdout, stderr: String(result.stderr[..<end]),
                             timedOut: false, truncated: false, duration: result.duration)
    }

    /// `panic: …` ou `fatal error: …`, com a primeira linha do arquivo indicado na pilha.
    static func panic(in text: String, file: String, language: AppLanguage) -> RunOutcome.Panic? {
        let lines = text.components(separatedBy: "\n")
        guard let i = lines.firstIndex(where: { $0.hasPrefix("panic: ") || $0.hasPrefix("fatal error: ") }) else { return nil }
        let fatal = lines[i].hasPrefix("fatal error: ")
        var body = [String(lines[i].dropFirst(fatal ? "fatal error: ".count : "panic: ".count))]
        for line in lines[(i + 1)...] {
            if line.isEmpty || line.hasPrefix("goroutine ") || line.hasPrefix("[signal") { break }
            body.append(line)
        }
        var message = body.joined(separator: "\n")
            .replacingOccurrences(of: " [recovered, repanicked]", with: "")
            .replacingOccurrences(of: " [recovered]", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let stack = lines[(i + 1)...].joined(separator: "\n")
        var location = frames(in: stack, file: file).first
        if fatal, message.contains("asleep"), let calls = stuckLock(in: stack, file: file) {
            location = calls[0]
            message += "\n" + language.t("The Lock on line \(calls[0].line) never returns.", "O Lock da linha \(calls[0].line) nunca volta.")
            if calls.count > 1 {
                message += language.t(" It was called from line \(calls[1].line).", " Ele foi chamado pela linha \(calls[1].line).")
            }
        }
        return RunOutcome.Panic(message: message, location: location, fatal: fatal)
    }

    /// O `Lock` que travou o programa. Primeiro, o que está dentro de um método que outro método do
    /// aluno chamou: quase sempre é da goroutine que já tinha o mutex, e não de uma das que só esperam
    /// a vez. Sem ele, vale qualquer um, desde que nenhuma goroutine do aluno esteja parada por outro
    /// motivo, como um canal.
    private static func stuckLock(in stack: String, file: String) -> [SourceLocation]? {
        let stopped = stack.components(separatedBy: "\n\n").compactMap { goroutine -> (state: Substring, calls: [SourceLocation])? in
            let calls = frames(in: goroutine.components(separatedBy: "\ncreated by ")[0], file: file)
            let header = goroutine.trimmingPrefix("\n").prefix { $0 != "\n" }
            return calls.isEmpty ? nil : (header, calls)
        }
        let locks = stopped.filter { $0.state.contains("Mutex.") }
        if let nested = locks.first(where: { $0.calls.count > 1 }) { return nested.calls }
        return stopped.allSatisfy { $0.state.contains("Mutex.") || $0.state.contains("WaitGroup.") } ? locks.first?.calls : nil
    }

    /// O relatório do `-race` e as mensagens do `go` sem o caminho da pasta temporária: `main.go:9`
    /// em vez de `/var/folders/…/main.go:9`.
    static func withoutFolder(_ dir: URL, _ result: ProcessResult) -> ProcessResult {
        let stderr = ["/private" + dir.path, dir.path].reduce(result.stderr) {
            $0.replacingOccurrences(of: $1 + "/", with: "").replacingOccurrences(of: " in " + $1, with: "")
        }
        return ProcessResult(status: result.status, stdout: result.stdout, stderr: stderr, timedOut: result.timedOut,
                             truncated: result.truncated, duration: result.duration)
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
