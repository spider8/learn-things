import CodeCore
import Foundation
@testable import GoCore
import LearnCore
import Testing

/// Each new explanation, triggered by a real program: the message is the one the installed Go writes today.
@Suite struct GlossaryProgramTests {
    static let provoked: [(id: String, code: String)] = [
        ("atribuicao-como-valor", "x := 1\nif x = 2 {\n\tfmt.Println(x)\n}"),
        ("atribuicao-como-valor", "x := true\nfor x = false {\n}"),
        ("atribuicao-como-valor", "x := 1\nfmt.Println(x = 2)"),
        ("atribuicao-como-valor", "var a, b int\na = b = 1"),
        ("declaracao-na-condicao", "if x := 2 {\n\tfmt.Println(x)\n}"),
        ("comparar-com-nil", "x := 1\nfmt.Println(x == nil)"),
        ("tipos-misturados", "x := 1\nfmt.Println(\"a\" + x)"),
        ("casas-na-constante", "var x int = 1.5\nfmt.Println(x)"),
        ("conversao-invalida", "fmt.Println(int(7.9))"),
        ("generico-sem-tipo", "type P[T any] struct{}\nvar p P\nfmt.Println(p)"),
        ("restricao-como-tipo", "type N interface{ int | float64 }\nvar n N\nfmt.Println(n)"),
        ("sublinhado-como-valor", "fmt.Println(_)"),
        ("nil-sem-tipo", "x := nil\nfmt.Println(x)"),
        ("nil-sem-tipo", "var x = nil\nfmt.Println(x)"),
        ("metodo-de-ponteiro", "type C struct{}\nfunc (c *C) A() {}\nC{}.A()"),
        ("literal-de-struct", "type P struct{ X, Y int }\nfmt.Println(P{Z: 1})"),
        ("literal-de-struct", "type P struct{ X, Y int }\nfmt.Println(P{1})"),
        ("literal-de-struct", "type P struct{ X, Y int }\nfmt.Println(P{X: 1, 2})"),
        ("redeclarado", "pontos := 1\nvar pontos = 2\nfmt.Println(pontos)"),
        ("redeclarado", "func f() {}\nfunc f() {}\nf()"),
        ("redeclarado", "type T struct{}\nfunc (T) A() {}\nfunc (T) A() {}\nfmt.Println(T{})"),
        ("sem-main", "package main\n\nfunc Main() {}"),
        ("main-com-parametros", "package main\n\nfunc main() int { return 1 }"),
        ("pacote-nao-main", "// Um pacote.\npackage util\n\nfunc F() int { return 1 }"),
        ("nome-invalido-na-declaracao", "type P struct{ X int }\nvar p P\np.X := 1"),
        ("fora-de-laco", "if true {\n\tbreak\n}"),
        ("fora-de-laco", "if true {\n\tcontinue\n}"),
        ("rotulo-sem-uso", "fora:\nfor {\n\tbreak\n}"),
        ("rotulo-invalido", "for {\n\tbreak fora\n}"),
        ("fallthrough-fora-do-lugar", "switch 1 {\ncase 1:\n\tfallthrough\n}"),
        ("caso-repetido", "x := 1\nswitch x {\ncase 1:\ncase 1:\n}"),
        ("caso-repetido", "x := 1\nswitch x {\ndefault:\ndefault:\n}"),
        ("chave-repetida", "fmt.Println(map[string]int{\"a\": 1, \"a\": 2})"),
        ("metodo-em-tipo-alheio", "func (n int) Dobro() int { return n * 2 }\nfmt.Println(1)"),
        ("nao-e-ponteiro", "x := 1\nfmt.Println(*x)"),
        ("sem-endereco", "p := &3\nfmt.Println(p)"),
        ("divisao-constante", "x := 10\nfmt.Println(x / 0)"),
        ("direcao-do-canal", "func f(c <-chan int) { c <- 1 }\nf(nil)"),
        ("direcao-do-canal", "func f(c chan<- int) { fmt.Println(<-c) }\nf(nil)"),
        ("direcao-do-canal", "func f(c <-chan int) { close(c) }\nf(nil)"),
        ("nao-comparavel", "type Botao struct{ Clique func() }\na, b := Botao{}, Botao{}\nfmt.Println(a == b)"),
        ("nao-comparavel", "a, b := []int{1}, []int{1}\nfmt.Println(a == b)"),
        ("nao-comparavel", "func igual[T any](a, b T) bool { return a == b }\nfmt.Println(igual(1, 1))"),
        ("nao-comparavel", "var a, b any = []int{1}, []int{1}\nfmt.Println(a == b)"),
        ("operador-sem-sentido", "x := 1.5\nfmt.Println(x % 2)"),
        ("operador-sem-sentido", "s := \"a\"\ns++"),
        ("nao-e-funcao", "x := 1\nx()"),
        ("sem-resultado", "func f() {}\nx := f()\nfmt.Println(x)"),
        ("varios-resultados", "var x int = strconv.Atoi(\"1\")\nfmt.Println(x)"),
        ("nao-e-constante", "const c = math.Sqrt(2)\nfmt.Println(c)"),
        ("tipo-e-valor-trocados", "x := int\nfmt.Println(x)"),
        ("nao-e-interface", "x := 1\nfmt.Println(x.(int))"),
        ("falta-a-chamada", "defer func() { fmt.Println(1) }"),
        ("ciclo-na-declaracao", "type No struct{ proximo No }\nfmt.Println(No{})"),
        ("range-invalido", "for i, v := range 10 {\n\tfmt.Println(i, v)\n}"),
        ("range-invalido", "for i := range 1.5 {\n\tfmt.Println(i)\n}"),
        ("nao-indexavel", "x := 5\nfmt.Println(x[0])"),
        ("indice-negativo", "s := []int{1, 2}\nfmt.Println(s[-1])"),
        ("tamanho-maior-que-capacidade", "fmt.Println(make([]int, 3, 1))"),
        ("caractere-estranho", "fmt.Println(“oi”)"),
        ("caractere-estranho", "x := 1\ny := x > 0 ? 1 : 2"),
        ("escape-desconhecido", "fmt.Println(\"C:\\pasta\")"),
        ("runa-vazia", "fmt.Println('')"),
        ("parametro-com-padrao", "func f(a int = 1) {}\nf(1)"),
        ("fora-de-funcao", "package main\n\nlimite := 10\n\nfunc main() {}"),
        ("else-embaixo", "if true {\n}\nelse {\n}"),
        ("import-nao-usado", "package main\n\nimport f \"fmt\"\n\nfunc main() {}"),
        ("vet-texto-de-numero", "n := 65\nfmt.Println(string(n))"),
        ("vet-resultado-ignorado", "fmt.Sprintf(\"%d\", 1)"),
        ("vet-cancelar", "ctx, _ := context.WithTimeout(context.Background(), time.Second)\nfmt.Println(ctx.Err())"),
        ("pilha-estourada", "func soma(n int) int { return n%10 + soma(n/10) }\nfmt.Println(soma(123))"),
        ("panico-nil", "var calcula func(int) int\nfmt.Println(calcula(1))"),
        ("panico-fatia", "s := []int{1, 2}\ni := 3\nfmt.Println(s[i:2])"),
        ("panico-fatia", "s := []int{1, 2}\nfmt.Println(s[2:1])"),
        ("panico-indice", "s := []int{1, 2}\ni := -1\nfmt.Println(s[i])"),
        ("panico-tamanho", "n := -1\nfmt.Println(make([]int, n))"),
        ("panico-tamanho", "n := -1\nfmt.Println(make(chan int, n))"),
        ("panico-unlock-sobrando", "var mu sync.Mutex\nmu.Unlock()"),
        ("panico-unlock-sobrando", "var mu sync.RWMutex\nmu.RUnlock()"),
        ("panico-waitgroup", "var wg sync.WaitGroup\nwg.Done()"),
        ("panico-chave-sem-hash", "m := map[any]int{}\nm[[]int{1}] = 1"),
        ("panico-iterador", "func Teimoso(yield func(int) bool) {\n\tyield(1)\n\tyield(2)\n}\nfor x := range Teimoso {\n\tfmt.Println(x)\n\tbreak\n}"),
    ]

