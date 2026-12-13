import enum CodeCore.ShellWords
import LearnCore
import LearnUI
import SwiftUI
import ShellCore

/// O Rascunho: um script para experimentar livremente, com entrada padrão, argumentos e os
/// arquivos de exemplo do curso na pasta.
@MainActor
@Observable
final class Playground {
    @ObservationIgnored let progress: ProgressStore
    @ObservationIgnored weak var app: AppModel?

    private(set) var language: AppLanguage

    /// O nome do script na pasta e nas mensagens do bash.
    var fileName: String { language.t("playground.sh", "rascunho.sh") }

    static func starter(_ language: AppLanguage) -> String {
        language == .pt ? """
        #!/bin/bash
        # Os arquivos de exemplo do curso estão na pasta: experimente ls, grep, sort…
        nome=${1:-mundo}
        echo "Olá, $nome!"
        echo "Esta pasta tem $(ls | wc -l | tr -d ' ') arquivos."

        """ : """
        #!/bin/bash
        # The course's sample files are in the folder: try ls, grep, sort…
        name=${1:-world}
        echo "Hello, $name!"
        echo "This folder has $(ls | wc -l | tr -d ' ') files."

        """
    }

    var code: String {
        didSet { if code != oldValue { progress.playground = code } }
    }
    /// O que chega pela entrada padrão. Vazio: a entrada é `/dev/null`, e quem lê recebe o fim
    /// do arquivo na hora.
    var input: String {
        didSet { if input != oldValue { progress.playgroundInput = input } }
    }
    /// Os argumentos, numa linha, como no terminal: `"um arquivo.txt" -n 3`.
    var arguments: String {
        didSet { if arguments != oldValue { progress.playgroundArguments = arguments } }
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
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
    }

    /// Depois da troca de idioma: o que estava salvo no arquivo do outro idioma, ou o inicial dele.
    func reload(language: AppLanguage) {
        task?.cancel()
        self.language = language
        code = progress.playground ?? Self.starter(language)
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
        outcome = nil
        running = false
    }

    func run() {
        guard let app else { return }
        task?.cancel()
        running = true
        let code = self.code
        let stdin = input.isEmpty ? nil : input
        let args = ShellWords.split(arguments)
        let runner = app.runner
        let files = app.course.dataFiles
        ranCode = code
        task = Task {
            let result = await runner.run(code, fileName: fileName, stdin: stdin, arguments: args, files: files, lint: true)
            guard !Task.isCancelled else { return }
            outcome = result
            running = false
        }
    }

    /// Troca o código do Rascunho (por um exemplo de capítulo, por exemplo) e abre a tela.
    func open(_ source: String, input: String = "", arguments: String = "") {
        code = source
        self.input = input
        self.arguments = arguments
        outcome = nil
        app?.route = .playground
    }

    func reset() {
        task?.cancel()
        code = Self.starter(language)
        input = ""
        arguments = ""
        outcome = nil
        running = false
    }

    var marks: [LineMark] {
        guard let outcome, ranCode == code else { return [] }
        return outcome.diagnostics.compactMap { d in
            d.line(in: fileName).map { LineMark(line: $0, message: d.message, severity: d.level == .error ? .error : .warning) }
        }
    }

    /// Exemplos curtos para começar, no painel.
    struct Sample {
        let title: String
        let code: String
        var input = ""
        var arguments = ""
    }

    static func samples(_ language: AppLanguage) -> [Sample] {
        language == .pt ? portugueseSamples : englishSamples
    }

