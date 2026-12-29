import CodeCore
import CodeUI
import Foundation
import LearnCore
import LearnUI
import ShellCore
import SwiftUI

/// O curso de Shell dentro do Learn Things: as telas comuns do CodeUI, os textos do bash, o
/// ShellCheck no painel e um Rascunho com entrada padrão, argumentos e os arquivos de exemplo.
public enum ShellCourse {
    public static let entry = CodeCourse.entry(.shell) { .shell }
}

extension CourseSpec {
    @MainActor static var shell: CourseSpec {
        var spec = CourseSpec(
            language: ShellLanguage(), name: "Shell", tool: "bash",
            // O bash vem com o macOS: a falta dele só aparece com `-toolchain missing`.
            install: Install(explanation: { _ in
                Words("bash comes with macOS, at that path, and there is no separate installer. Without it, the chapters can still be read, but examples and exercises don't run. If the file is really gone, reinstalling macOS brings it back.",
                      "O bash vem com o macOS, nesse caminho, e não tem instalador à parte. Sem ele, dá para ler os capítulos, mas os exemplos e os exercícios não rodam. Se o arquivo sumiu mesmo, reinstalar o macOS o traz de volta.")
            }, command: nil, lookedIn: { [ShellToolchain.bash] }),
            tagline: Words("Shell scripting with bash at your side: every example runs, every exercise runs your script against its tests",
                           "Shell script com o bash ao lado: cada exemplo roda, cada exercício roda o seu script contra os testes"),
            playgroundBlurb: Words("A script of your own, with standard input, arguments and the sample files, to try ideas and read bash's errors calmly.",
                                   "Um script só seu, com entrada padrão, argumentos e os arquivos de exemplo, para testar ideias e ler os erros do bash com calma."),
            howItWorks: Words("""
                - The chapters explain with examples that run on the spot; the ones ending in a pipeline can be run stage by stage.
                - Each exercise is a script: fix it, write it or predict what it prints. Each test runs it with its own arguments, input and files.
                - The most common bash errors come with a short explanation.
                - After the course, the deep guides cover grep, sed, awk and the other text tools one by one.
                """, """
                - Os capítulos explicam com exemplos que rodam na hora; os que terminam num pipeline rodam etapa por etapa.
                - Cada exercício é um script: conserte, escreva ou preveja o que ele imprime. Cada teste roda o script com os seus argumentos, entrada e arquivos.
                - Os erros mais comuns do bash vêm com uma explicação em português.
                - Depois do curso, os guias a fundo tratam do grep, do sed, do awk e das outras ferramentas de texto, uma a uma.
                """),
            testsIntro: Words("Use Run Tests (⌘↩). Each test runs your script once, in a folder of its own, and compares what comes out with what was expected.",
                              "Use Testar (⌘↩). Cada teste roda o seu script uma vez, numa pasta própria, e compara o que sai com o que era esperado."),
            warnsNote: Words("ShellCheck complains about this example.", "O ShellCheck reclama deste exemplo."),
            examplesNote: { course in
                let files = course.data.map { "`\($0.name)`" }.joined(separator: ", ")
                return Words("Most shell blocks have **Run**: bash runs them right there, in a temporary folder with the course's sample files (\(files)); a block without it is only there to read. When a block ends in a pipeline, **Stages** shows what comes out after each command. To play with an example, open it in the Playground. In prediction exercises, you pick an answer and press **Answer**.",
                             "Quase todo bloco de shell tem **Executar**: o bash roda ali mesmo, numa pasta temporária com os arquivos de exemplo do curso (\(files)); um bloco sem ele é só para ler. Quando o bloco termina num pipeline, **Etapas** mostra o que sai depois de cada comando. Para mexer num exemplo, abra-o no Rascunho. Nos exercícios de previsão, você escolhe uma resposta e usa **Responder**.")
            },
            playground: { SingleFilePlayground(.shell, progress: $0, language: $1) })
        spec.guidesSubtitle = Words("One tool at a time, for searching, cutting, sorting and rewriting text: to read after the course, or to look things up.",
                                    "Uma ferramenta de cada vez, para buscar, recortar, ordenar e reescrever texto: para ler depois do curso, ou para consultar.")
        spec.toolTitle = Words("The shell", "O shell")
        spec.missing = Words("/bin/bash was not found", "O /bin/bash não foi encontrado")
        spec.searching = Words("Looking at bash…", "Olhando o bash…")
        spec.toolchainExtra = { toolchain in AnyView(ShellCheckStatus(toolchain: toolchain as? ShellToolchain)) }
        spec.pretend = { found, launch in
            // `-shellcheck missing`: o Rascunho como fica sem o ShellCheck.
            guard let shell = found as? ShellToolchain, launch.shellcheck == "missing" else { return nil }
            return .found(shell.withoutShellCheck)
        }
        spec.helpLinks = [
            (Words("Bash Reference Manual", "Manual de referência do bash"), "https://www.gnu.org/software/bash/manual/bash.html"),
            (Words("POSIX Shell Command Language", "A linguagem de comandos do shell POSIX"),
             "https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html"),
            (Words("ShellCheck Wiki", "ShellCheck Wiki"), "https://www.shellcheck.net/wiki/"),
            (Words("Greg's Wiki: Bash Pitfalls", "Greg's Wiki: Bash Pitfalls"), "https://mywiki.wooledge.org/BashPitfalls"),
        ]
        spec.resetWhat = Words("the scripts", "os scripts")
        spec.program = Words("script", "script")
        spec.runExample = Words("Run this example with bash, in a folder with the course's sample files",
                                "Rodar este exemplo com o bash, numa pasta com os arquivos de exemplo do curso")
        spec.timeoutHint = Words("an endless loop, or a command waiting for input?", "laço sem fim, ou um comando esperando entrada?")
        spec.showsZeroStatus = true
        spec.runTestsHelp = Words("Run the script once per test", "Rodar o script uma vez por teste")
        spec.runningPill = Words("Running", "Rodando")
        spec.testingProgress = Words("Running the tests…", "Rodando os testes…")
        spec.notEvenRun = Words("The script didn't even run", "O script nem rodou")
        spec.rejectedPill = Words("Syntax error", "Erro de sintaxe")
        spec.rejectedSummary = { _ in Words("Bash rejected the script's syntax: no test ran.", "O bash recusou a sintaxe do script: nenhum teste rodou.") }
        spec.rejectedIntro = { _ in
            Words("`bash -n` read the script before running it and rejected the syntax, so no test ran. Start with the first error: an unclosed `if` or quote often shows up lines later.",
                  "O `bash -n` leu o script antes de rodar e recusou a sintaxe, então nenhum teste rodou. Comece pelo primeiro erro: um `if` ou uma aspa sem fechar costuma aparecer linhas depois.")
        }
        spec.testTimeoutHint = Words("Probably an endless loop, or a `read` (or a `cat`, `grep`, `sort` with no file) waiting for input that never comes: when the test sends nothing, standard input is empty only if the script reads it until the end.",
                                     "Provável laço sem fim, ou um `read` (ou um `cat`, `grep`, `sort` sem arquivo) esperando uma entrada que não vem: quando o teste não manda nada, a entrada padrão só fica vazia se o script a ler até o fim.")
        spec.joinsShortCode = false
        spec.isProgram = { _ in true }
        spec.solutionNudge = Words("It will still be here later. A hint, or comparing what was expected with what came out, is usually enough.",
                                   "Ela continua aqui depois. Uma dica, ou comparar o que era esperado com o que saiu, costuma bastar.")
        spec.predictQuestion = Words("What happens when bash runs this script?", "O que acontece quando o bash roda este script?")
        spec.predictFirst = Words("Answer before you run it: the point is to predict.", "Responda antes de rodar: o ponto é prever.")
        spec.figures = ShellFigures.all
        return spec
    }
}

