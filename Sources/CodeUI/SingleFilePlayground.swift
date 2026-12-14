import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// Um exemplo curto para começar, no painel do Rascunho.
package struct PlaygroundSample: Sendable {
    let title: String
    let code: String
    var input = ""
    var arguments = ""

    package init(title: String, code: String, input: String = "", arguments: String = "") {
        self.title = title
        self.code = code
        self.input = input
        self.arguments = arguments
    }
}

/// O que muda de um curso para outro no Rascunho de arquivo único.
package struct PlaygroundSpec {
    /// O nome do arquivo na pasta e nas mensagens: `main.go`, `rascunho.sh`.
    package var fileName: (AppLanguage) -> String
    package var starter: (AppLanguage) -> String
    package var samples: (AppLanguage) -> [PlaygroundSample]
    /// Argumentos e entrada padrão, num painel ao lado da saída.
    package var takesInput = false
    /// Os arquivos de exemplo do curso vão para a pasta da rodada e aparecem no painel.
    package var includesData = false
    /// Passa também o verificador (o ShellCheck).
    package var lint = false
    /// A linha de cima do título: `main.go · go 1.25`.
    package var eyebrow: @MainActor (CourseModel, _ fileName: String) -> String
    package var runHelp: (_ fileName: String) -> Words
    package var emptyText: Words
    package var intro: Words
    /// "Como roda", no painel.
    package var howItRuns: @MainActor (CourseModel) -> Words

    package init(fileName: @escaping (AppLanguage) -> String, starter: @escaping (AppLanguage) -> String,
                 samples: @escaping (AppLanguage) -> [PlaygroundSample],
                 eyebrow: @escaping @MainActor (CourseModel, String) -> String, runHelp: @escaping (String) -> Words,
                 emptyText: Words, intro: Words, howItRuns: @escaping @MainActor (CourseModel) -> Words) {
        self.fileName = fileName
        self.starter = starter
        self.samples = samples
        self.eyebrow = eyebrow
        self.runHelp = runHelp
        self.emptyText = emptyText
        self.intro = intro
        self.howItRuns = howItRuns
    }
}

/// O Rascunho do Go e do Shell: um arquivo para experimentar livremente e, no Shell, entrada
/// padrão, argumentos e os arquivos de exemplo do curso na pasta.
@MainActor
@Observable
package final class SingleFilePlayground: CoursePlayground {
    @ObservationIgnored let progress: ProgressStore
    @ObservationIgnored package weak var app: CourseModel?
    @ObservationIgnored let spec: PlaygroundSpec

    private(set) var language: AppLanguage

    var fileName: String { spec.fileName(language) }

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

    package init(_ spec: PlaygroundSpec, progress: ProgressStore, language: AppLanguage) {
        self.spec = spec
        self.progress = progress
        self.language = language
        code = progress.playground ?? spec.starter(language)
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
    }

    package var screen: AnyView { AnyView(PlaygroundView().environment(self)) }
    package var inspector: AnyView { AnyView(PlaygroundInspector().environment(self)) }

    package func reload(language: AppLanguage) {
        task?.cancel()
        self.language = language
        code = progress.playground ?? spec.starter(language)
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
        outcome = nil
        running = false
    }

    func run() {
        guard let app, let runner = app.runner else { return }
        task?.cancel()
        running = true
        let program = Program(code: code, fileName: fileName, stdin: spec.takesInput && !input.isEmpty ? input : nil,
                              arguments: spec.takesInput ? ShellWords.split(arguments) : [],
                              files: spec.includesData ? app.course.dataFiles : [:], lint: spec.lint)
        ranCode = code
        task = Task {
            let result = await runner.run(program)
            guard !Task.isCancelled else { return }
            outcome = result
            running = false
        }
    }

    package func runAtLaunch(_ code: String?) {
        if let code { self.code = code }
        run()
    }

    package func open(_ source: String) { open(source, input: "", arguments: "") }

    /// Troca o código do Rascunho (por um exemplo de capítulo, por exemplo) e abre a tela.
    func open(_ source: String, input: String, arguments: String) {
        code = source
        self.input = input
        self.arguments = arguments
        outcome = nil
        app?.route = .playground
    }

    package func reset() {
        task?.cancel()
        code = spec.starter(language)
        input = ""
        arguments = ""
        outcome = nil
        running = false
    }

    var marks: [LineMark] {
        guard let outcome, ranCode == code else { return [] }
        var marks = outcome.diagnostics.compactMap { d in
            d.line(in: fileName).map { LineMark(line: $0, message: d.message, severity: d.level == .error ? .error : .warning) }
        }
        if let location = outcome.panic?.location, location.file == fileName {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? "", severity: .error))
        }
        return marks
    }

    /// Um exemplo, ou o código inicial, de qualquer um dos idiomas: trocar não perde nada.
    var holdsOnlyASample: Bool {
        AppLanguage.allCases.contains { language in
            code == spec.starter(language) || spec.samples(language).contains { $0.code == code }
        }
    }

    var menu: MenuContent {
        MenuContent(title: language.t("Playground", "Rascunho"), items: [
            .init(language.t("Run", "Executar"), shortcut: .run) { self.run() },
        ])
    }
}

private struct PlaygroundView: View {
    @Environment(CourseModel.self) private var app
    @Environment(SingleFilePlayground.self) private var playground
    @State private var revealLine: LineReveal?
    @Environment(\.textScale) private var scale

