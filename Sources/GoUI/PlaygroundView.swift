import LearnCore
import LearnUI
import SwiftUI
import GoCore

/// O Rascunho: um arquivo `main.go` para experimentar livremente.
@MainActor
@Observable
final class Playground {
    @ObservationIgnored let progress: ProgressStore
    @ObservationIgnored weak var app: AppModel?

    @ObservationIgnored private(set) var language: AppLanguage

    static func starter(_ language: AppLanguage) -> String {
        language == .pt ? """
        package main

        import "fmt"

        func main() {
        \tnome := "Gopher"
        \tidade := 16
        \tfmt.Printf("Olá, %s! Você tem %d anos.\\n", nome, idade)
        }

        """ : """
        package main

        import "fmt"

        func main() {
        \tname := "Gopher"
        \tage := 16
        \tfmt.Printf("Hello, %s! You are %d years old.\\n", name, age)
        }

        """
    }

    var code: String {
        didSet { if code != oldValue { progress.playground = code } }
    }
    private(set) var outcome: RunOutcome?
    private(set) var running = false
    /// O código da última execução, para as marcas do editor valerem só enquanto ele não muda.
    private var ranCode: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    init(progress: ProgressStore, language: AppLanguage) {
        self.progress = progress
        self.language = language
        code = progress.playground ?? Self.starter(language)
    }

    /// Depois da troca de idioma: o código salvo no arquivo do outro idioma, ou o inicial dele.
    func reload(language: AppLanguage) {
        task?.cancel()
        self.language = language
        code = progress.playground ?? Self.starter(language)
        outcome = nil
        running = false
    }

    func run() {
        guard let runner = app?.runner else { return }
        task?.cancel()
        running = true
        let code = self.code
        ranCode = code
        task = Task {
            let result = await runner.run(code)
            guard !Task.isCancelled else { return }
            outcome = result
            running = false
        }
    }

    /// Troca o código do Rascunho (por um exemplo de capítulo, por exemplo) e abre a tela.
    func open(_ source: String) {
        code = source
        outcome = nil
        app?.route = .playground
    }

    func reset() {
        task?.cancel()
        code = Self.starter(language)
        outcome = nil
        running = false
    }