private let shellSamples = PlaygroundSamples(.shell)

extension PlaygroundSpec {
    @MainActor static var shell: PlaygroundSpec {
        var spec = PlaygroundSpec(
            fileName: { $0.t("playground.sh", "rascunho.sh") },
            samples: shellSamples,
            eyebrow: { app, file in "\(file) · bash \(app.toolchainState.toolchain.map { ($0 as? ShellToolchain)?.shortVersion ?? "" } ?? "")" },
            runHelp: { file in Words("Run \(file) with bash", "Rodar \(file) com o bash") },
            emptyText: Words("Use Run (⌘↩). The script runs in a temporary folder with the course's sample files; what it prints shows up here.",
                             "Use Executar (⌘↩). O script roda numa pasta temporária com os arquivos de exemplo do curso; o que ele imprimir aparece aqui."),
            intro: Words("A script of your own to try an idea, run a chapter example or provoke bash on purpose. Script, input and arguments are saved between launches.",
                         "Um script só seu para testar uma ideia, rodar um exemplo de capítulo ou provocar o bash de propósito. Script, entrada e argumentos ficam salvos entre uma abertura e outra."),
            howItRuns: { app in
                let shell = app.toolchainState.toolchain as? ShellToolchain
                let version = shell?.shortVersion ?? "3.2"
                let limit = ShellRunner.runTimeLimit.components.seconds
                let install = ShellToolchain.shellcheckInstallCommand
                let checkEN = shell?.shellcheckVersion.map { "ShellCheck \($0) runs alongside, and what it flags shows up as a warning." }
                    ?? "With ShellCheck installed (`\(install)`), its warnings show up too."
                let checkPT = shell?.shellcheckVersion.map { "O ShellCheck \($0) roda junto, e o que ele aponta aparece como aviso, em inglês, a única língua dele." }
                    ?? "Com o ShellCheck instalado (`\(install)`), os avisos dele aparecem também, em inglês."
                return Words("""
                    - With `/bin/bash` \(version), the one that comes with macOS, and the BSD tools in `/bin` and `/usr/bin`.
                    - In a new temporary folder each time, which is also `HOME`, and is deleted at the end: an `rm` on a plain name or on `~/…` stays inside it. Nothing fences the script in, though: a full path (`/Users/…`) or a `..` reaches your real files.
                    - `bash -n` checks the syntax first. \(checkEN)
                    - The script is stopped after \(limit) s.
                    """, """
                    - Com o `/bin/bash` \(version), o que vem com o macOS, e as ferramentas BSD de `/bin` e `/usr/bin`.
                    - Numa pasta temporária nova a cada vez, que também é o `HOME` e é apagada no fim: um `rm` num nome simples ou em `~/…` fica nela. Mas não há cerca: um caminho completo (`/Users/…`) ou um `..` alcança os seus arquivos de verdade.
                    - O `bash -n` confere a sintaxe antes. \(checkPT)
                    - O script é interrompido depois de \(limit) s.
                    """)
            })
        spec.takesInput = true
        spec.includesData = true
        spec.lint = true
        return spec
    }
}

/// O ShellCheck, se houver, abaixo do bash no painel da Visão geral.
private struct ShellCheckStatus: View {
    let toolchain: ShellToolchain?
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let version = toolchain?.shellcheckVersion, let path = toolchain?.shellcheck {
                Label("ShellCheck \(version)", systemImage: "checkmark.circle.fill")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.pass)
                Text(path.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
            } else {
                Label(lang.t("ShellCheck not found", "ShellCheck não encontrado"), systemImage: "minus.circle")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                let command = ShellToolchain.shellcheckInstallCommand
                Text(LocalizedStringKey(SystemTools.hasHomebrew
                    ? lang.t("Optional. It points out likely bugs in the Playground. Install it with `\(command)`.",
                             "Opcional. Ele aponta defeitos prováveis no Rascunho. Instale com `\(command)`.")
                    : lang.t("Optional. It points out likely bugs in the Playground. It comes through Homebrew (brew.sh): install Homebrew, then `\(command)`.",
                             "Opcional. Ele aponta defeitos prováveis no Rascunho. Vem pelo Homebrew (brew.sh): instale o Homebrew e depois `\(command)`.")))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
