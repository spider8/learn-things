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
        #expect(first.message == "Dobro(2)")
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
        #expect(first.message == "Double(2)")
        #expect(first.location?.file == "double_test.go")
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