    var marks: [LineMark] {
        guard let outcome, ranCode == code else { return [] }
        var marks = outcome.diagnostics.compactMap { d in
            d.line(in: "main.go").map { LineMark(line: $0, message: d.message, severity: d.level == .error ? .error : .warning) }
        }
        if let location = outcome.panic?.location, location.file == "main.go" {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? "", severity: .error))
        }
        return marks
    }

    /// Exemplos curtos para começar, no painel.
    static func samples(_ language: AppLanguage) -> [(title: String, code: String)] {
        language == .pt ? portugueseSamples : englishSamples
    }

    static let englishSamples: [(title: String, code: String)] = [
        ("Hello, world", starter(.en)),
        ("Goroutines and a channel", """
        package main

        import "fmt"

        func square(n int, out chan<- string) {
        \tout <- fmt.Sprintf("%d² = %d", n, n*n)
        }

        func main() {
        \tout := make(chan string)
        \tfor n := 1; n <= 5; n++ {
        \t\tgo square(n, out)
        \t}
        \t// The order changes from one run to the next: each goroutine finishes when it can.
        \tfor range 5 {
        \t\tfmt.Println(<-out)
        \t}
        }

        """),
        ("The append that shares memory", """
        package main

        import "fmt"

        func main() {
        \tbase := make([]int, 3, 10)
        \ta := append(base, 1)
        \tb := append(base, 2) // writes to the same position a used
        \tfmt.Println(a, b)
        \tfmt.Println(len(base), cap(base))
        }

        """),
        ("Errors as values", """
        package main

        import (
        \t"fmt"
        \t"strconv"
        )

        func main() {
        \tfor _, text := range []string{"42", "4x2", "-7"} {
        \t\tn, err := strconv.Atoi(text)
        \t\tif err != nil {
        \t\t\tfmt.Println("didn't work:", err)
        \t\t\tcontinue
        \t\t}
        \t\tfmt.Println("twice that is", n*2)
        \t}
        }

        """),
        ("A panic at run time", """
        package main

        import "fmt"

        func main() {
        \tscores := []int{10, 20, 30}
        \ti := len(scores)
        \tfmt.Println("the last one is", scores[i-1])
        \tfmt.Println("and after it comes", scores[i])
        }

        """),
    ]

    static let portugueseSamples: [(title: String, code: String)] = [
        ("Olá, mundo", starter(.pt)),
        ("Goroutines e um canal", """
        package main

        import "fmt"

        func quadrado(n int, saida chan<- string) {
        \tsaida <- fmt.Sprintf("%d² = %d", n, n*n)
        }

        func main() {
        \tsaida := make(chan string)
        \tfor n := 1; n <= 5; n++ {
        \t\tgo quadrado(n, saida)
        \t}
        \t// A ordem muda de uma execução para outra: cada goroutine termina quando dá.
        \tfor range 5 {
        \t\tfmt.Println(<-saida)
        \t}
        }

        """),
        ("O append que divide a memória", """
        package main

        import "fmt"

        func main() {
        \tbase := make([]int, 3, 10)
        \ta := append(base, 1)
        \tb := append(base, 2) // escreve na mesma posição que a usou
        \tfmt.Println(a, b)
        \tfmt.Println(len(base), cap(base))
        }

        """),
        ("Erro como valor", """
        package main

        import (
        \t"fmt"
        \t"strconv"
        )

        func main() {
        \tfor _, texto := range []string{"42", "4x2", "-7"} {
        \t\tn, err := strconv.Atoi(texto)
        \t\tif err != nil {
        \t\t\tfmt.Println("não deu:", err)
        \t\t\tcontinue
        \t\t}
        \t\tfmt.Println("o dobro é", n*2)
        \t}
        }

        """),
        ("Pânico em tempo de execução", """
        package main

        import "fmt"

        func main() {
        \tnotas := []int{10, 20, 30}
        \ti := len(notas)
        \tfmt.Println("a última é", notas[i-1])
        \tfmt.Println("e depois dela vem", notas[i])
        }

        """),
    ]
}

struct PlaygroundView: View {
    @Environment(AppModel.self) private var app
    @State private var revealLine: LineReveal?

