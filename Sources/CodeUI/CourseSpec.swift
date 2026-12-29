import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// Um texto nos dois idiomas do app.
package struct Words: Sendable {
    let en: String
    let pt: String

    package init(_ en: String, _ pt: String) {
        self.en = en
        self.pt = pt
    }

    func callAsFunction(_ language: AppLanguage) -> String { language.t(en, pt) }
}

/// Como instalar a ferramenta, para a tela de quando ela falta.
package struct Install {
    /// Por que ela é necessária e como instalar; recebe a versão velha demais, se foi isso.
    package var explanation: (_ outdated: (any CodeToolchain)?) -> Words
    /// O comando para colar no Terminal, lido na hora: pode depender do que já está instalado.
    package var command: () -> String?
    /// A página do instalador oficial.
    package var page: URL?
    /// As pastas onde o app procurou.
    package var lookedIn: () -> [String]
    /// A linha do painel quando a versão encontrada é velha demais.
    package var tooOld: (any CodeToolchain) -> Words

    package init(explanation: @escaping ((any CodeToolchain)?) -> Words, command: @autoclosure @escaping () -> String? = nil, page: URL? = nil,
                 lookedIn: @escaping () -> [String], tooOld: @escaping (any CodeToolchain) -> Words = { _ in Words("", "") }) {
        self.explanation = explanation
        self.command = command
        self.page = page
        self.lookedIn = lookedIn
        self.tooOld = tooOld
    }
}

/// O que falta além da ferramenta da linguagem, quando ela foi achada mas sozinha não roda nada:
/// o rustc sem o `cc` das Command Line Tools.
package struct Prerequisite {
    package var title: Words
    /// A linha curta da barra lateral, debaixo do nome do curso.
    package var status: Words
    package var explanation: Words
    package var command: String

    package init(title: Words, status: Words, explanation: Words, command: String) {
        self.title = title
        self.status = status
        self.explanation = explanation
        self.command = command
    }
}