    @Test(.enabled(if: toolchain != nil)) func everyMessageHasItsExplanation() async throws {
        for (id, code) in Self.provoked {
            let outcome = try await FigureProgramTests.run(code)
            let message = try #require(outcome.panic?.message ?? outcome.errors.first?.message ?? outcome.warnings.first?.message, "nada a explicar: \(code)")
            #expect(ErrorGlossary.match(message, in: .pt)?.id == id, "\(message)\n\(code)")
        }
    }

    /// `while` gets its own explanation, and the correct line the compiler flags afterwards doesn't show up.
    @Test(.enabled(if: toolchain != nil), arguments: [
        "x := 1\nwhile x < 3 {\n\tx++\n}\nfmt.Println(x)",
        "x := 1\nwhile (x < 3) {\n\tx++\n}",
        "x := 1\nwhile !(x > 3) { x++ }",
        "while true {\n}",
        "for i := range 3 {\n\twhile i < 2 { i++ }\n}",
    ]) func whileHasItsOwnExplanation(_ code: String) async throws {
        let errors = try await FigureProgramTests.run(code).errors
        #expect(errors.count == 1, "\(errors.map(\.message))")
        let error = try #require(errors.first)
        for language in AppLanguage.allCases {
            #expect(GoLanguage().glossary(for: error, in: language)?.id == "sem-while")
        }
    }

