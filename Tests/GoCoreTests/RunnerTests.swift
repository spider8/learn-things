import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

/// Um exercício feito aqui, para os testes do corretor não dependerem do conteúdo do curso.
func sample(tests: String, race: Bool = false) -> Exercise {
    Exercise(id: "dobro", chapter: "teste", language: .pt, fileName: "dobro.go", title: "Dobro", concept: "", kind: .write,
             summary: "", hints: [], starter: "", solution: "", testSource: tests, tests: GoLanguage.parseTests(tests),
             forbidden: [], prediction: nil, data: [], options: race ? ["race": .bool(true)] : [:])
}

let doubleTests = """
package main

import "testing"

// Dois vira quatro
func TestDois(t *testing.T) {
\tconfira(t, "Dobro(2)", Dobro(2), 4)
}

// Zero continua zero
func TestZero(t *testing.T) {
\tconfira(t, "Dobro(0)", Dobro(0), 0)
}
"""

@Suite(.serialized) struct Runner {
    var runner: GoRunner? { toolchain.map { GoRunner(toolchain: $0, language: .pt) } }

    @Test(.enabled(if: toolchain != nil)) func runsAProgram() async {
        let outcome = await runner!.run("package main\n\nimport \"fmt\"\n\nfunc main() { fmt.Println(\"olá,\", 40+2) }\n")
        #expect(outcome.ran)
        #expect(outcome.process?.stdout == "olá, 42\n")
        #expect(outcome.process?.status == 0)
        #expect(outcome.diagnostics.isEmpty)
    }

    @Test(.enabled(if: toolchain != nil)) func reportsCompileErrors() async throws {
        let outcome = await runner!.run("""
        package main

        func main() {
        \tx := 3
        }
        """)
        #expect(!outcome.ran)
        let error = try #require(outcome.errors.first)
        #expect(error.message == "declared and not used: x")
        #expect(error.line(in: "main.go") == 4)
        #expect(error.column == 2)
        #expect(error.rendered == "4 │     x := 3\n  │     ^")
        #expect(GoLanguage().glossary(for: error, in: .pt)?.id == "nao-usada")
    }

    @Test(.enabled(if: toolchain != nil)) func keepsContinuationLines() async throws {
        let outcome = await runner!.run("""
        package main

        func soma(a, b int) int { return a + b }

        func main() { _ = soma(1) }
        """)
        let error = try #require(outcome.errors.first)
        #expect(error.message.hasPrefix("not enough arguments in call to soma"))
        #expect(error.message.contains("have (number)"))
        #expect(GoLanguage().glossary(for: error, in: .pt)?.id == "argumentos")
    }

    @Test(.enabled(if: toolchain != nil)) func vetComplaintsAreWarnings() async throws {
        let outcome = await runner!.run("""
        package main

        import "fmt"

        func main() { fmt.Printf("%d\\n", "texto") }
        """)
        #expect(outcome.ran)
        let warning = try #require(outcome.warnings.first)
        #expect(warning.source == .checker)
        #expect(warning.line(in: "main.go") == 5)
        #expect(GoLanguage().glossary(for: warning, in: .pt)?.id == "vet-formato")
    }

    @Test(.enabled(if: toolchain != nil)) func reportsPanics() async throws {
        let outcome = await runner!.run("""
        package main

        import "fmt"

        func main() {
        \tnotas := []int{1, 2, 3}
        \ti := len(notas)
        \tfmt.Println(notas[i])
        }
        """)
        let panic = try #require(outcome.panic)
        #expect(panic.location?.line == 8)
        #expect(panic.message.contains("index out of range [3] with length 3"))
        #expect(!panic.fatal)
        #expect(outcome.process?.status != 0)
        #expect(ErrorGlossary.match(panic.message, in: .pt)?.id == "panico-indice")
    }

    @Test(.enabled(if: toolchain != nil)) func reportsDeadlocks() async throws {
        let outcome = await runner!.run("""
        package main

        func main() {
        \tc := make(chan int)
        \tc <- 1
        }
        """)
        let panic = try #require(outcome.panic)
        #expect(panic.fatal)
        #expect(panic.location?.line == 5)
        #expect(ErrorGlossary.match(panic.message, in: .pt)?.id == "panico-deadlock")
    }