    var body: some View {
        @Bindable var playground = playground
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $playground.code, language: EditorLanguage(app.engine), palette: CodePalette.editor,
                           marks: playground.marks, revealLine: revealLine) { playground.run() }
                    .frame(minHeight: 160, idealHeight: 400)
                    .background(Theme.panel)
                // Um contêiner fixo em volta da parte de baixo: quando o VSplitView via a segunda
                // metade trocar de tipo, o editor descia e deixava uma faixa vazia em cima.
                Group {
                    if playground.spec.takesInput {
                        HSplitView {
                            inputPane
                                .frame(minWidth: 200, idealWidth: 260, maxWidth: 420)
                            VStack(spacing: 0) { output }
                                .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
                        }
                    } else {
                        VStack(spacing: 0) { output }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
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
                .disabled(app.runner == nil)
                .accessibilityLabel(app.t("Run", "Executar"))
                .help(playground.spec.runHelp(playground.fileName)(app.language) + " (⌘↩)")
            }
        }
        .focusedSceneValue(\.exerciseMenu, playground.menu)
        .onChange(of: playground.outcome.map { $0.ran }) { _, ran in
            guard let ran else { return }
            AccessibilityNotification.Announcement(ran
                ? app.t("The \(app.spec.program(.en)) ran.", "O \(app.spec.program(.pt)) rodou.")
                : app.spec.rejectedPill(app.language) + ".").post()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                LabelText(playground.spec.eyebrow(app, playground.fileName), color: Theme.link)
                Text(app.t("Playground", "Rascunho")).font(Theme.screenTitle).foregroundStyle(Theme.text)
            }
            Spacer(minLength: 12)
            if playground.running {
                Pill(text: app.spec.runningPill(app.language), symbol: "circle.dotted")
            } else if let outcome = playground.outcome {
                if !outcome.ran {
                    Pill(text: app.spec.rejectedPill(app.language), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else if outcome.panic != nil {
                    Pill(text: app.t("Panic", "Pânico"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else if let status = outcome.process?.status, status != 0 {
                    Pill(text: app.t("Status \(status)", "Código \(status)"), color: Theme.warn, symbol: "exclamationmark.circle")
                } else if app.spec.showsZeroStatus {
                    Pill(text: app.t("Status 0", "Código 0"), color: Theme.pass, symbol: "checkmark")
                } else {
                    Pill(text: app.t("Ran", "Executado"), color: Theme.pass, symbol: "checkmark")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    /// Argumentos numa linha e a entrada padrão num editor simples.
    private var inputPane: some View {
        @Bindable var playground = playground
        return VStack(alignment: .leading, spacing: 8) {
            LabelText(app.t("Arguments", "Argumentos"))
            TextField(app.t("none", "nenhum"), text: $playground.arguments)
                .font(.system(size: 12.5 * scale, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .help(app.t("What goes after the \(app.spec.program(.en))'s name, as in the terminal: $1, $2… Quotes group words.",
                            "O que vai depois do nome do \(app.spec.program(.pt)), como no terminal: $1, $2… Aspas juntam palavras."))
            LabelText(app.t("Input (stdin)", "Entrada (stdin)")).padding(.top, 4)
            TextEditor(text: $playground.input)
                .font(.system(size: 12.5 * scale, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
                .accessibilityLabel(app.t("Standard input", "Entrada padrão"))
            Text(playground.input.isEmpty
                 ? app.t("Empty: reading stdin gets end of file right away.", "Vazia: quem lê o stdin recebe o fim na hora.")
                 : app.t("Reaches the \(app.spec.program(.en)) through stdin.", "Chega ao \(app.spec.program(.pt)) pela entrada padrão."))
                .font(.subheadline)
                .foregroundStyle(Theme.secondary)
                .lineLimit(2)
        }
        .padding(12)
    }

    @ViewBuilder private var output: some View {
        if app.toolchainState.isMissing {
            ToolchainMissing()
        } else if let outcome = playground.outcome {
            ScrollView {
                RunOutput(outcome: outcome, fileName: playground.fileName) { revealLine = LineReveal(line: $0) }
                    .padding(14)
            }
            .opacity(playground.running ? 0.55 : 1)
        } else if playground.running {
            ProgressView(app.spec.runningPill(app.language) + "…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EmptyState(symbol: "play.circle", title: app.t("Write and run", "Escreva e execute"),
                       text: playground.spec.emptyText(app.language))
        }
    }
}

private struct PlaygroundInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(SingleFilePlayground.self) private var playground
    @State private var pending: PlaygroundSample?
    @State private var opened: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho")).font(Theme.panelTitle)
                    MarkdownText(text: playground.spec.intro(app.language), size: 13.5)
                }
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Examples", "Exemplos")).padding(.bottom, 6)
                    ForEach(playground.spec.samples(app.language), id: \.title) { sample in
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
                if playground.spec.includesData, !app.course.data.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        LabelText(app.t("Files in the folder", "Arquivos na pasta")).padding(.bottom, 6)
                        ForEach(app.course.data) { file in
                            DataFileRow(file: file, open: opened == file.name) {
                                opened = opened == file.name ? nil : file.name
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it runs", "Como roda"))
                    MarkdownText(text: playground.spec.howItRuns(app)(app.language), size: 13)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .confirmationDialog(app.t("Replace the Playground code?", "Trocar o código do Rascunho?"),
                            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button(app.t("Replace", "Trocar"), role: .destructive) {
                if let pending { playground.open(pending.code, input: pending.input, arguments: pending.arguments) }
                pending = nil
            }
        } message: {
            Text(app.t("What's in the editor is replaced by the example.", "O que está no editor dá lugar ao exemplo."))
        }
    }

    private func load(_ sample: PlaygroundSample) {
        if playground.holdsOnlyASample {
            playground.open(sample.code, input: sample.input, arguments: sample.arguments)
        } else {
            pending = sample
        }
    }
}
