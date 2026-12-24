import Testing
import CodeCore
@testable import RustCore
import LearnCore

/// Os erros e os pânicos de um exemplo de capítulo apontam a linha do bloco como ele aparece,
/// e não a do programa montado, que ganha um `fn main() {` em cima e as linhas escondidas.
@Suite(.serialized) struct ExampleLines {
    private func run(_ body: String, info: String = "rust,compile_fail") async throws -> (CodeExample, RunOutcome) {
        let example = RustLanguage().example(info: info, body: body)
        let course = try RustLanguage().loadCourse(.pt)
        return (example, await RustRunner(toolchain: toolchain!).run(example: example, course: course))
    }

    @Test(.enabled(if: toolchain != nil)) func errorOnLineNIsReportedOnLineN() async throws {
        let (_, outcome) = try await run("let a = 1;\nlet b: String = a;\nprintln!(\"{b}\");")
        let error = try #require(outcome.errors.first)
        #expect(error.line == 2)
        #expect(error.rendered.contains("--> main.rs:2:"))
        #expect(error.rendered.contains("2 | let b: String = a;"))
        #expect(!error.rendered.contains("3 | let b"))
    }

    @Test(.enabled(if: toolchain != nil)) func hiddenLinesDoNotCount() async throws {
        let (_, outcome) = try await run("# let a = 1;\n# let c = 2;\nlet b: String = a + c;")
        let error = try #require(outcome.errors.first)
        #expect(error.line == 1)
        #expect(error.rendered.contains("--> main.rs:1:"))
    }

    /// Com `fn main` no bloco nada é acrescentado, e a linha já era a mesma.
    @Test(.enabled(if: toolchain != nil)) func aCompleteProgramKeepsItsLines() async throws {
        let (_, outcome) = try await run("fn main() {\n    let b: String = 1;\n}")
        #expect(try #require(outcome.errors.first).line == 2)
    }

    @Test(.enabled(if: toolchain != nil)) func panicPointsAtTheShownLine() async throws {
        let (_, outcome) = try await run("let v: Vec<i32> = Vec::new();\nlet x = v[3];\nprintln!(\"{x}\");", info: "rust,should_panic")
        let panic = try #require(outcome.panic)
        #expect(panic.location?.line == 2)
    }
}

/// O programa que um exemplo leva ao Rascunho e o texto do `rustc --explain`, como o aluno os lê.
@Suite struct ReadableText {
    @Test func anExampleWithoutMainIsIndentedInThePlayground() {
        let example = RustLanguage().example(info: "rust", body: "# let a = 1;\nif a > 0 {\n    println!(\"{a}\");\n}\n\nlet s = \"um\n  dois\";")
        #expect(example.editable == "fn main() {\n    let a = 1;\n    if a > 0 {\n        println!(\"{a}\");\n    }\n\n    let s = \"um\n  dois\";\n}\n")
        #expect(example.source.hasPrefix("fn main() {\nlet a = 1;\n"))
        let complete = RustLanguage().example(info: "rust", body: "fn main() {\n    println!();\n}")
        #expect(complete.editable == complete.source)
    }

    @Test func referenceLinksBecomeLinks() {
        let text = "by [shadowing] or [the Book][book], `v[0]`.\n\n```\nlet a = [shadowing];\n```\n\n[shadowing]: https://a.b/c#d\n[book]: https://a.b/e"
        #expect(Diagnostic.resolvingLinks(text) == "by [shadowing](https://a.b/c#d) or [the Book](https://a.b/e), `v[0]`.\n\n```\nlet a = [shadowing];\n```\n")
        #expect(Diagnostic.resolvingLinks("#[derive(Clone)]") == "#[derive(Clone)]")
    }

    @Test(arguments: AppLanguage.allCases)
    func commonErrorsHaveAnExplanation(_ language: AppLanguage) {
        for code in ["E0368", "E0621"] { #expect(ErrorGlossary.entry(code, in: language) != nil, "\(code)") }
    }
}
