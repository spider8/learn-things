import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// A text in the app's two languages.
package struct Words: Sendable {
    let en: String
    let pt: String

    package init(_ en: String, _ pt: String) {
        self.en = en
        self.pt = pt
    }

    func callAsFunction(_ language: AppLanguage) -> String { language.t(en, pt) }
}

/// How to install the tool, for the screen shown when it is missing.
package struct Install {
    /// Why it is needed and how to install it; receives the version that is too old, if that was it.
    package var explanation: (_ outdated: (any CodeToolchain)?) -> Words
    /// The command to paste into Terminal, read on the spot: it may depend on what is already installed.
    package var command: () -> String?
    /// The official installer's page.
    package var page: URL?
    /// The folders where the app looked.
    package var lookedIn: () -> [String]
    /// The panel's line when the version found is too old.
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

/// What is missing beyond the language's tool, when it was found but runs nothing on its own: rustc
/// without the `cc` of the Command Line Tools.
package struct Prerequisite {
    package var title: Words
    /// The sidebar's short line, under the course name.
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

/// What a programming course declares of its own for the common screens: the language, the tool's
/// names, the Playground, and the texts where one course differs from another. The rest of the
/// screens is the same in all three. The default texts are those of a compiled language (Rust and
/// Go); Shell replaces almost all of them.
package struct CourseSpec {
    package let language: any CodeLanguage
    /// "Rust", "Go", "Shell", as the language shows in sentences ("Rust is not installed").
    package let name: String
    /// Whoever runs the code, as it shows in sentences: "rustc", "Go", "bash".
    package let tool: String
    package let makePlayground: @MainActor (ProgressStore, AppLanguage) -> any CoursePlayground
    /// The drawings of the chapters' ```` ```figure <id> ```` blocks.
    package var figures: CourseFigures?
    package var install: Install

    // Overview and sidebar.
    package var tagline: Words
    package var playgroundBlurb: Words
    package var howItWorks: Words
    /// What goes under the "Deep guides" title, in the courses that have them.
    package var guidesSubtitle: Words?
    package var toolTitle = Words("The compiler", "O compilador")
    package var searching: Words
    package var notFound: Words
    package var missing: Words
    /// What else the Overview panel shows about the tool (Shell's ShellCheck).
    package var toolchainExtra: @MainActor (any CodeToolchain) -> AnyView = { _ in AnyView(EmptyView()) }
    /// Pretend tool states by launch argument, beyond `-toolchain missing`.
    package var pretend: @MainActor (any CodeToolchain, LaunchOptions) -> ToolchainSearch? = { _, _ in nil }
    /// What is still missing for the found tool to run anything, if something is.
    package var prerequisite: @MainActor (any CodeToolchain) -> Prerequisite? = { _ in nil }
    package var helpLinks: [(title: Words, url: String)] = []
    /// What Reset progress deletes: "the code" or "the scripts".
    package var resetWhat = Words("the code", "o código")

    // Chapters and examples.
    package var examplesNote: (Course) -> Words
    /// "program" or "script", in "The program printed nothing".
    package var program = Words("program", "programa")
    /// The tooltip of an example's Run, with and without the tool installed.
    package var runExample = Words("Compile and run this example", "Compilar e rodar este exemplo")
    /// The note of an example that warns on purpose.
    package var warnsNote: Words
    /// What may have happened when a program times out.
    package var timeoutHint = Words("an endless loop?", "laço sem fim?")
    /// Shows the exit status even when it is 0: in shell, it is part of what one learns.
    package var showsZeroStatus = false

    // Exercises.
    package var runTestsHelp = Words("Compile and run every test", "Compilar e rodar todos os testes")
    package var runningPill = Words("Compiling", "Compilando")
    package var testingProgress = Words("Compiling and testing…", "Compilando e testando…")
    package var testsIntro: Words
    /// The start of the sentence when the code uses a forbidden word: "O arquivo nem foi compilado".
    package var notEvenRun = Words("The file was not even compiled", "O arquivo nem foi compilado")
    package var rejectedPill = Words("Doesn't compile", "Não compila")
    package var rejectedSummary: (_ errors: Int) -> Words = { count in
        count == 1 ? Words("The file doesn't compile: 1 error.", "O arquivo não compila: 1 erro.")
            : Words("The file doesn't compile: \(count) errors.", "O arquivo não compila: \(count) erros.")
    }
    /// The explanation above the errors of a refused run; accepts inline Markdown.
    package var rejectedIntro: (_ errors: [Diagnostic]) -> Words = { _ in
        Words("The compiler rejected the file, so the tests did not run. Start with the first error: the ones after it are often a consequence of it.",
              "O compilador recusou o arquivo, e os testes não rodaram. Comece pelo primeiro erro: os seguintes costumam ser consequência dele.")
    }
    package var testTimeoutHint = Words("Probably an endless loop: check the stopping condition of your loops.",
                                        "Provável laço sem fim: confira a condição de parada dos seus laços.")
    /// The short codes in the text don't break at spaces (`MarkdownText.joined`).
    package var joinsShortCode = true
    package var expectedLabel = Words("expected", "esperado")
    package var obtainedLabel = Words("actual", "obtido")
    package var printedLabel = Words("output", "saída")
    /// The word before a test's function name: `fn`, `func`.
    package var functionKeyword = "fn"
    /// How a program test calls the script, on the command line shown: `bash conta.sh`.
    package var scriptRunner = "bash"
    /// An exercise's code runs on its own, and can go to the Playground.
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

    /// The checker that runs before the tests (`go vet`) refused, not the compiler: the code compiles.
    private func onlyChecker(_ errors: [Diagnostic]) -> Bool {
        !errors.isEmpty && errors.allSatisfy { $0.source == .checker }
    }

    /// The learner's file compiles, and what doesn't compile with it is the test file.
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