    static let englishSamples: [Sample] = [
        Sample(title: "Hello, world", code: starter(.en)),
        Sample(title: "Read lines from standard input", code: """
        #!/bin/bash
        # Each line typed in Input arrives here, one per turn of the loop.
        n=0
        while IFS= read -r line; do
          n=$((n + 1))
          printf '%2d: %s\\n' "$n" "$line"
        done
        echo "$n lines"

        """, input: "first line\n  indented line\nlast line\n"),
        Sample(title: "The most common words", code: """
        #!/bin/bash
        # One word per line, lowercase, counted and sorted by count.
        tr -cs '[:alpha:]' '\\n' < poem.txt |
          tr '[:upper:]' '[:lower:]' |
          sort | uniq -c | sort -rn | head -5

        """),
        Sample(title: "Busiest addresses in a log", code: """
        #!/bin/bash
        awk '{ print $1 }' access.log | sort | uniq -c | sort -rn | head -3

        """),
        Sample(title: "Arguments and exit status", code: """
        #!/bin/bash
        if [ $# -eq 0 ]; then
          echo "usage: $0 file..." >&2
          exit 2
        fi
        for f in "$@"; do
          if [ -f "$f" ]; then
            echo "$f: $(wc -l < "$f" | tr -d ' ') lines"
          else
            echo "$f: no such file" >&2
          fi
        done

        """, arguments: "poem.txt missing.txt"),
        Sample(title: "The unquoted variable", code: """
        #!/bin/bash
        file="my notes.txt"
        echo "some notes" > "$file"
        # Without quotes, the name splits in two: wc gets "my" and "notes.txt".
        wc -l $file
        wc -l "$file"

        """),
    ]

    static let portugueseSamples: [Sample] = [
        Sample(title: "Olá, mundo", code: starter(.pt)),
        Sample(title: "Ler linhas da entrada", code: """
        #!/bin/bash
        # Cada linha escrita em Entrada chega aqui, uma por volta do laço.
        n=0
        while IFS= read -r linha; do
          n=$((n + 1))
          printf '%2d: %s\\n' "$n" "$linha"
        done
        echo "$n linhas"

        """, input: "primeira linha\n  linha recuada\núltima linha\n"),
        Sample(title: "As palavras mais comuns", code: """
        #!/bin/bash
        # Uma palavra por linha, em minúsculas, contadas e em ordem de contagem.
        tr -cs '[:alpha:]' '\\n' < poema.txt |
          tr '[:upper:]' '[:lower:]' |
          sort | uniq -c | sort -rn | head -5

        """),
        Sample(title: "Os endereços que mais acessam", code: """
        #!/bin/bash
        awk '{ print $1 }' access.log | sort | uniq -c | sort -rn | head -3

        """),
        Sample(title: "Argumentos e código de saída", code: """
        #!/bin/bash
        if [ $# -eq 0 ]; then
          echo "uso: $0 arquivo..." >&2
          exit 2
        fi
        for f in "$@"; do
          if [ -f "$f" ]; then
            echo "$f: $(wc -l < "$f" | tr -d ' ') linhas"
          else
            echo "$f: não existe" >&2
          fi
        done

        """, arguments: "poema.txt sumiu.txt"),
        Sample(title: "A variável sem aspas", code: """
        #!/bin/bash
        arquivo="minhas notas.txt"
        echo "umas notas" > "$arquivo"
        # Sem aspas, o nome vira dois: o wc recebe "minhas" e "notas.txt".
        wc -l $arquivo
        wc -l "$arquivo"

        """),
    ]
}

