import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// O que muda de um curso para outro no Rascunho de arquivo único.
package struct PlaygroundSpec {
    /// O nome do arquivo na pasta e nas mensagens: `main.go`, `playground.sh`.
    package var fileName: (AppLanguage) -> String
    /// Os exemplos do painel; o primeiro é o código com que o Rascunho abre.
    package var samples: PlaygroundSamples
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

    package init(fileName: @escaping (AppLanguage) -> String, samples: PlaygroundSamples,
                 eyebrow: @escaping @MainActor (CourseModel, String) -> String, runHelp: @escaping (String) -> Words,
                 emptyText: Words, intro: Words, howItRuns: @escaping @MainActor (CourseModel) -> Words) {
        self.fileName = fileName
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
    /// O que o programa recebe. A última linha ganha a quebra que falta: no Terminal ela viria do Enter, e sem ela o
    /// `while read` do bash perderia a linha calado.
    var stdin: String? {
        guard spec.takesInput, !input.isEmpty else { return nil }
        return input.hasSuffix("\n") ? input : input + "\n"
    }
    /// Os argumentos, numa linha, como no terminal: `"um arquivo.txt" -n 3`.
    var arguments: String {
        didSet { if arguments != oldValue { progress.playgroundArguments = arguments } }
    }
    private(set) var outcome: RunOutcome?
    private(set) var running = false
    /// O aluno parou a última execução; `outcome` tem o que o programa imprimiu até ali, se chegou a rodar.
    private(set) var stopped = false
    /// O código da última execução, para as marcas do editor valerem só enquanto ele não muda.
    private var ranCode: String?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var runs = 0
    @ObservationIgnored private var carrier: DraftCarrier

    package init(_ spec: PlaygroundSpec, progress: ProgressStore, language: AppLanguage) {
        self.spec = spec
        self.progress = progress
        self.language = language
        carrier = DraftCarrier(progress)
        code = progress.playground ?? spec.samples.starter(language)
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
    }

    package var screen: AnyView { AnyView(PlaygroundView().environment(self)) }
    package var inspector: AnyView { AnyView(PlaygroundInspector().environment(self)) }
    package var toolbarButtons: [ScreenButton] { [.named(app?.t("Run", "Executar") ?? "")] }

    package func reload(language: AppLanguage, carriesWork: Bool) {
        self.language = language
        let mine = (code, input, arguments), saved = progress.playground
        code = saved ?? spec.samples.starter(language)
        input = progress.playgroundInput ?? ""
        arguments = progress.playgroundArguments ?? ""
        if carriesWork, carrier.replaces(saved.map { _ in draft }, isExample: holdsOnlyAnExample, in: progress) {
            (code, input, arguments) = mine
            carrier.matched(draft, in: progress)
        } else {
            carrier.kept(in: progress)
        }
        forgetRun()
    }

    private var draft: String { [code, input, arguments].joined(separator: "\u{0}") }

    /// Esquece a última execução; uma em andamento é cancelada, e o que ela devolver não aparece.
    private func forgetRun() {
        task?.cancel()
        task = nil
        outcome = nil
        running = false
        stopped = false
    }

    /// Encerra o programa que está rodando, e só ele.
    func stop() {
        guard running else { return }
        stopped = true
        task?.cancel()
    }

    func run() {
        guard let app, let runner = app.runner else { return }
        forgetRun()
        running = true
        runs += 1
        let id = runs
        let program = Program(code: code, fileName: fileName, stdin: stdin,
                              arguments: spec.takesInput ? ShellWords.split(arguments) : [],
                              files: spec.includesData ? app.course.dataFiles : [:], lint: spec.lint)
        ranCode = code
        task = Task {
            let result = await runner.run(program)
            guard running, id == runs else { return }
            // O programa pode ter acabado sozinho antes de o Parar chegar a ele: aí o resultado é o dele.
            if let process = result.process, process.timedOut || process.status != 128 + SIGKILL { stopped = false }
            // Parado antes de rodar (ainda compilando), não há erro nem saída para mostrar.
            outcome = stopped && !result.ran ? nil : result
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
        if !holdsOnlyAnExample { carrier.gaveUp(in: progress) }
        code = source
        self.input = input
        self.arguments = arguments
        forgetRun()
        app?.route = .playground
    }

    package func reset() {
        code = spec.samples.starter(language)
        input = ""
        arguments = ""
        forgetRun()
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

    package var holdsOnlyAnExample: Bool {
        let samples = AppLanguage.allCases.flatMap(spec.samples.all)
        if samples.contains(where: { $0.code == code && $0.input == input && $0.arguments == arguments }) { return true }
        guard input.isEmpty, arguments.isEmpty else { return false }
        return code.isEmpty || samples.contains { $0.code == code } || app?.isChapterExample(code) == true
    }

    package var menu: MenuContent {
        MenuContent(title: language.t("Playground", "Rascunho"), items: [
            .init(language.t("Run", "Executar"), shortcut: .run) { self.run() },
            .init(language.t("Stop", "Parar"), shortcut: .stop, enabled: running) { self.stop() },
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
            AdaptiveSplit(.playground) {
                CodeEditor(text: $playground.code, language: EditorLanguage(app.engine), palette: CodePalette.editor,
                           marks: playground.marks, revealLine: revealLine, name: playground.fileName) { playground.run() }
                    .background(Theme.panel)
            } second: {
                if playground.spec.takesInput {
                    // Não um `HSplitView`: no macOS 26 ele começa na borda da janela, e a entrada
                    // ficava embaixo da barra lateral.
                    AdaptiveSplit(.playgroundInput, sideBySideFrom: 0, sideBySide: .init(0.3, ideal: 300 * min(scale, 1.4), minFirst: 180, minSecond: 260)) {
                        inputPane
                    } second: {
                        VStack(spacing: 0) { output }
                    }
                } else {
                    VStack(spacing: 0) { output }
                }
            }
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            if #available(macOS 26.1, *) { runAction.visibilityPriority(.high) } else { runAction }
        }
        .onChange(of: playground.outcome.map { $0.ran }) { _, ran in
            guard let ran, !playground.stopped else { return }
            AccessibilityNotification.Announcement(ran
                ? app.t("The \(app.spec.program(.en)) ran.", "O \(app.spec.program(.pt)) rodou.")
                : app.spec.rejectedPill(app.language) + ".").post()
        }
    }

    private var runAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            RunButton(running: playground.running, stopped: playground.stopped, disabled: app.runner == nil, missing: app.missingTool,
                      help: playground.spec.runHelp(playground.fileName)(app.language)) { playground.run() } stop: { playground.stop() }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                FileName(playground.spec.eyebrow(app, playground.fileName), color: app.spec.id.accessibleColor).lineLimit(1)
                Text(app.t("Playground", "Rascunho")).font(Theme.screenTitle(scale)).foregroundStyle(Theme.text)
            }
            Spacer(minLength: 12)
            if playground.running {
                Pill(text: app.spec.runningPill(app.language), symbol: "circle.dotted")
            } else if playground.stopped {
                Pill(text: app.t("Stopped", "Parado"), symbol: "stop.fill")
            } else if let outcome = playground.outcome {
                if !outcome.ran {
                    Pill(text: app.spec.rejectedPill(app.language), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
                } else if outcome.process?.stopped == true {
                    Pill(text: app.t("Stopped", "Interrompido"), color: Theme.warn, symbol: "hourglass")
                } else if outcome.panic != nil {
                    Pill(text: outcome.panic?.fatal == true ? app.t("Fatal error", "Erro fatal") : app.t("Panic", "Pânico"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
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
                .accessibilityLabel(app.t("Arguments", "Argumentos"))
                .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .help(app.t("What goes after the \(app.spec.program(.en))'s name, as in the terminal: $1, $2… Quotes group words.",
                            "O que vai depois do nome do \(app.spec.program(.pt)), como no terminal: $1, $2… Aspas juntam palavras."))
            LabelText(app.t("Input (stdin)", "Entrada (stdin)")).padding(.top, 4)
            TextEditor(text: $playground.input)
                .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.hairline))
                .accessibilityLabel(app.t("Standard input", "Entrada padrão"))
            Text(playground.input.isEmpty
                 ? app.t("Empty: reading stdin gets end of file right away.", "Vazia: quem lê o stdin recebe o fim na hora.")
                 : app.t("Reaches the \(app.spec.program(.en)) through stdin. The last line gets a line break even without Enter.",
                         "Chega ao \(app.spec.program(.pt)) pela entrada padrão. A última linha ganha a quebra mesmo sem Enter."))
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
    }

    @ViewBuilder private var output: some View {
        if app.toolchainState.isMissing {
            ToolchainMissing()
        } else if let outcome = playground.outcome {
            ScrollView {
                RunOutput(outcome: outcome, fileName: playground.fileName, stopped: playground.stopped) { revealLine = LineReveal(line: $0) }
                    .padding(20)
            }
        } else if playground.running {
            ProgressView(app.spec.runningPill(app.language) + "…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if playground.stopped {
            StoppedBeforeRunning()
        } else {
            EmptyState(symbol: "play.circle", title: app.t("Write and run", "Escreva e execute"),
                       text: playground.spec.emptyText(app.language))
        }
    }
}

private struct PlaygroundInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(SingleFilePlayground.self) private var playground
    @Environment(\.textScale) private var scale
    @State private var pending: PlaygroundSample?
    @State private var opened: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho")).font(Theme.panelTitle(scale)).foregroundStyle(Theme.text)
                    MarkdownText(text: playground.spec.intro(app.language), size: 13.5)
                }
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(app.t("Examples", "Exemplos")).padding(.bottom, 6)
                    ForEach(playground.spec.samples.all(in: app.language), id: \.title) { sample in
                        SampleLinkRow(title: sample.title) { load(sample) }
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
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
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
        if playground.holdsOnlyAnExample {
            playground.open(sample.code, input: sample.input, arguments: sample.arguments)
        } else {
            pending = sample
        }
    }
}

private struct SampleLinkRow: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.prose)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(hovering ? Theme.selection : Color.clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -8)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}