    /// Um `Lock` sem `Unlock`, sem nenhum método no meio, também ganha a explicação do mutex.
    @Test(.enabled(if: toolchain != nil), arguments: ["mu.Lock()", "var wg sync.WaitGroup; wg.Go(func() { mu.Lock() }); wg.Wait()"])
    func aForgottenUnlockIsNamed(_ second: String) async throws {
        let outcome = await runner!.run("package main\n\nimport \"sync\"\n\nfunc main() {\n\tvar mu sync.Mutex\n\tmu.Lock()\n\t\(second)\n}\n")
        let panic = try #require(outcome.panic)
        #expect(panic.message.contains("all goroutines are asleep"))
        #expect(panic.message.contains("O Lock da linha 8 nunca volta."), "\(panic.message)")
        #expect(ErrorGlossary.match(panic.message, in: .pt)?.id == "panico-deadlock-mutex")
    }

    /// Quem espera num canal pode ser a causa, e não o `Lock`: a explicação continua a geral.
    @Test(.enabled(if: toolchain != nil)) func aLockBehindAChannelIsNotBlamed() async throws {
        let outcome = await runner!.run("package main\n\nimport \"sync\"\n\nfunc main() {\n\tvar mu sync.Mutex\n\tc := make(chan int)\n\tmu.Lock()\n\tgo func() { mu.Lock(); c <- 1 }()\n\t<-c\n}\n")
        let panic = try #require(outcome.panic)
        #expect(ErrorGlossary.match(panic.message, in: .pt)?.id == "panico-deadlock", "\(panic.message)")
    }

    /// No Rascunho, a primeira linha liga o detector; sem ela, o mesmo programa roda sem ele.
    @Test(.enabled(if: toolchain != nil)) func theFirstLineTurnsTheRaceDetectorOn() async throws {
        let example = GoLanguage().example(info: "go,corrida", body: "total := 0\nvar wg sync.WaitGroup\nfor range 100 {\n\twg.Go(func() { total++ })\n}\nwg.Wait()\nfmt.Println(total)")
        #expect(example.fails)
        #expect(example.editable.hasPrefix("// go run -race\n\npackage main\n"))
        #expect(GoLanguage.usesRaceDetector(example.editable))
        #expect(!GoLanguage.usesRaceDetector("package main\n// go run -race\n"))
        let process = try #require(await runner!.run(example.editable, race: true).process)
        #expect(process.stderr.contains("WARNING: DATA RACE"))
        #expect(process.stderr.contains(" main.go:"), "\(process.stderr)")
        #expect(!process.stderr.contains("/LearnThings/"), "\(process.stderr)")
        #expect(GoLanguage().glossary(inOutput: process.stderr, in: .pt).map(\.id) == ["corrida"])
        #expect(GoLanguage().glossary(inOutput: "corrida", in: .pt).isEmpty)
    }

    @Test(.enabled(if: toolchain != nil)) func stopsEndlessPrograms() async {
        let outcome = await runner!.run("package main\n\nimport \"fmt\"\n\nfunc main() { for { fmt.Print(\"x\") } }\n")
        #expect(outcome.process?.timedOut == true || outcome.process?.truncated == true)
    }

