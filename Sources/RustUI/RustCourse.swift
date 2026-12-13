import CodeCore
import CodeUI
import LearnCore
import LearnUI
import RustCore

/// O curso de Rust dentro do Learn Things: as telas comuns do CodeUI, os textos do rustc e o
/// Rascunho com vários arquivos e Cargo.
public enum RustCourse {
    public static let entry = CodeCourse.entry(.rust) { .rust }
}

extension CourseSpec {
    @MainActor static var rust: CourseSpec {
        var spec = CourseSpec(
            language: RustLanguage(), name: "Rust", tool: "rustc",
            install: Install(
                explanation: { _ in
                    Words("The examples and exercises use the rustc on your machine. The official installer, rustup, puts everything in ~/.cargo and ~/.rustup. In Terminal:",
                          "Os exemplos e os exercícios usam o rustc da sua máquina. O instalador oficial, o rustup, põe tudo em ~/.cargo e ~/.rustup. No Terminal:")
                },
                command: RustToolchain.installCommand,
                lookedIn: { RustToolchain.candidates().map { $0.deletingLastPathComponent().path } }),
            tagline: Words("Rust with the compiler at your side: every example runs, every exercise is graded by tests",
                           "Rust com o compilador ao lado: cada exemplo roda, cada exercício é corrigido por testes"),
            playgroundBlurb: Words("A main.rs of your own to try ideas, run examples and read the compiler's errors calmly.",
                                   "Um main.rs só seu para testar ideias, rodar exemplos e ler os erros do compilador com calma."),
            howItWorks: Words("""
                - The chapters explain with examples that run on the spot.
                - Each exercise is a `.rs` file: fix what doesn't compile, or write what is missing, until the tests pass.
                - The most common compiler errors come with a short plain-language explanation.
                - Everything runs on the rustc on your machine, with no internet.
                - English and Portuguese keep separate progress; switch in the Language menu.
                """, """
                - Os capítulos explicam com exemplos que rodam na hora.
                - Cada exercício é um arquivo `.rs`: conserte o que não compila, ou escreva o que falta, até os testes passarem.
                - Os erros do compilador vêm com uma explicação em português para os mais comuns.
                - Tudo roda no rustc da sua máquina, sem internet.
                - Português e inglês guardam progressos separados; troque no menu Idioma.
                """),
            testsIntro: Words("Use Run Tests (⌘↩). rustc compiles your file together with the tests; if it doesn't compile, the errors show up down here.",
                              "Use Testar (⌘↩). O rustc compila o seu arquivo junto com os testes; se não compilar, os erros aparecem aqui embaixo."),
            warnsNote: Words("This example compiles with a warning.", "Este exemplo compila com um aviso."),
            examplesNote: { _ in
                Words("Every Rust block has **Run**: the rustc on your machine compiles and runs it right there. The ones that fail to compile on purpose show the error, which is the point. To play with an example, open it in the Playground.",
                      "Cada bloco de Rust tem **Executar**: o rustc da sua máquina compila e roda ali mesmo. Os que não compilam de propósito mostram o erro, que é o assunto. Para mexer num exemplo, abra-o no Rascunho.")
            },
            playground: { Playground(progress: $0, language: $1) })
        spec.notFound = Words("rustc not found", "rustc não encontrado")
        spec.testTimeoutHint = Words("Probably an endless loop: check the stopping condition of your `loop`, `while` and `for`.",
                                     "Provável laço sem fim: confira a condição de parada dos seus `loop`, `while` e `for`.")
        spec.printedLabel = Words("println!", "println!")
        spec.helpLinks = [
            (Words("The Rust Programming Language", "The Rust Programming Language"), "https://doc.rust-lang.org/book/"),
            (Words("Standard Library Documentation", "Documentação da biblioteca padrão"), "https://doc.rust-lang.org/std/"),
            (Words("Compiler Error Index", "Índice de erros do compilador"), "https://doc.rust-lang.org/error_codes/error-index.html"),
        ]
        return spec
    }
}