    var body: some View {
        @Bindable var playground = app.playground
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $playground.code, marks: playground.marks, revealLine: revealLine) { playground.run() }
                    .frame(minHeight: 160, idealHeight: 420)
                    .background(Theme.panel)
                // Um contêiner fixo em volta da saída: quando o VSplitView via a segunda metade
                // trocar de tipo (estado vazio, progresso, resultado), o editor descia e deixava
                // uma faixa vazia em cima.
                VStack(spacing: 0) { output }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(minHeight: 160, idealHeight: 280)
            }
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button { playground.run() } label: {
                    HStack(spacing: 6) {
                        Label(app.t("Run", "Executar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⌘↩")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .disabled(app.runner == nil)
                .accessibilityLabel(app.t("Run", "Executar"))
                .help(app.t("Compile and run main.go (⌘↩)", "Compilar e rodar main.go (⌘↩)"))
            }
        }
        .focusedSceneValue(\.exerciseMenu, playground.menu)
        .onChange(of: playground.outcome.map { $0.compiled }) { _, compiled in
            guard let compiled else { return }
            AccessibilityNotification.Announcement(compiled
                ? app.t("Program ran.", "Programa executado.")
                : app.t("Did not compile.", "Não compilou.")).post()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText("main.go · go \(Toolchain.languageVersion)", color: Theme.link)
                Text(app.t("Playground", "Rascunho")).font(Theme.screenTitle).foregroundStyle(Theme.text)
            }
            Spacer(minLength: 12)
            if app.playground.running {
                Pill(text: app.t("Compiling", "Compilando"), symbol: "circle.dotted")
            } else if let outcome = app.playground.outcome {
                if !outcome.compiled {
                    Pill(text: app.t("Doesn't compile", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else if outcome.panic != nil {
                    Pill(text: app.t("Panic", "Pânico"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else {
                    Pill(text: app.t("Ran", "Executado"), color: Theme.pass, symbol: "checkmark")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    @ViewBuilder private var output: some View {
        if app.toolchainState.isMissing {
            ToolchainMissing()
        } else if let outcome = app.playground.outcome {
            ScrollView {
                RunOutput(outcome: outcome, fileName: "main.go") { revealLine = LineReveal(line: $0) }
                    .padding(14)
            }
            .opacity(app.playground.running ? 0.55 : 1)
        } else if app.playground.running {
            ProgressView(app.t("Compiling…", "Compilando…")).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EmptyState(symbol: "play.circle", title: app.t("Write and run", "Escreva e execute"),
                       text: app.t("Use Run (⌘↩). go compiles main.go and the output shows up here. Meanwhile, go vet looks for likely bugs.",
                                   "Use Executar (⌘↩). O go compila main.go e a saída aparece aqui. Em paralelo, o go vet procura defeitos prováveis."))
        }
    }
}

struct PlaygroundInspector: View {
    @Environment(AppModel.self) private var app
    @State private var pending: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho")).font(Theme.panelTitle)
                    MarkdownText(text: app.t(
                        "A single file, `package main` with `func main`, to try an idea, run a chapter example or provoke the compiler on purpose. The code is saved between launches.",
                        "Um arquivo só, `package main` com `func main`, para testar uma ideia, rodar um exemplo de capítulo ou provocar o compilador de propósito. O código fica salvo entre uma abertura e outra."), size: 13.5)
                }
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Examples", "Exemplos")).padding(.bottom, 6)
                    ForEach(Playground.samples(app.language), id: \.title) { sample in
                        Button { load(sample.code) } label: {
                            HStack {
                                Image(systemName: "doc.text").foregroundStyle(Theme.secondary)
                                Text(sample.title).foregroundStyle(Theme.prose)
                                Spacer()
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it runs", "Como roda"))
                    MarkdownText(text: app.t("""
                    - Built with `go build`, as in `go run`: an index past the slice and a `nil` pointer become a panic.
                    - `go vet` runs alongside; what it flags shows up as a warning, and the program runs anyway.
                    - Standard library only: no internet, no `go get`.
                    - No input: `os.Stdin` is empty.
                    - The program is stopped after \(GoRunner.runTimeLimit.components.seconds) s.
                    """, """
                    - Compilado com `go build`, como num `go run`: índice fora do slice e ponteiro `nil` viram pânico.
                    - O `go vet` roda junto; o que ele aponta aparece como aviso, e o programa roda assim mesmo.
                    - Só a biblioteca padrão: sem internet, nada de `go get`.
                    - Sem entrada: `os.Stdin` chega vazio.
                    - O programa é interrompido depois de \(GoRunner.runTimeLimit.components.seconds) s.
                    """), size: 13)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .confirmationDialog(app.t("Replace the Playground code?", "Trocar o código do Rascunho?"), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button(app.t("Replace", "Trocar"), role: .destructive) {
                if let pending { app.playground.open(pending) }
                pending = nil
            }
        } message: {
            Text(app.t("What's in the editor is replaced by the example.", "O que está no editor dá lugar ao exemplo."))
        }
    }

    private func load(_ code: String) {
        let current = app.playground.code
        // Um exemplo, ou o código inicial, de qualquer um dos idiomas: trocar não perde nada.
        let isSample = AppLanguage.allCases.contains { language in
            current == Playground.starter(language) || Playground.samples(language).contains { $0.code == current }
        }
        if isSample { app.playground.open(code) } else { pending = code }
    }
}