    @Test(.enabled(if: toolchain != nil)) func passingTests() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: "package main\n\nfunc Dobro(n int) int { return n * 2 }\n")
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        #expect(results.map(\.outcome) == [.passed, .passed])
        #expect(results.map(\.test.title) == ["Dois vira quatro", "Zero continua zero"])
    }

    @Test(.enabled(if: toolchain != nil)) func readsComparisons() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        import "fmt"

        func Dobro(n int) int {
        \tfmt.Println("dobrando", n)
        \treturn n * 3
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        let first = try #require(results.first)
        #expect(first.outcome == .failed)
        #expect(first.obtained == "6")
        #expect(first.expected == "4")
        #expect(first.comparisons.first?.what == "Dobro(2)")
        #expect(first.output == "dobrando 2")
        #expect(first.location == SourceLocation(file: "dobro_test.go", line: 7, column: nil))
        #expect(!first.panicked)
        #expect(results[1].passed)
    }

    /// No inglês, os testes chamam `check`, e o app lê as linhas `got:` e `want:`.
    @Test(.enabled(if: toolchain != nil)) func readsEnglishComparisons() async throws {
        let tests = """
        package main

        import "testing"

        // Two becomes four
        func TestTwo(t *testing.T) {
        \tcheck(t, "Double(2)", Double(2), 4)
        }
        """
        let exercise = Exercise(id: "dobro", chapter: "test", language: .en, fileName: "double.go", title: "Double", concept: "",
                                kind: .write, summary: "", hints: [], starter: "", solution: "", testSource: tests,
                                tests: GoLanguage.parseTests(tests), forbidden: [], prediction: nil, data: [], options: [:])
        let outcome = await GoRunner(toolchain: toolchain!, language: .en)
            .test(exercise, code: "package main\n\nfunc Double(n int) int { return n * 3 }\n")
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        let first = try #require(results.first)
        #expect(first.obtained == "6")
        #expect(first.expected == "4")
        #expect(first.comparisons == [ValueComparison("Double(2)", obtained: "6", expected: "4")])
        #expect(first.message == nil)
        #expect(first.location?.file == "double_test.go")
    }

    /// Um teste que confere vários valores mostra todos os que falharam, cada um com o seu par.
    @Test func readsEveryFailedCheck() {
        let stdout = """
        === RUN   TestBordas
            conceito_test.go:15: Conceito(90)
                obtido: "B"
                esperado: "A"
            conceito_test.go:16: Conceito(75)
                obtido: "C"
                esperado: "B"
            conceito_test.go:20: não devia chegar aqui
        --- FAIL: TestBordas (0.00s)
        FAIL
        """
        let report = TestOutput.read(stdout: stdout, stderr: "", test: "TestBordas", studentFile: "conceito.go", source: "", language: .pt)
        #expect(report.comparisons == [ValueComparison("Conceito(90)", obtained: "\"B\"", expected: "\"A\""),
                                       ValueComparison("Conceito(75)", obtained: "\"C\"", expected: "\"B\"")])
        #expect(report.message == "não devia chegar aqui")
        #expect(report.location?.line == 15)
    }

    @Test(.enabled(if: toolchain != nil)) func readsPanicsInTests() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        func Dobro(n int) int {
        \tvar m map[int]int
        \tm[n] = n * 2
        \treturn m[n]
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        let first = try #require(results.first)
        #expect(first.panicked)
        #expect(first.message == "assignment to entry in nil map")
        #expect(first.location == SourceLocation(file: "dobro.go", line: 5, column: nil))
    }

    /// O prazo de 3 s de cada teste é de relógio e corta o laço; o tempo total não é medido aqui, porque a compilação
    /// demora o que a máquina deixar. Um prazo que não corta prende a rodada, e o limite do teste acusa.
    @Test(.enabled(if: toolchain != nil), .timeLimit(.minutes(2))) func stopsEndlessTests() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        func Dobro(n int) int {
        \tfor n >= 0 {
        \t\tn++
        \t\tn--
        \t}
        \treturn n
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        #expect(results.allSatisfy { $0.outcome == .timedOut })
    }

    @Test(.enabled(if: toolchain != nil), .timeLimit(.minutes(2))) func endlessPrintingIsNamed() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        import "fmt"

        func Dobro(n int) int {
        \tfor {
        \t\tfmt.Println("oi")
        \t}
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        #expect(results.allSatisfy { $0.outcome == .printedTooMuch && $0.output.hasPrefix("oi\n") })
    }

    /// Com mil goroutines paradas, o dump das pilhas passa do teto de saída. Continua sendo um
    /// deadlock, e não um laço que imprime sem parar.
    @Test(.enabled(if: toolchain != nil), .timeLimit(.minutes(2)), arguments: AppLanguage.allCases)
    func floodedDeadlockIsStillADeadlock(_ language: AppLanguage) async throws {
        let course = try #require(courses[language])
        let exercise = try #require(course.exercise(id: "saque"))
        let (from, to) = language == .pt ? ("valor > c.saldo", "valor > c.Saldo()") : ("amount > a.balance", "amount > a.Balance()")
        let code = exercise.solution.replacingOccurrences(of: from, with: to)
        let lines = code.components(separatedBy: "\n")
        let call = try #require(lines.firstIndex { $0.contains(to) }) + 1
        let lock = try #require(lines.firstIndex { $0.contains(".mu.Lock()") }) + 1
        let outcome = await GoRunner(toolchain: toolchain!, language: language).test(exercise, code: code, course: course)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        for result in results {
            #expect(result.outcome == .failed && result.panicked && result.fatal, "\(result.test.title): \(result.outcome)")
            #expect(ErrorGlossary.match(result.message ?? "", in: language)?.id == "panico-deadlock-mutex", "\(result.message ?? "")")
        }
        // Com uma goroutine só, quem espera é o `Lock` do Saldo, chamado de dentro do Sacar.
        #expect(results[0].location?.line == lock)
        #expect(results[0].message?.contains("\(call)") == true, "\(results[0].message ?? "")")
    }

    /// O relatório do `-race` começa pelo acesso mais recente, que costuma ser o travado: a linha
    /// marcada é a do acesso sem trava, e a mensagem cita as duas.
    @Test(.enabled(if: toolchain != nil), arguments: [
        "\tc.mu.Lock()\n\tdefer c.mu.Unlock()\n\tc.total++",
        "\tc.mu.Lock()\n\tc.total++\n\tc.mu.Unlock()",
    ])
    func racesPointAtTheUnlockedAccess(_ increment: String) async throws {
        let tests = """
        package main

        import (
        \t"sync"
        \t"testing"
        )

        // Lendo junto
        func TestLendoJunto(t *testing.T) {
        \tvar c Contador
        \tvar wg sync.WaitGroup
        \tfor range 20 {
        \t\twg.Go(func() {
        \t\t\tfor range 500 {
        \t\t\t\tc.Incrementar()
        \t\t\t\t_ = c.Valor()
        \t\t\t}
        \t\t})
        \t}
        \twg.Wait()
        }
        """
        let code = """
        package main

        import "sync"

        type Contador struct {
        \tmu    sync.Mutex
        \ttotal int
        }

        func (c *Contador) Valor() int {
        \treturn c.total
        }

        func (c *Contador) Incrementar() {
        \(increment)
        }
        """
        guard case .ran(let results, _) = await runner!.test(sample(tests: tests, race: true), code: code) else {
            Issue.record("não rodou")
            return
        }
        let result = try #require(results.first)
        #expect(result.outcome == .failed)
        #expect(!result.panicked)
        #expect(result.location == SourceLocation(file: "dobro.go", line: 11, column: nil))
        #expect(result.message?.contains("Linha 11: Valor lê sem trava.") == true)
        #expect(result.message?.contains("Incrementar escreve com a trava.") == true, "\(result.message ?? "")")
    }

    @Test(.enabled(if: toolchain != nil)) func mapRacesPointAtTheUnlockedRead() async throws {
        let exercise = try #require(course.exercise(id: "presenca"))
        let code = exercise.solution.replacing("\tp.mu.Lock()\n\tdefer p.mu.Unlock()\n\treturn", with: "\treturn")
        let line = try #require(code.components(separatedBy: "\n").firstIndex { $0.contains("return p.vezes") }) + 1
        guard case .ran(let results, _) = await runner!.test(exercise, code: code) else {
            Issue.record("não rodou")
            return
        }
        let race = try #require(results.first { $0.message?.hasPrefix("Corrida de dados") == true })
        #expect(race.location?.line == line, "\(race.message ?? "")")
    }

    @Test(.enabled(if: toolchain != nil)) func vetBlocksTests() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        import "fmt"

        func Dobro(n int) int {
        \tfmt.Printf("%s\\n", n)
        \treturn n * 2
        }
        """)
        guard case .compileFailed(let errors) = outcome else {
            Issue.record("devia ser recusado pelo vet: \(outcome)")
            return
        }
        #expect(errors.first?.source == .checker)
        #expect(errors.first?.line(in: "dobro.go") == 6)
    }

    /// O vet do `go test` não vê o mutex copiado, e só pelo resultado o teste não diria a causa.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases)
    func aCopiedMutexIsAWarning(_ language: AppLanguage) async throws {
        let course = try #require(courses[language])
        let exercise = try #require(course.exercise(id: "contador-seguro"))
        let runner = GoRunner(toolchain: toolchain!, language: language)
        let copied = exercise.solution.replacing(/\(c \*/, with: "(c ")
        guard case .ran(_, let warnings) = await runner.test(exercise, code: copied, course: course) else {
            Issue.record("não rodou")
            return
        }
        #expect(warnings.contains { $0.message.contains("passes lock by value") && $0.level == .warning }, "\(warnings.map(\.message))")
        #expect(!warnings.contains { $0.message.contains(GoRunner.module) }, "o nome do módulo do app apareceu: \(warnings.map(\.message))")
        guard case .ran(_, let none) = await runner.test(exercise, code: exercise.solution, course: course) else {
            Issue.record("não rodou")
            return
        }
        #expect(none.isEmpty, "\(none.map(\.message))")
    }

    @Test(.enabled(if: toolchain != nil)) func reportsAnExit() async throws {
        let outcome = await runner!.test(sample(tests: doubleTests), code: """
        package main

        import "os"

        func Dobro(n int) int {
        \tos.Exit(0)
        \treturn n * 2
        }
        """)
        guard case .ran(let results, _) = outcome else {
            Issue.record("não rodou: \(outcome)")
            return
        }
        #expect(results.allSatisfy { !$0.passed })
        #expect(results.first?.message?.contains("os.Exit") == true)
    }
}

@Suite struct DataRaces {
    /// Um relatório com os dois acessos nas linhas `first` e `second` de `source`.
    func race(_ source: String, _ first: (String, String, Int), _ second: (String, String, Int)) -> DataRace? {
        DataRace(in: """
        ==================
        WARNING: DATA RACE
        \(first.0) at 0x00c000012518 by goroutine 19:
          exercicio.\(first.1)
              /tmp/x/conta.go:\(first.2) +0x88
          exercicio.TestX.func1()
              /tmp/x/conta_test.go:38 +0x38

        Previous \(second.0) at 0x00c000012518 by goroutine 11:
          runtime.mapaccess1_faststr()
              /opt/go/src/internal/runtime/maps/runtime_faststr.go:103 +0x28c
          exercicio.\(second.1)
              /tmp/x/conta.go:\(second.2) +0x4c

        Goroutine 19 (running) created at:
          exercicio.Outra()
              /tmp/x/conta.go:1 +0x6c
        ==================
        """, file: "conta.go", source: source)
    }

    @Test func aLockReleasedInAnEarlyReturnStillCoversTheRest() throws {
        let source = "func (c *Conta) Sacar(v int) bool {\n\tc.mu.Lock()\n\tif v > c.saldo {\n\t\tc.mu.Unlock()\n\t\treturn false\n\t}\n"
            + "\tc.saldo -= v\n\tc.mu.Unlock()\n\tc.saques++\n\treturn true\n}"
        let found = try #require(race(source, ("Write", "(*Conta).Sacar()", 7), ("read", "Conta.Ver.func1()", 9)))
        #expect(found.accesses.map(\.locked) == [true, false])
        #expect(found.accesses.map(\.function) == ["Sacar", "Ver"])
        #expect(found.culprit?.line == 9)
    }

    @Test func aReadLockDoesNotCoverAWrite() throws {
        let source = "func (c *Conta) Ver() int {\n\tc.mu.RLock()\n\tdefer c.mu.RUnlock()\n\treturn c.saldo\n}\n"
            + "func (c *Conta) Somar() { c.mu.RLock(); defer c.mu.RUnlock(); c.saldo++ }"
        let found = try #require(race(source, ("Read", "(*Conta).Ver()", 4), ("write", "(*Conta).Somar()", 6)))
        #expect(found.accesses.map(\.locked) == [true, false])
    }

    /// Quem lê e escreve são duas das goroutines, e não a `main`.
    @Test func anAnonymousGoroutineIsNotTheFunctionThatCreatedIt() throws {
        func found(_ first: String, _ second: String, by goroutine: String = "goroutine 7") throws -> String {
            let report = """
            ==================
            WARNING: DATA RACE
            Read at 0x00c000114038 by \(goroutine):
            \(first)

            Previous write at 0x00c000114038 by goroutine 56:
            \(second)

            Goroutine 56 (finished) created at:
              main.main()
                  /tmp/x/main.go:2 +0x70
            ==================
            """
            return try #require(DataRace(in: report, file: "main.go", source: "")).message(in: .pt)
        }
        func frame(_ name: String, _ line: Int, _ file: String = "main.go") -> String { "  \(name)()\n      /tmp/x/\(file):\(line) +0x1" }
        let both = try found(frame("main.main.func1", 3), frame("main.main.func1", 3) + "\n" + frame("main.main.gowrap1", 3))
        #expect(both.contains("Linha 3: uma goroutine anônima criada em main lê sem trava.\nLinha 3: outra goroutine anônima criada em main escreve sem trava."))
        // Chamada pela própria main, ou por outra função da goroutine: não é onde a goroutine começa.
        let called = try found(frame("main.main.func2", 5) + "\n" + frame("slices.SortFunc", 9, "sort.go") + "\n" + frame("main.main", 6),
                               frame("main.somar", 8) + "\n" + frame("main.main.func1", 3), by: "main goroutine")
        #expect(called.contains("Linha 5: main lê sem trava.\nLinha 8: somar escreve sem trava."))
    }

    @Test func aLockInACommentDoesNotCount() throws {
        let source = "func Somar() {\n\t// mu.Lock()\n\ttotal++\n}"
        let found = try #require(race(source, ("Write", "Somar()", 3), ("write", "Somar()", 3)))
        #expect(found.accesses.count == 1)
        #expect(found.message(in: .en).hasSuffix("\nLine 3: Somar writes without a lock."))
    }

    /// Num mapa, o primeiro relatório vem com a leitura só no runtime; a linha dela está no segundo.
    @Test func aReportWithoutTheReaderGivesWayToOneWithBoth() throws {
        let source = "func (p *P) Marcar() {\n\tp.mu.Lock()\n\tdefer p.mu.Unlock()\n\tp.m[1]++\n}\nfunc (p *P) Vezes() int {\n\treturn p.m[1]\n}"
        let runtimeOnly = """
        WARNING: DATA RACE
        Write at 0x00c00011a990 by goroutine 25:
          exercicio.(*P).Marcar()
              /tmp/x/conta.go:4 +0xc8

        Previous read at 0x00c00011a990 by goroutine 11:
          runtime.mapaccess1_faststr()
              /opt/go/src/internal/runtime/maps/runtime_faststr.go:114 +0x4c
        ==================
        """
        let both = """
        ==================
        WARNING: DATA RACE
        Write at 0x00c000092018 by goroutine 25:
          exercicio.(*P).Marcar()
              /tmp/x/conta.go:4 +0xd4

        Previous read at 0x00c000092018 by goroutine 11:
          exercicio.(*P).Vezes()
              /tmp/x/conta.go:7 +0x7c
        ==================
        """
        let found = try #require(DataRace(in: runtimeOnly + "\n" + both, file: "conta.go", source: source))
        #expect(found.culprit?.line == 7)
        #expect(found.accesses.count == 2)
        let alone = try #require(DataRace(in: runtimeOnly, file: "conta.go", source: source))
        #expect(alone.culprit == nil)
    }

    @Test func noReportIsNoRace() {
        #expect(DataRace(in: "PASS", file: "conta.go", source: "") == nil)
    }
}

@Suite struct Examples {
    @Test func wrapsLooseCodeInMainOnTheSameLine() {
        let example = GoLanguage().example(info: "go", body: "# x := 1\nfmt.Println(x)")
        #expect(example.display == "fmt.Println(x)")
        #expect(example.source == "package main; import (\"fmt\"); func main() { x := 1\nfmt.Println(x)\n}\n")
        #expect(example.mode == .run)
    }

    @Test func keepsFilesWithMain() {
        let example = GoLanguage().example(info: "go", body: "func main() {\n\tfmt.Println(strings.ToUpper(\"oi\"))\n}")
        #expect(example.source == "package main; import (\"fmt\"; \"strings\"); func main() {\n\tfmt.Println(strings.ToUpper(\"oi\"))\n}\n")
    }

    @Test func ignoresPackagesInCommentsAndStrings() {
        let example = GoLanguage().example(info: "go", body: "// strings.ToUpper\nfmt.Println(\"os.Exit\")")
        #expect(example.source.hasPrefix("package main; import (\"fmt\"); func main() {"))
    }

    @Test func declarationsGetAnEmptyMain() {
        let example = GoLanguage().example(info: "go", body: "type Ponto struct{ X, Y int }")
        #expect(example.source == "package main; type Ponto struct{ X, Y int }\nfunc main() {}\n")
    }

    @Test func readsTags() {
        let example = GoLanguage().example(info: "go,compile_fail,erro:declared and not used", body: "x := 1")
        #expect(example.mode == .compileFail)
        #expect(example.expectedError == "declared and not used")
        #expect(GoLanguage().example(info: "text", body: "$ go run .").mode == .display)
        #expect(GoLanguage().example(info: "go,ignore", body: "x").mode == .display)
        #expect(GoLanguage().example(info: "go,should_panic", body: "panic(1)").panics)
    }
}

@Suite struct Highlighting {
    func kinds(_ code: String) -> [String: HighlightKind] {
        let ns = code as NSString
        return Dictionary(Highlighter.go(code).map { (ns.substring(with: $0.range), $0.kind) }, uniquingKeysWith: { a, _ in a })
    }

    @Test func basics() {
        let k = kinds("func soma(x int) Ponto { n := len(\"oi\"); c := 'x'; p := Ponto{}; fmt.Println(nil, 42) } // fim")
        #expect(k["func"] == .keyword)
        #expect(k["soma"] == .function)
        #expect(k["int"] == .type)
        #expect(k["len"] == .builtin)
        #expect(k["Ponto"] == .type)
        #expect(k["Println"] == .function)
        #expect(k["nil"] == .constant)
        #expect(k["\"oi\""] == .string)
        #expect(k["'x'"] == .string)
        #expect(k["42"] == .number)
        #expect(k["// fim"] == .comment)
    }

    @Test func rawStringsAndTypeDeclarations() {
        let k = kinds("type Celsius float64\ns := `a \"b\"\nc`")
        #expect(k["Celsius"] == .type)
        #expect(k["`a \"b\"\nc`"] == .string)
    }

    @Test func glossaryPrefersSpecificMessages() {
        #expect(ErrorGlossary.match("cannot use c (variable of type Conta) as Saldo value in argument to f: Conta does not implement Saldo (method Valor has pointer receiver)", in: .pt)?.id == "nao-implementa")
        #expect(ErrorGlossary.match("cannot use 300 (untyped int constant) as byte value in variable declaration (overflows)", in: .pt)?.id == "transborda")
        #expect(ErrorGlossary.match("cannot use n (variable of type int) as string value in return statement", in: .pt)?.id == "tipos-incompativeis")
        #expect(ErrorGlossary.match("string does not satisfy int | float64 (string missing in int | float64)", in: .pt)?.id == "fora-da-restricao")
        #expect(ErrorGlossary.match("[]int does not satisfy comparable", in: .pt)?.id == "fora-da-restricao")
        #expect(ErrorGlossary.match("string does not satisfy Forma (missing method Area)", in: .pt)?.id == "nao-implementa")
        #expect(ErrorGlossary.match("Reais does not satisfy float64 (possibly missing ~ for float64 in float64)", in: .pt)?.id == "falta-til")
        #expect(ErrorGlossary.match("fmt.Sprintf format %v with arg d causes recursive (exercicio.Dia).String method call", in: .pt)?.id == "vet-recursao")
        #expect(ErrorGlossary.match("fmt.Sprint arg d causes recursive call to (exercicio.Dia).String method", in: .pt)?.id == "vet-recursao")
        #expect(ErrorGlossary.match("cannot use f (variable of struct type F) as Pessoa value in argument to g", in: .pt)?.id == "struct-por-outra")
        #expect(ErrorGlossary.match("cannot use p (variable of struct type P) as *P value in argument to g", in: .pt)?.id == "struct-por-outra")
        #expect(ErrorGlossary.match("cannot convert f (variable of struct type F) to type Pessoa", in: .pt)?.id == "struct-por-outra")
        #expect(ErrorGlossary.match("cannot use p (variable of struct type P) as I value in argument to g: P does not implement I (method M has pointer receiver)", in: .pt)?.id == "nao-implementa")
        #expect(ErrorGlossary.match("cannot convert s (variable of type string) to type int", in: .pt)?.id == "conversao-invalida")
        #expect(ErrorGlossary.match("use of promoted field Pessoa.N in struct literal of type F requires go1.27 or later (-lang was set to go1.25; check go.mod)", in: .pt)?.id == "campo-promovido")
        #expect(ErrorGlossary.match("cannot use err (variable of interface type error) as int value in return statement", in: .pt)?.id == "erro-no-lugar-do-valor")
        #expect(ErrorGlossary.match("cannot use 0 (constant of type int) as error value in return statement: int does not implement error (missing method Error)", in: .pt)?.id == "valor-no-lugar-do-erro")
        #expect(ErrorGlossary.match("syntax error: unexpected ++ at end of statement", in: .pt)?.id == "incremento")
        #expect(ErrorGlossary.match("result parameter total not in scope at return\n./main.go:2:36: inner declaration of var total int", in: .pt)?.id == "resultado-escondido")
        #expect(ErrorGlossary.match("no required module provides package github.com/foo/bar; to add it:\ngo get github.com/foo/bar", in: .pt)?.id == "import-inexistente")
        #expect(ErrorGlossary.match("package naotem is not in std (/opt/homebrew/Cellar/go/1.27.5/libexec/src/naotem)", in: .pt)?.id == "import-inexistente")
        #expect(ErrorGlossary.match("errors.AsType requires go1.26 or later (module is go1.25)", in: .pt)?.id == "versao-do-modulo")
    }
}

extension Examples {
    @Test func movesDeclarationsOutOfMain() {
        let example = GoLanguage().example(info: "go", body: "type Ponto struct{ X int }\np := Ponto{2}\nfunc (p Ponto) Dobro() int {\n\treturn p.X * 2\n}\nfmt.Println(p.Dobro())")
        #expect(example.source == "package main; import (\"fmt\"); func main() { \np := Ponto{2}\n\n\n\nfmt.Println(p.Dobro())\n}\ntype Ponto struct{ X int }\nfunc (p Ponto) Dobro() int {\n\treturn p.X * 2\n}\n")
    }

    @Test func constantsLeaveMainWithTheFunctionsThatUseThem() {
        let example = GoLanguage().example(info: "go", body: "type Cor int\n\nconst (\n\tVerde Cor = iota\n\tAzul\n)\n\nfunc (c Cor) String() string {\n\tif c == Verde {\n\t\treturn \"verde\"\n\t}\n\treturn \"azul\"\n}\n\nfmt.Println(Azul)")
        #expect(example.source.hasPrefix("package main; import (\"fmt\"); func main() { "))
        #expect(example.source.contains("}\ntype Cor int\nconst (\n\tVerde Cor = iota\n\tAzul\n)\nfunc (c Cor)"))
    }

    @Test func varStatementsStayInMain() {
        let example = GoLanguage().example(info: "go", body: "var vagas int = 3\nvagas = 4\nfmt.Println(vagas)")
        #expect(example.source.hasPrefix("package main; import (\"fmt\"); func main() { var vagas int = 3\n"))
    }
}

extension Examples {
    @Test func editableProgramIsFormatted() {
        let example = GoLanguage().example(info: "go", body: "type Ponto struct{ X int }\np := Ponto{2}\nfmt.Println(p)")
        #expect(example.editable == "package main\n\nimport \"fmt\"\n\ntype Ponto struct{ X int }\n\nfunc main() {\n\tp := Ponto{2}\n\tfmt.Println(p)\n}\n")
    }

    @Test func errorsPointAtTheShownCode() async throws {
        guard let toolchain else { return }
        let example = GoLanguage().example(info: "go,compile_fail", body: "total := 10")
        let outcome = example.localize(await GoRunner(toolchain: toolchain).run(example.source))
        let error = try #require(outcome.errors.first)
        #expect(error.rendered == "1 │ total := 10\n  │ ^")
    }

    /// Uma função que saiu do main para o fim do arquivo continua apontada na linha do bloco.
    @Test func errorsInMovedDeclarationsPointAtTheShownLine() async throws {
        guard let toolchain else { return }
        let body = "func Maior[T any](a, b T) T {\n\tif a > b {\n\t\treturn a\n\t}\n\treturn b\n}\n\nfmt.Println(Maior(3, 8))"
        let example = GoLanguage().example(info: "go,compile_fail", body: body)
        let outcome = example.localize(await GoRunner(toolchain: toolchain).run(example.source))
        let error = try #require(outcome.errors.first)
        #expect(error.line == 2)
        #expect(error.rendered.hasPrefix("2 │     if a > b {"))
    }

    /// A segunda posição que uma mensagem cita também é a do bloco, e não a do arquivo montado.
    @Test func placesInsideTheMessagePointAtTheShownLine() async throws {
        guard let toolchain else { return }
        let body = "fmt.Println(Soma([]int{1, 2}))\n\nfunc Soma(v []int) (total int) {\n\tfor _, n := range v {\n\t\ttotal := total + n\n\t\tif total > 9 {\n\t\t\treturn\n\t\t}\n\t}\n\treturn\n}"
        let example = GoLanguage().example(info: "go,compile_fail", body: body)
        let outcome = example.localize(await GoRunner(toolchain: toolchain).run(example.source))
        let error = try #require(outcome.errors.first)
        #expect(error.line == 7)
        #expect(error.message.contains("main.go:5:3: inner declaration of var total int"), "\(error.message)")
    }

    /// Linhas escondidas com `# ` não contam na numeração do que aparece.
    @Test func hiddenLinesDoNotCount() async throws {
        guard let toolchain else { return }
        let example = GoLanguage().example(info: "go,compile_fail", body: "# x := 1\n# _ = x\ntotal := 10")
        let outcome = example.localize(await GoRunner(toolchain: toolchain).run(example.source))
        let error = try #require(outcome.errors.first)
        #expect(error.line == 1)
        #expect(error.rendered == "1 │ total := 10\n  │ ^")
    }
}