    @Test(.enabled(if: toolchain != nil)) func onlyWhileHidesTheSecondError() async throws {
        let until = try await FigureProgramTests.run("x := 1\nuntil x > 3 {\n\tx++\n}\nfmt.Println(\"while x\") // while x\n").errors
        #expect(until.count == 2 && until.allSatisfy { !$0.readsWhile })
    }

    /// The compiler reads `do {` as a composite literal and complains first about what is right inside it.
    @Test(.enabled(if: toolchain != nil), arguments: [
        "do {\n\tx++\n} while (x < 3)", "do {\n\tx++\n} while x < 3", "do { x++ } while x < 3", "do {\n\tx += 1\n}\nwhile x < 3",
        "do {\n\tif x > 2 { break }\n\tx++\n} while x < 3", "do {\n\tprintln(x)\n\tx++\n} while x < 3",
    ]) func doWhileIsTheOnlyComplaint(_ loop: String) async throws {
        let errors = try await FigureProgramTests.run("x := 1\n" + loop).errors
        #expect(errors.count == 1 && errors.first?.readsWhile == true, "\(errors.map(\.message))")
        // A real error outside the loop stays on the list.
        let other = try await FigureProgramTests.run("x := 1\nx = = 2\n" + loop).errors
        #expect(other.contains { !$0.readsWhile && $0.message.contains("unexpected =") }, "\(other.map(\.message))")
    }

    /// The app's internal error (`SpawnError`) never reaches the learner, neither in the Playground
    /// nor in an exercise.
    @Test(.enabled(if: toolchain != nil)) func anotherPackageIsExplained() async throws {
        let code = "// Contas.\n\npackage util\n\nfunc Dobro(n int) int { return n * 2 }\n"
        let outcome = await GoRunner(toolchain: toolchain!, language: .pt).run(code)
        let error = try #require(outcome.errors.first)
        #expect(!outcome.ran && error.line == 3 && error.message == "package util is not a main package", "\(error)")
        #expect(ErrorGlossary.match(error.message, in: .en)?.id == "pacote-nao-main")
        // Code that doesn't compile is first told what keeps it from compiling.
        #expect(await GoRunner(toolchain: toolchain!, language: .pt).run("package util\n\nvar x int = \"a\"\n").errors.first?.message.contains("cannot use") == true)

        let exercise = try #require(course.exercise(id: "remover"))
        guard case .compileFailed(let errors) = await GoRunner(toolchain: toolchain!, language: .pt).test(exercise, code: code, course: course) else {
            Issue.record("devia ser recusado")
            return
        }
        #expect(errors.map(\.message) == ["package util is not a main package"] && errors[0].file == exercise.fileName)
    }

