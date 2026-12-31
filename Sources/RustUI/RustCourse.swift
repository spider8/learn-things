import CodeCore
import CodeUI
import LearnCore
import LearnUI
import RustCore

/// The Rust course inside Learn Things: the common screens of CodeUI, the rustc texts, and the
/// Playground with several files and Cargo.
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
                - Exercises and examples run on the rustc on your machine, offline once Rust is installed. Cargo projects in the Playground may need a connection to download dependencies, like Serde.
                """, """
                - Os capítulos explicam com exemplos que rodam na hora.
                - Cada exercício é um arquivo `.rs`: conserte o que não compila, ou escreva o que falta, até os testes passarem.
                - Os erros do compilador vêm com uma explicação em português para os mais comuns.
                - Exercícios e exemplos rodam no rustc da sua máquina, sem internet depois que o Rust está instalado. Projetos Cargo no Rascunho podem precisar de conexão para baixar dependências, como o Serde.
                """),
            testsIntro: Words("Use Run Tests (⌘↩). rustc compiles your file together with the tests; if it doesn't compile, the errors show up down here.",
                              "Use Testar (⌘↩). O rustc compila o seu arquivo junto com os testes; se não compilar, os erros aparecem aqui embaixo."),
            warnsNote: Words("This example compiles with a warning.", "Este exemplo compila com um aviso."),
            examplesNote: { _ in
                Words("Most Rust blocks have **Run**: the rustc on your machine compiles and runs them right there. The ones that fail to compile on purpose have **Compile** and show the error, which is the point. A few are illustrative snippets, just for reading. In prediction exercises, pick an answer and use **Answer**. To play with an example, open it in the Playground.",
                      "A maioria dos blocos de Rust tem **Executar**: o rustc da sua máquina compila e roda ali mesmo. Os que não compilam de propósito têm **Compilar** e mostram o erro, que é o assunto. Alguns são trechos ilustrativos, só para leitura. Nos exercícios de previsão, escolha uma resposta e use **Responder**. Para mexer num exemplo, abra-o no Rascunho.")
            },
            playground: { Playground(progress: $0, language: $1) })
        spec.notFound = Words("rustc not found", "rustc não encontrado")
        // Without the Command Line Tools rustc compiles, but the `cc` it calls to link the
        // executable is only the shim that opens Apple's installer: every example would fail.
        spec.prerequisite = { _ in
            SystemTools.hasDeveloperTools ? nil : Prerequisite(
                title: Words("Apple's Command Line Tools are missing", "Faltam as Command Line Tools da Apple"),
                status: Words("rustc found · no linker", "rustc achado · falta o linker"),
                explanation: Words("rustc is installed, but to turn compiled code into a program it calls cc, the linker in Apple's Command Line Tools, which this Mac doesn't have yet. Run the command in Terminal and confirm the installation macOS offers; it takes a few minutes. Then use Look Again.",
                                   "O rustc está instalado, mas para transformar o código compilado num programa ele chama o cc, o linker das Command Line Tools da Apple, que este Mac ainda não tem. Rode o comando no Terminal e confirme a instalação que o macOS oferece; leva alguns minutos. Depois use Procurar de novo."),
                command: SystemTools.developerToolsCommand)
        }
        spec.testTimeoutHint = Words("Probably an endless loop, or a computation that is too slow. Check the stopping condition of your `loop`, `while` and `for`. If there is no loop, see whether a recursive function never reaches its base case or repeats the same work many times.",
                                     "Provável laço sem fim, ou um cálculo lento demais. Confira a condição de parada dos seus `loop`, `while` e `for`. Se não há laço, veja se uma função recursiva nunca chega ao caso base ou refaz as mesmas contas muitas vezes.")
        spec.runningPill = Words("Compiling and running", "Compilando e rodando")
        spec.printedLabel = Words("println!", "println!")
        spec.helpLinks = [
            (Words("The Rust Programming Language", "The Rust Programming Language"), "https://doc.rust-lang.org/book/"),
            (Words("Standard Library Documentation", "Documentação da biblioteca padrão"), "https://doc.rust-lang.org/std/"),
            (Words("Compiler Error Index", "Índice de erros do compilador"), "https://doc.rust-lang.org/error_codes/error-index.html"),
        ]
        spec.figures = RustFigures.all
        return spec
    }
}