struct PlaygroundView: View {
    @Environment(AppModel.self) private var app
    @State private var revealLine: LineReveal?
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var playground = app.playground
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $playground.code, marks: playground.marks, revealLine: revealLine) { playground.run() }
                    .frame(minHeight: 160, idealHeight: 400)
                    .background(Theme.panel)
                // Um contêiner fixo em volta da parte de baixo: quando o VSplitView via a segunda
                // metade trocar de tipo, o editor descia e deixava uma faixa vazia em cima.
                HSplitView {
                    inputPane(playground)
                        .frame(minWidth: 200, idealWidth: 260, maxWidth: 420)
                    VStack(spacing: 0) { output }
                        .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(minHeight: 180, idealHeight: 300)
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
                .accessibilityLabel(app.t("Run", "Executar"))
                .help(app.t("Run \(app.playground.fileName) with bash (⌘↩)", "Rodar \(app.playground.fileName) com o bash (⌘↩)"))
            }
        }
        .focusedSceneValue(\.exerciseMenu, playground.menu)
        .onChange(of: playground.outcome.map { $0.ran }) { _, ran in
            guard let ran else { return }
            AccessibilityNotification.Announcement(ran
                ? app.t("Script ran.", "Script executado.")
                : app.t("Syntax error.", "Erro de sintaxe.")).post()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText("\(app.playground.fileName) · bash \(app.shell?.shortVersion ?? "")", color: Theme.link)
                Text(app.t("Playground", "Rascunho")).font(Theme.screenTitle).foregroundStyle(Theme.text)
            }
            Spacer(minLength: 12)
            if app.playground.running {
                Pill(text: app.t("Running", "Rodando"), symbol: "circle.dotted")
            } else if let outcome = app.playground.outcome {
                if !outcome.ran {
                    Pill(text: app.t("Syntax error", "Erro de sintaxe"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else if let status = outcome.process?.status, status != 0 {
                    Pill(text: app.t("Status \(status)", "Código \(status)"), color: Theme.warn, symbol: "exclamationmark.circle")
                } else {
                    Pill(text: app.t("Status 0", "Código 0"), color: Theme.pass, symbol: "checkmark")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    /// Argumentos numa linha e a entrada padrão num editor simples.
    private func inputPane(_ playground: Playground) -> some View {
        @Bindable var playground = playground
        return VStack(alignment: .leading, spacing: 8) {
            LabelText(app.t("Arguments", "Argumentos"))
            TextField(app.t("none", "nenhum"), text: $playground.arguments)
                .font(.system(size: 12.5 * scale, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .help(app.t("What goes after the script's name, as in the terminal: $1, $2… Quotes group words.",
                            "O que vai depois do nome do script, como no terminal: $1, $2… Aspas juntam palavras."))
            LabelText(app.t("Input (stdin)", "Entrada (stdin)")).padding(.top, 4)
            TextEditor(text: $playground.input)
                .font(.system(size: 12.5 * scale, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
                .accessibilityLabel(app.t("Standard input", "Entrada padrão"))
            Text(app.playground.input.isEmpty
                 ? app.t("Empty: reading stdin gets end of file right away.", "Vazia: quem lê o stdin recebe o fim na hora.")
                 : app.t("Reaches the script through stdin.", "Chega ao script pela entrada padrão."))
                .font(.subheadline)
                .foregroundStyle(Theme.secondary)
                .lineLimit(2)
        }
        .padding(12)
    }

    @ViewBuilder private var output: some View {
        if let outcome = app.playground.outcome {
            ScrollView {
                RunOutput(outcome: outcome, fileName: app.playground.fileName) { revealLine = LineReveal(line: $0) }
                    .padding(14)
            }
            .opacity(app.playground.running ? 0.55 : 1)
        } else if app.playground.running {
            ProgressView(app.t("Running…", "Rodando…")).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EmptyState(symbol: "play.circle", title: app.t("Write and run", "Escreva e execute"),
                       text: app.t("Use Run (⌘↩). The script runs in a temporary folder with the course's sample files; what it prints shows up here.",
                                   "Use Executar (⌘↩). O script roda numa pasta temporária com os arquivos de exemplo do curso; o que ele imprimir aparece aqui."))
        }
    }
}

struct PlaygroundInspector: View {
    @Environment(AppModel.self) private var app
    @State private var pending: Playground.Sample?
    @State private var opened: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho")).font(Theme.panelTitle)
                    MarkdownText(text: app.t(
                        "A script of your own to try an idea, run a chapter example or provoke bash on purpose. Script, input and arguments are saved between launches.",
                        "Um script só seu para testar uma ideia, rodar um exemplo de capítulo ou provocar o bash de propósito. Script, entrada e argumentos ficam salvos entre uma abertura e outra."), size: 13.5)
                }
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Examples", "Exemplos")).padding(.bottom, 6)
                    ForEach(Playground.samples(app.language), id: \.title) { sample in
                        Button { load(sample) } label: {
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
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Files in the folder", "Arquivos na pasta")).padding(.bottom, 6)
                    ForEach(app.course.data) { file in
                        DataFileRow(file: file, open: opened == file.name) {
                            opened = opened == file.name ? nil : file.name
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it runs", "Como roda"))
                    MarkdownText(text: app.t("""
                    - With `/bin/bash` \(app.shell?.shortVersion ?? "3.2"), the one that comes with macOS, and the BSD tools in `/usr/bin`.
                    - In a new temporary folder each time, which is also `HOME`: `rm` there touches nothing of yours.
                    - `bash -n` checks the syntax first. \(shellcheckLine(en: true))
                    - The script is stopped after \(ShellRunner.runTimeLimit.components.seconds) s.
                    """, """
                    - Com o `/bin/bash` \(app.shell?.shortVersion ?? "3.2"), o que vem com o macOS, e as ferramentas BSD de `/usr/bin`.
                    - Numa pasta temporária nova a cada vez, que também é o `HOME`: um `rm` ali não toca em nada seu.
                    - O `bash -n` confere a sintaxe antes. \(shellcheckLine(en: false))
                    - O script é interrompido depois de \(ShellRunner.runTimeLimit.components.seconds) s.
                    """), size: 13)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .confirmationDialog(app.t("Replace the Playground script?", "Trocar o script do Rascunho?"), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button(app.t("Replace", "Trocar"), role: .destructive) {
                if let pending { app.playground.open(pending.code, input: pending.input, arguments: pending.arguments) }
                pending = nil
            }
        } message: {
            Text(app.t("What's in the editor is replaced by the example.", "O que está no editor dá lugar ao exemplo."))
        }
    }

    private func shellcheckLine(en: Bool) -> String {
        if let version = app.shell?.shellcheckVersion {
            return en ? "ShellCheck \(version) runs alongside, and what it flags shows up as a warning." : "O ShellCheck \(version) roda junto, e o que ele aponta aparece como aviso."
        }
        return en ? "With ShellCheck installed (`\(ShellInfo.shellcheckInstallCommand)`), its warnings show up too."
            : "Com o ShellCheck instalado (`\(ShellInfo.shellcheckInstallCommand)`), os avisos dele aparecem também."
    }

    private func load(_ sample: Playground.Sample) {
        let current = app.playground.code
        // Um exemplo, ou o código inicial, de qualquer um dos idiomas: trocar não perde nada.
        let isSample = AppLanguage.allCases.contains { language in
            current == Playground.starter(language) || Playground.samples(language).contains { $0.code == current }
        }
        if isSample { app.playground.open(sample.code, input: sample.input, arguments: sample.arguments) } else { pending = sample }
    }
}

/// Um arquivo de exemplo no painel: nome e tamanho, e as primeiras linhas ao abrir.
struct DataFileRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let file: DataFile
    let open: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(action: toggle) {
                HStack(spacing: 6) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.tertiary)
                        .frame(width: 12)
                    Text(file.name).font(.callout.monospaced()).foregroundStyle(Theme.prose)
                    Spacer()
                    Text(lang.t("\(file.lineCount) lines", "\(file.lineCount) linhas"))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(open ? lang.t("open", "aberto") : lang.t("closed", "fechado"))
            if open {
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(preview)
                        .font(.system(size: 11 * scale, design: .monospaced))
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                        .textSelection(.enabled)
                        .padding(8)
                }
                .background(Theme.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
        }
    }

    private var preview: String {
        let lines = file.content.split(separator: "\n", omittingEmptySubsequences: false)
        let shown = lines.prefix(12).joined(separator: "\n")
        return lines.count > 13 ? shown + "\n…" : shown.trimmingCharacters(in: .newlines)
    }
}
