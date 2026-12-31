import CodeCore
import CodeUI
import Foundation
import GoCore
import LearnCore
import LearnUI

/// The Go course inside Learn Things: the common CodeUI screens, the texts for `go` and `go vet`,
/// and a Playground with a single `main.go`.
public enum GoCourse {
    public static let entry = CodeCourse.entry(.go) { .go }
}

extension CourseSpec {
    @MainActor static var go: CourseSpec {
        var spec = CourseSpec(
            language: GoLanguage(), name: "Go", tool: "Go",
            install: Install(
                explanation: { outdated in
                    if let outdated {
                        let version = (outdated as? GoToolchain)?.shortVersion ?? outdated.title
                        return Words("The examples and exercises declare go \(GoToolchain.languageVersion) in go.mod, and Go \(version) rejects the module. Update it with Homebrew, or download the official installer from go.dev/dl, which puts Go in /usr/local/go.",
                                     "Os exemplos e os exercícios declaram go \(GoToolchain.languageVersion) no go.mod, e o Go \(version) recusa o módulo. Atualize pelo Homebrew, ou baixe o instalador oficial em go.dev/dl, que põe o Go em /usr/local/go.")
                    }
                    guard SystemTools.hasHomebrew else {
                        return Words("The examples and exercises use the go on your machine. Download the official installer from go.dev/dl: it puts Go in /usr/local/go, where the app looks.",
                                     "Os exemplos e os exercícios usam o go da sua máquina. Baixe o instalador oficial em go.dev/dl: ele põe o Go em /usr/local/go, onde o app procura.")
                    }
                    return Words("The examples and exercises use the go on your machine. Install it with Homebrew, in Terminal, or with the official installer from go.dev/dl, which puts Go in /usr/local/go.",
                                 "Os exemplos e os exercícios usam o go da sua máquina. Instale com o Homebrew, no Terminal, ou com o instalador oficial de go.dev/dl, que põe o Go em /usr/local/go.")
                },
                // Without Homebrew, `brew install go` would give "command not found": only the
                // installer stays.
                command: SystemTools.hasHomebrew ? GoToolchain.installCommand : nil,
                page: GoToolchain.downloadPage,
                lookedIn: { GoToolchain.candidates().map { $0.deletingLastPathComponent().path } },
                tooOld: { old in
                    let path = old.location.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                    return Words("Found \(path), but this course needs Go \(GoToolchain.languageVersion) or newer.",
                                 "Encontrei \(path), mas este curso precisa do Go \(GoToolchain.languageVersion) ou mais novo.")
                }),
            tagline: Words("Go with the compiler at your side: every example runs, every exercise is graded by go test",
                           "Go com o compilador ao lado: cada exemplo roda, cada exercício é corrigido pelo go test"),
            playgroundBlurb: Words("A main.go of your own to try ideas, run examples and read the compiler's errors calmly.",
                                   "Um main.go só seu para testar ideias, rodar exemplos e ler os erros do compilador com calma."),
            howItWorks: Words("""
                - The chapters explain with examples that run on the spot.
                - Each exercise is a `.go` file: fix what doesn't compile, or write what's missing, until `go test` passes.
                - The most common errors from the compiler and `go vet`, and the most common panics, come with a short explanation.
                - Everything runs on the Go on your machine, with no internet.
                """, """
                - Os capítulos explicam com exemplos que rodam na hora.
                - Cada exercício é um arquivo `.go`: conserte o que não compila, ou escreva o que falta, até o `go test` passar.
                - Os erros do compilador, do `go vet` e os pânicos mais comuns vêm com uma explicação em português.
                - Tudo roda no Go da sua máquina, sem internet.
                """),
            testsIntro: Words("Use Run Tests (⌘↩). `go test` compiles your file together with the tests; if it doesn't compile, the errors show up down here.",
                              "Use Testar (⌘↩). O `go test` compila o seu arquivo junto com os testes; se não compilar, os erros aparecem aqui embaixo."),
            warnsNote: Words("This example runs, but go vet complains.", "Este exemplo roda, mas o go vet reclama."),
            examplesNote: { _ in
                Words("Most Go blocks have **Run**: the go on your machine compiles and runs them right there. The ones that fail to compile on purpose have **Compile** and show the error, which is the point; snippets without a bar are just for reading. Prediction activities use **Answer**. To play with an example, open it in the Playground.",
                      "A maioria dos blocos de Go tem **Executar**: o go da sua máquina compila e roda ali mesmo. Os que não compilam de propósito têm **Compilar** e mostram o erro, que é o assunto; trechos sem barra são só para ler. As atividades de previsão usam **Responder**. Para mexer num exemplo, abra-o no Rascunho.")
            },
            playground: { SingleFilePlayground(.go, progress: $0, language: $1) })
        spec.guidesSubtitle = Words("What goes on behind your program: to read after the course, or when memory becomes a problem.",
                                    "O que acontece por trás do seu programa: para ler depois do curso, ou quando a memória virar um problema.")
        spec.searching = Words("Looking for go…", "Procurando o go…")
        spec.notFound = Words("go not found", "go não encontrado")
        spec.pretend = { found, launch in
            // `-toolchain old`: the Go that was found passes for too old, to see the warning.
            guard let go = found as? GoToolchain, launch.toolchain == "old" else { return nil }
            return .missing(outdated: GoToolchain(go: go.go, version: "go version go1.21.6 darwin/arm64"))
        }
        // A Go program compiles in tenths of a second and can run for 5 s: "Compilando" only held
        // at the start.
        spec.runningPill = Words("Compiling and running", "Compilando e rodando")
        spec.rejectedIntro = { errors in
            // `go test` runs `go vet` before running: when only it complained, the code compiles.
            if errors.allSatisfy({ $0.source == .checker }) {
                return Words("The code compiles, but `go vet`, which `go test` runs before the tests, found a likely bug. The tests only run once it is satisfied.",
                             "O código compila, mas o `go vet`, que o `go test` roda antes dos testes, achou um defeito provável. Os testes só rodam depois que ele fica satisfeito.")
            }
            return Words("The compiler rejected the file, so the tests did not run. Start with the first error: the ones after it are often a consequence of it.",
                         "O compilador recusou o arquivo, e os testes não rodaram. Comece pelo primeiro erro: os seguintes costumam ser consequência dele.")
        }
        spec.testTimeoutHint = Words("Probably an endless loop, a recursion that never stops or repeats too much work, or a goroutine waiting on a channel that never gets anything. Check the stop condition of your `for` loops and recursive calls, and who sends on each channel.",
                                     "Provável laço sem fim, recursão que nunca para ou refaz contas demais, ou uma goroutine esperando num canal que nunca recebe nada. Confira a condição de parada dos seus `for` e das chamadas recursivas, e quem envia em cada canal.")
        spec.expectedLabel = Words("want", "esperado")
        spec.obtainedLabel = Words("got", "obtido")
        spec.functionKeyword = "func"
        spec.helpLinks = [
            (Words("A Tour of Go", "Um Tour pelo Go"), "https://go.dev/tour/"),
            (Words("Effective Go", "Effective Go"), "https://go.dev/doc/effective_go"),
            (Words("Language Specification", "Especificação da linguagem"), "https://go.dev/ref/spec"),
            (Words("Standard Library Documentation", "Documentação da biblioteca padrão"), "https://pkg.go.dev/std"),
        ]
        spec.figures = GoFigures.all
        return spec
    }
}