    @Test func noMessageCarriesTheTemporaryFolder() {
        let dir = URL(fileURLWithPath: "/var/folders/x/go/1")
        let raw = "package exercise: build constraints exclude all Go files in /private/var/folders/x/go/1\n/var/folders/x/go/1/main.go:9 +0x3c"
        let result = ProcessResult(status: 1, stdout: "", stderr: raw, timedOut: false, truncated: false, duration: .zero)
        #expect(TestOutput.withoutFolder(dir, result).stderr == "package exercise: build constraints exclude all Go files\nmain.go:9 +0x3c")
    }

    /// In the Playground and in the examples, the race comes already parsed ahead of the report,
    /// with the block's line numbers.
    @Test(.enabled(if: toolchain != nil)) func aRaceInAProgramIsRead() async throws {
        let example = GoLanguage().example(info: "go,corrida", body: "n := 0\nvar wg sync.WaitGroup\nfor range 50 {\n\twg.Go(func() { n++ })\n}\nwg.Wait()\nfmt.Println(n)")
        let runner = GoRunner(toolchain: toolchain!, language: .pt)
        let shown = try #require(await runner.run(example: example, course: course).finding)
        #expect(shown.location?.line == 4 && shown.message.contains("Linha 4: uma goroutine anônima criada em main"), "\(shown.message)")
        let played = try #require(await runner.run(Program(code: example.editable, fileName: "main.go")).finding)
        #expect(played.message.hasPrefix("Corrida de dados:") && played.location?.line != 4, "\(played.message)")
        #expect(await runner.run("package main\n\nfunc main() {}\n", race: true).finding == nil)
    }

    /// Two compared errors show up by their text; with the same text, by what tells them apart.
    @Test(.enabled(if: toolchain != nil), arguments: AppLanguage.allCases) func comparedErrorsShowTheirText(_ language: AppLanguage) async throws {
        let tests = """
        package main

        import (
        \t"errors"
        \t"testing"
        )

        var falhou = errors.New("falhou")

        // Nenhum
        func TestNenhum(t *testing.T) { check(t, "o erro", Faz(0), falhou) }

        // Outro
        func TestOutro(t *testing.T) { check(t, "o erro", Faz(1), falhou) }

        // Igual por fora
        func TestIgual(t *testing.T) { check(t, "o erro", Faz(2), falhou) }

        // Um tipo do aluno, com o ponteiro nil
        func TestTipado(t *testing.T) { check(t, "o erro", Faz(3), nil) }
        """
        let code = """
        package main

        import "errors"

        type Meu struct{ texto string }

        func (m *Meu) Error() string { return m.texto }

        func Faz(n int) error {
        \tswitch n {
        \tcase 0:
        \t\treturn nil
        \tcase 1:
        \t\treturn errors.New("a rede caiu")
        \tcase 2:
        \t\treturn &Meu{"falhou"}
        \t}
        \tvar m *Meu
        \treturn m
        }
        """
        let exercise = Exercise(id: "faz", chapter: "test", language: language, fileName: "faz.go", title: "Faz", concept: "", kind: .write, summary: "",
                                hints: [], starter: "", solution: "", testSource: tests, tests: GoLanguage.parseTests(tests), forbidden: [],
                                prediction: nil, data: [], options: [:])
        guard case .ran(let results, _) = await GoRunner(toolchain: toolchain!, language: language).test(exercise, code: code, course: course) else {
            Issue.record("did not run")
            return
        }
        #expect(results.map(\.obtained) == ["nil", "\"a rede caiu\"", "&Meu{texto:\"falhou\"}", "(*Meu)(nil)"])
        #expect(results.map(\.expected) == ["\"falhou\"", "\"falhou\"", "&errors.errorString{s:\"falhou\"}", "nil"])
    }
}