/// O que um curso de programação declara de seu para as telas comuns: a linguagem, os nomes da
/// ferramenta, o Rascunho e os textos em que um curso difere do outro. O resto das telas é igual
/// nos três. Os textos padrão são os de uma linguagem compilada (Rust e Go); o Shell troca quase
/// todos.
package struct CourseSpec {
    package let language: any CodeLanguage
    /// "Rust", "Go", "Shell", como a linguagem aparece nas frases ("O Rust não está instalado").
    package let name: String
    /// Quem roda o código, como aparece nas frases: "rustc", "Go", "bash".
    package let tool: String
    package let makePlayground: @MainActor (ProgressStore, AppLanguage) -> any CoursePlayground
    /// Os desenhos dos blocos ```` ```figure <id> ```` dos capítulos.
    package var figures: CourseFigures?
    package var install: Install

    // Visão geral e barra lateral.
    package var tagline: Words
    package var playgroundBlurb: Words
    package var howItWorks: Words
    /// O que vem sob o título "Guias a fundo", nos cursos que os têm.
    package var guidesSubtitle: Words?
    package var toolTitle = Words("The compiler", "O compilador")
    package var searching: Words
    package var notFound: Words
    package var missing: Words
    /// O que mais o painel da Visão geral mostra sobre a ferramenta (o ShellCheck do Shell).
    package var toolchainExtra: @MainActor (any CodeToolchain) -> AnyView = { _ in AnyView(EmptyView()) }
    /// Estados fingidos da ferramenta por argumento de lançamento, além do `-toolchain missing`.
    package var pretend: @MainActor (any CodeToolchain, LaunchOptions) -> ToolchainSearch? = { _, _ in nil }
    /// O que ainda falta para a ferramenta encontrada rodar alguma coisa, se faltar.
    package var prerequisite: @MainActor (any CodeToolchain) -> Prerequisite? = { _ in nil }
    package var helpLinks: [(title: Words, url: String)] = []
    /// O que Zerar o progresso apaga: "the code" ou "the scripts".
    package var resetWhat = Words("the code", "o código")

    // Capítulos e exemplos.
    package var examplesNote: (Course) -> Words
    /// "program" ou "script", em "O programa não imprimiu nada".
    package var program = Words("program", "programa")
    /// A dica do Executar de um exemplo, com e sem a ferramenta instalada.
    package var runExample = Words("Compile and run this example", "Compilar e rodar este exemplo")
    /// A nota de um exemplo que avisa de propósito.
    package var warnsNote: Words
    /// O que pode ter acontecido quando um programa passa do prazo.
    package var timeoutHint = Words("an endless loop?", "laço sem fim?")
    /// Mostra o código de saída mesmo quando é 0: no shell, ele é parte do que se aprende.
    package var showsZeroStatus = false

    // Exercícios.
    package var runTestsHelp = Words("Compile and run every test", "Compilar e rodar todos os testes")
    package var runningPill = Words("Compiling", "Compilando")
    package var testingProgress = Words("Compiling and testing…", "Compilando e testando…")
    package var testsIntro: Words
    /// O começo da frase quando o código usa uma palavra proibida: "O arquivo nem foi compilado".
    package var notEvenRun = Words("The file was not even compiled", "O arquivo nem foi compilado")
    package var rejectedPill = Words("Doesn't compile", "Não compila")
    package var rejectedSummary: (_ errors: Int) -> Words = { count in
        count == 1 ? Words("The file doesn't compile: 1 error.", "O arquivo não compila: 1 erro.")
            : Words("The file doesn't compile: \(count) errors.", "O arquivo não compila: \(count) erros.")
    }
    /// A explicação acima dos erros de uma rodada recusada; aceita Markdown em linha.
    package var rejectedIntro: (_ errors: [Diagnostic]) -> Words = { _ in
        Words("The compiler rejected the file, so the tests did not run. Start with the first error: the ones after it are often a consequence of it.",
              "O compilador recusou o arquivo, e os testes não rodaram. Comece pelo primeiro erro: os seguintes costumam ser consequência dele.")
    }
    package var testTimeoutHint = Words("Probably an endless loop: check the stopping condition of your loops.",
                                        "Provável laço sem fim: confira a condição de parada dos seus laços.")
    /// Os códigos curtos do texto não quebram nos espaços (`MarkdownText.joined`).
    package var joinsShortCode = true
    package var expectedLabel = Words("expected", "esperado")
    package var obtainedLabel = Words("actual", "obtido")
    package var printedLabel = Words("output", "saída")
    /// A palavra antes do nome da função de um teste: `fn`, `func`.
    package var functionKeyword = "fn"
    /// Como um teste de programa chama o script, na linha de comando mostrada: `bash conta.sh`.
    package var scriptRunner = "bash"
    /// O código de um exercício roda sozinho, e pode ir para o Rascunho.
    package var isProgram: (_ code: String) -> Bool = { $0.contains(/\b(fn|func)\s+main\s*\(/) }
    package var solutionNudge = Words("It will still be here later. A hint, or the compiler's message read carefully, is usually enough.",
                                      "Ela continua aqui depois. Uma dica, ou a mensagem do compilador lida com calma, costuma bastar.")
    package var predictQuestion: Words
    package var predictFirst = Words("Answer before you compile: the point is to predict.", "Responda antes de compilar: o ponto é prever.")

    package init(language: any CodeLanguage, name: String, tool: String, install: Install, tagline: Words, playgroundBlurb: Words,
                 howItWorks: Words, testsIntro: Words, warnsNote: Words, examplesNote: @escaping (Course) -> Words,
                 playground: @escaping @MainActor (ProgressStore, AppLanguage) -> any CoursePlayground) {
        self.language = language
        self.name = name
        self.tool = tool
        self.install = install
        self.tagline = tagline
        self.playgroundBlurb = playgroundBlurb
        self.howItWorks = howItWorks
        self.testsIntro = testsIntro
        self.warnsNote = warnsNote
        self.examplesNote = examplesNote
        makePlayground = playground
        searching = Words("Looking for \(tool)…", "Procurando o \(tool)…")
        notFound = Words("\(tool) not found", "\(tool) não encontrado")
        missing = Words("\(name) is not installed", "O \(name) não está instalado")
        predictQuestion = Words("What happens when \(tool) compiles and runs this program?",
                                "O que acontece quando o \(tool) compila e roda este programa?")
    }

    /// O verificador que roda antes dos testes (o `go vet`) recusou, e não o compilador: o código compila.
    private func onlyChecker(_ errors: [Diagnostic]) -> Bool {
        !errors.isEmpty && errors.allSatisfy { $0.source == .checker }
    }

    /// O arquivo do aluno compila, e quem não compila com ele é o de testes.
    private func onlyTests(_ errors: [Diagnostic]) -> Bool {
        !errors.isEmpty && errors.allSatisfy { $0.source == .tests }
    }

    func intro(forRejected errors: [Diagnostic]) -> Words {
        guard onlyTests(errors) else { return rejectedIntro(errors) }
        return Words("Your file compiles, but the tests can't use what it declares, so they did not run. Check the names, parameters and types in the instructions, and any implementation they ask for. Below is the line of the test that doesn't fit.",
                     "O seu arquivo compila, mas os testes não conseguem usar o que ele declara, e por isso não rodaram. Confira no enunciado os nomes, os parâmetros e os tipos, e as implementações que ele pede. Abaixo está a linha do teste que não combina.")
    }

    func pill(forRejected errors: [Diagnostic]) -> Words {
        if onlyTests(errors) { return Words("Doesn't fit the tests", "Não combina com os testes") }
        return onlyChecker(errors) ? Words("Likely bug", "Defeito provável") : rejectedPill
    }

    func summary(ofRejected diagnostics: [Diagnostic]) -> Words {
        let errors = diagnostics.filter { $0.level == .error }
        if onlyTests(errors) {
            return Words("The code compiles, but it doesn't fit what the tests expect.", "O código compila, mas não combina com o que os testes esperam.")
        }
        guard onlyChecker(errors) else { return rejectedSummary(errors.count) }
        return errors.count == 1
            ? Words("The code compiles, but has 1 likely bug: the tests did not run.", "O código compila, mas tem 1 defeito provável: os testes não rodaram.")
            : Words("The code compiles, but has \(errors.count) likely bugs: the tests did not run.",
                    "O código compila, mas tem \(errors.count) defeitos prováveis: os testes não rodaram.")
    }

    var id: CourseID { language.course }
    var brand: Color { id.color }
}