private let goSamples = PlaygroundSamples(.go)

extension PlaygroundSpec {
    @MainActor static var go: PlaygroundSpec {
        PlaygroundSpec(
            fileName: { _ in "main.go" },
            samples: goSamples,
            eyebrow: { _, file in "\(file) · go.mod \(GoToolchain.languageVersion)" },
            runHelp: { file in Words("Compile and run \(file)", "Compilar e rodar \(file)") },
            emptyText: Words("Use Run (⌘↩). go compiles main.go and the output shows up here. Meanwhile, go vet looks for likely bugs.",
                             "Use Executar (⌘↩). O go compila main.go e a saída aparece aqui. Em paralelo, o go vet procura defeitos prováveis."),
            intro: Words("A single file, `package main` with `func main`, to try an idea, run a chapter example or provoke the compiler on purpose. The code is saved between launches.",
                         "Um arquivo só, `package main` com `func main`, para testar uma ideia, rodar um exemplo de capítulo ou provocar o compilador de propósito. O código fica salvo entre uma abertura e outra."),
            howItRuns: { _ in
                let limit = GoRunner.runTimeLimit.components.seconds
                return Words("""
                    - Built with `go build`, as in `go run`: an index past the slice and a `nil` pointer become a panic.
                    - `go vet` runs alongside; what it flags shows up as a warning, and the program runs anyway.
                    - To look for data races, make `// go run -race` the first line: the program then runs with the detector.
                    - Standard library only: no internet, no `go get`.
                    - No input: `os.Stdin` is empty.
                    - The program is stopped after \(limit) s.
                    """, """
                    - Compilado com `go build`, como num `go run`: índice fora da slice e ponteiro `nil` viram pânico.
                    - O `go vet` roda junto; o que ele aponta aparece como aviso, e o programa roda assim mesmo.
                    - Para procurar corridas de dados, ponha `// go run -race` na primeira linha: o programa passa a rodar com o detector.
                    - Só a biblioteca padrão: sem internet, nada de `go get`.
                    - Sem entrada: `os.Stdin` chega vazio.
                    - O programa é interrompido depois de \(limit) s.
                    """)
            })
    }
}
