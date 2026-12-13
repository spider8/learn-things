import AppKit
import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// O Rascunho: um ou vários arquivos Rust, entrada padrão (`stdin`), Depuração/Release e suporte a Cargo.
@MainActor
@Observable
final class Playground {
    @ObservationIgnored let progress: ProgressStore
    @ObservationIgnored weak var app: AppModel?
    @ObservationIgnored private(set) var language: AppLanguage

    static func starter(_ language: AppLanguage) -> String {
        PlaygroundExperiment.starter(language)
    }

    var workspace: PlaygroundWorkspace {
        didSet {
            if workspace != oldValue {
                progress.playgroundWorkspace = workspace
            }
        }
    }

    /// Código do arquivo aberto na aba ativa.
    var code: String {
        get { workspace.activeCode }
        set {
            guard newValue != workspace.activeCode else { return }
            workspace.activeCode = newValue
        }
    }

    /// Entrada padrão enviada ao programa quando executado.
    var stdin: String {
        get { workspace.stdin }
        set {
            guard newValue != workspace.stdin else { return }
            workspace.stdin = newValue
        }
    }

    var engine: PlaygroundEngine {
        get { workspace.engine }
        set {
            guard newValue != workspace.engine else { return }
            var next = workspace
            next.engine = newValue
            if newValue == .cargo {
                next.ensureCargoManifest()
            } else if let idx = next.files.firstIndex(where: { $0.name == "Cargo.toml" }),
                      next.files[idx].content == PlaygroundWorkspace.defaultCargoToml {
                next.files.remove(at: idx)
                if next.activeFile == "Cargo.toml" { next.activeFile = "main.rs" }
            }
            workspace = next
        }
    }

    var profile: BuildProfile {
        get { workspace.profile }
        set {
            guard newValue != workspace.profile else { return }
            workspace.profile = newValue
        }
    }

    private(set) var outcome: RunOutcome?
    private(set) var running = false
    private(set) var lastRunWasTest = false
    /// Snapshot dos arquivos da última execução, para as marcas do editor valerem só enquanto não mudam.
    private var ranFiles: [PlaygroundFile]?
    @ObservationIgnored private var task: Task<Void, Never>?

    init(progress: ProgressStore, language: AppLanguage) {
        self.progress = progress
        self.language = language
        workspace = Self.loadInitial(from: progress, language: language)
    }

    private static func loadInitial(from progress: ProgressStore, language: AppLanguage) -> PlaygroundWorkspace {
        if let saved = progress.playgroundWorkspace, !saved.files.isEmpty {
            return saved
        }
        return .single(progress.playground ?? starter(language))
    }

    /// Depois da troca de idioma: o projeto salvo do outro idioma, ou o inicial dele.
    func reload(language: AppLanguage) {
        task?.cancel()
        self.language = language
        workspace = Self.loadInitial(from: progress, language: language)
        outcome = nil
        running = false
    }

    func run() {
        execute(test: false)
    }

    func runTests() {
        execute(test: true)
    }

    func runClippy() {
        guard let runner = app?.runner else { return }
        task?.cancel()
        running = true
        lastRunWasTest = false
        let snapshot = workspace
        ranFiles = snapshot.files
        task = Task {
            let result = await runner.clippy(snapshot)
            guard !Task.isCancelled else { return }
            outcome = result
            running = false
        }
    }

    func formatActiveFile() async -> String? {
        guard let runner = app?.runner, workspace.activeFile.hasSuffix(".rs") else { return nil }
        switch await runner.format(code) {
        case .formatted(let formatted):
            code = formatted
            return nil
        case .failed(let message):
            return message
        }
    }

    private func execute(test: Bool) {
        guard let runner = app?.runner else { return }
        task?.cancel()
        running = true
        lastRunWasTest = test
        let snapshot = workspace
        ranFiles = snapshot.files
        task = Task {
            let result = await runner.runProject(snapshot, test: test)
            guard !Task.isCancelled else { return }
            outcome = result
            running = false
        }
    }

    /// Troca o código do Rascunho por um exemplo de arquivo único e abre a tela.
    func open(_ source: String) {
        open(.single(source))
    }

    /// Abre um projeto completo (experimento com vários arquivos, stdin, Cargo ou perfil) no Rascunho.
    func open(_ next: PlaygroundWorkspace) {
        task?.cancel()
        workspace = next
        outcome = nil
        running = false
        app?.route = .playground
    }

    func reset() {
        task?.cancel()
        workspace = .single(Self.starter(language))
        outcome = nil
        running = false
    }

    func selectFile(_ name: String) {
        guard workspace.files.contains(where: { $0.name == name }) else { return }
        workspace.activeFile = name
    }

    /// Cria um novo módulo `.rs` no Rascunho e muda para ele. Devolve `false` se o nome for inválido ou repetido.
    @discardableResult
    func addFile(named raw: String) -> Bool {
        guard let name = PlaygroundWorkspace.sanitizeModuleFileName(raw),
              !workspace.files.contains(where: { $0.name == name }) else { return false }
        let modName = String(name.dropLast(3))
        let content = language == .pt ? """
        // Importe no main.rs com `mod \(modName);`

        pub fn saudacao(nome: &str) -> String {
            format!("Olá de \(modName), {nome}!")
        }

        """ : """
        // Import in main.rs with `mod \(modName);`

        pub fn greeting(name: &str) -> String {
            format!("Hello from \(modName), {name}!")
        }

        """
        var next = workspace
        if let tomlIdx = next.files.firstIndex(where: { $0.name == "Cargo.toml" }) {
            next.files.insert(PlaygroundFile(name: name, content: content), at: tomlIdx)
        } else {
            next.files.append(PlaygroundFile(name: name, content: content))
        }
        next.activeFile = name
        workspace = next
        return true
    }

    func canRemoveFile(_ name: String) -> Bool {
        if name == "main.rs" { return false }
        if name == "Cargo.toml", workspace.engine == .cargo { return false }
        return true
    }

    func removeFile(_ name: String) {
        guard canRemoveFile(name) else { return }
        var next = workspace
        next.files.removeAll { $0.name == name }
        if next.activeFile == name {
            next.activeFile = next.files.first?.name ?? "main.rs"
        }
        workspace = next
    }

    func exportCargoProject(to directory: URL) throws {
        try workspace.writeCargoProject(to: directory)
    }

    var fileNames: [String] { workspace.files.map(\.name) }

    var marks: [LineMark] {
        guard let outcome, ranFiles == workspace.files else { return [] }
        let file = workspace.activeFile
        var marks = outcome.diagnostics.compactMap { d in
            d.line(in: file).map { LineMark(line: $0, message: d.message, severity: d.level == .error ? .error : .warning) }
        }
        if let location = outcome.panic?.location, Diagnostic.matches(location.file, file: file) {
            marks.append(LineMark(line: location.line, message: outcome.panic?.message ?? "", severity: .error))
        }
        return marks
    }
}

struct PlaygroundView: View {
    private enum BottomTab { case output, stdin }

    @Environment(AppModel.self) private var app
    @State private var revealLine: LineReveal?
    @State private var bottomTab: BottomTab = .output
    @State private var addingFile = false
    @State private var newFileName = ""
    @State private var newFileError: String?
    @State private var exportStatus: String?

    var body: some View {
        @Bindable var playground = app.playground
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)
            fileTabBar
            Divider().overlay(Theme.hairline)
            VSplitView {
                CodeEditor(text: $playground.code, marks: playground.marks, revealLine: revealLine) {
                    bottomTab = .output
                    playground.run()
                }
                .frame(minHeight: 160, idealHeight: 410)
                .background(Theme.panel)
                bottomPane
                    .frame(minHeight: 160, idealHeight: 270)
            }
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button {
                    bottomTab = .output
                    playground.runTests()
                } label: {
                    HStack(spacing: 5) {
                        Label(app.t("Test", "Testar"), systemImage: "checkmark.seal").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⇧⌘↩")
                    }
                }
                .disabled(app.runner == nil || (playground.engine == .cargo && app.toolchainState.toolchain?.cargo == nil))
                .accessibilityLabel(app.t("Run Tests", "Rodar testes"))
                .help(playground.engine == .cargo
                      ? app.t("Run cargo test (⇧⌘↩)", "Executar cargo test (⇧⌘↩)")
                      : app.t("Compile and run tests with rustc --test (⇧⌘↩)", "Compilar e rodar testes com rustc --test (⇧⌘↩)"))
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    bottomTab = .output
                    playground.run()
                } label: {
                    HStack(spacing: 6) {
                        Label(app.t("Run", "Executar"), systemImage: "play.fill").labelStyle(.titleAndIcon)
                        KeyHint(keys: "⌘↩")
                    }
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.accent)
                .disabled(app.runner == nil || (playground.engine == .cargo && app.toolchainState.toolchain?.cargo == nil))
                .accessibilityLabel(app.t("Run", "Executar"))
                .help(playground.engine == .cargo
                      ? app.t("Build and run with Cargo (⌘↩)", "Compilar e executar com Cargo (⌘↩)")
                      : app.t("Compile and run with rustc (⌘↩)", "Compilar e executar com rustc (⌘↩)"))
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
        @Bindable var playground = app.playground
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                let engineTag = playground.engine.label(app.language)
                LabelText(app.t(
                    "\(playground.workspace.activeFile) · \(engineTag) · edition \(Toolchain.edition)",
                    "\(playground.workspace.activeFile) · \(engineTag) · edição \(Toolchain.edition)"), color: Theme.link)
                Text(app.t("Playground", "Rascunho")).font(Theme.screenTitle).foregroundStyle(Theme.text)
            }
            Spacer(minLength: 8)
            Picker(app.t("Engine", "Motor"), selection: $playground.engine) {
                ForEach(PlaygroundEngine.allCases, id: \.self) { engine in
                    Text(engine.label(app.language)).tag(engine)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 126)
            .help(app.t("Choose rustc for quick runs or Cargo for packages with Cargo.toml and lib.rs",
                        "Escolha rustc para execuções rápidas ou Cargo para projetos com Cargo.toml e lib.rs"))

            Picker(app.t("Profile", "Perfil"), selection: $playground.profile) {
                ForEach(BuildProfile.allCases, id: \.self) { profile in
                    Text(profile.label(app.language)).tag(profile)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 148)
            .help(app.t("Debug checks integer overflow; Release turns on optimizations for comparisons",
                        "Depuração verifica estouros de inteiro; Release ativa otimizações para comparações"))

            statusPill
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var statusPill: some View {
        if app.playground.running {
            Pill(text: app.t("Compiling", "Compilando"), symbol: "circle.dotted")
        } else if let outcome = app.playground.outcome {
            if !outcome.compiled {
                Pill(text: app.t("Doesn't compile", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
            } else if outcome.panic != nil {
                Pill(text: app.t("Panic", "Pânico"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
            } else if let status = outcome.process?.status, status != 0 {
                Pill(text: app.t("Failed", "Falhou"), color: Theme.fail, symbol: "xmark")
            } else {
                Pill(text: app.playground.lastRunWasTest ? app.t("Passed", "Passou") : app.t("Ran", "Executado"),
                     color: Theme.pass, symbol: "checkmark")
            }
        }
    }

    private var fileTabBar: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(app.playground.workspace.files) { file in
                        fileTab(file)
                    }
                    Button {
                        newFileName = ""
                        newFileError = nil
                        addingFile = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(app.t("Add a Rust module file (e.g. stats.rs)", "Adicionar um módulo Rust (ex.: estatisticas.rs)"))
                    .popover(isPresented: $addingFile, arrowEdge: .bottom) {
                        addFilePopover
                    }
                }
            }
            Spacer(minLength: 8)
            if let exportStatus {
                Text(exportStatus)
                    .font(.caption)
                    .foregroundStyle(Theme.pass)
                    .lineLimit(1)
            }
            if app.playground.workspace.activeFile.hasSuffix(".rs"), app.toolchainState.toolchain?.rustfmt != nil {
                Button {
                    Task {
                        if let err = await app.playground.formatActiveFile() {
                            exportStatus = err
                        } else {
                            exportStatus = app.t("Formatted", "Formatado")
                        }
                        try? await Task.sleep(for: .seconds(3))
                        exportStatus = nil
                    }
                } label: {
                    Label(app.t("Format", "Formatar"), systemImage: "text.alignleft")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondary)
                }
                .buttonStyle(.plain)
                .help(app.t("Format the active file with rustfmt", "Formatar o arquivo atual com rustfmt"))
            }
            if app.toolchainState.toolchain?.hasClippy == true, app.toolchainState.toolchain?.cargo != nil {
                Button {
                    bottomTab = .output
                    app.playground.runClippy()
                } label: {
                    Label("Clippy", systemImage: "wand.and.stars")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondary)
                }
                .buttonStyle(.plain)
                .disabled(app.playground.running)
                .help(app.t("Lint the project with cargo clippy", "Analisar o projeto com cargo clippy"))
            }
            Button {
                exportCargoProject()
            } label: {
                Label(app.t("Export Cargo…", "Exportar Cargo…"), systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.secondary)
            }
            .buttonStyle(.plain)
            .help(app.t("Save this Playground as a standalone Cargo project folder",
                        "Salvar este Rascunho como uma pasta de projeto Cargo independente"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Theme.panel.opacity(0.45))
    }

    private func fileTab(_ file: PlaygroundFile) -> some View {
        let active = app.playground.workspace.activeFile == file.name
        let removable = app.playground.canRemoveFile(file.name)
        return HStack(spacing: 5) {
            Button {
                app.playground.selectFile(file.name)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: file.name == "Cargo.toml" ? "shippingbox" : "doc.text")
                        .font(.system(size: 10.5))
                        .foregroundStyle(active ? Theme.accent : Theme.secondary)
                    Text(file.name)
                        .font(.system(size: 12, weight: active ? .semibold : .regular, design: .monospaced))
                        .foregroundStyle(active ? Theme.text : Theme.secondary)
                }
            }
            .buttonStyle(.plain)
            if removable {
                Button {
                    app.playground.removeFile(file.name)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.tertiary)
                }
                .buttonStyle(.plain)
                .help(app.t("Remove \(file.name)", "Remover \(file.name)"))
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                .fill(active ? Theme.panel : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                        .strokeBorder(active ? Theme.hairline : Color.clear, lineWidth: 1)
                )
        )
    }

    private var addFilePopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.t("New module file", "Novo arquivo de módulo"))
                .font(.headline)
            TextField(app.t("e.g. stats.rs", "ex.: estatisticas.rs"), text: $newFileName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 210)
                .onSubmit { submitNewFile() }
            if let newFileError {
                Text(newFileError)
                    .font(.caption)
                    .foregroundStyle(Theme.fail)
            }
            HStack {
                Spacer()
                Button(app.t("Cancel", "Cancelar")) { addingFile = false }
                Button(app.t("Create", "Criar")) { submitNewFile() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
    }

    private func submitNewFile() {
        if app.playground.addFile(named: newFileName) {
            addingFile = false
            newFileError = nil
        } else {
            newFileError = app.t("Use a valid Rust module name (letters, numbers, `_`) not yet open.",
                                 "Use um nome válido de módulo Rust (letras, números, `_`) que ainda não exista.")
        }
    }

    private func exportCargoProject() {
        let panel = NSSavePanel()
        panel.title = app.t("Export Cargo Project", "Exportar projeto Cargo")
        panel.prompt = app.t("Export", "Exportar")
        panel.nameFieldStringValue = "playground"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try app.playground.exportCargoProject(to: url)
            exportStatus = app.t("Exported to \(url.lastPathComponent)", "Exportado em \(url.lastPathComponent)")
            Task {
                try? await Task.sleep(for: .seconds(4))
                exportStatus = nil
            }
        } catch {
            exportStatus = error.localizedDescription
        }
    }

    private var bottomPane: some View {
        @Bindable var playground = app.playground
        let stdinLines = playground.stdin.split(separator: "\n", omittingEmptySubsequences: true).count
        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                bottomTabButton(
                    title: app.t("Output", "Saída"),
                    symbol: "terminal",
                    active: bottomTab == .output
                ) { bottomTab = .output }
                bottomTabButton(
                    title: stdinLines > 0
                        ? app.t("Input (stdin · \(stdinLines))", "Entrada (stdin · \(stdinLines))")
                        : app.t("Input (stdin)", "Entrada (stdin)"),
                    symbol: "text.alignleft",
                    active: bottomTab == .stdin
                ) { bottomTab = .stdin }
                Spacer()
                if bottomTab == .stdin, !playground.stdin.isEmpty {
                    Button(app.t("Clear", "Limpar")) { playground.stdin = "" }
                        .buttonStyle(.link)
                        .font(.caption)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Theme.panel.opacity(0.45))
            Divider().overlay(Theme.hairline)
            if bottomTab == .output {
                output
            } else {
                stdinEditor
            }
        }
    }

    private func bottomTabButton(title: String, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11))
                Text(title).font(.system(size: 12, weight: active ? .semibold : .regular))
            }
            .foregroundStyle(active ? Theme.text : Theme.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                    .fill(active ? Theme.panel : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private var stdinEditor: some View {
        @Bindable var playground = app.playground
        return VStack(alignment: .leading, spacing: 6) {
            Text(app.t("Text typed here is sent to standard input (`std::io::stdin()`) when you run the program.",
                       "O texto digitado aqui é enviado à entrada padrão (`std::io::stdin()`) ao executar o programa."))
                .font(.caption)
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 14)
                .padding(.top, 8)
            TextEditor(text: $playground.stdin)
                .font(.system(size: 12.5, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var output: some View {
        if app.toolchainState == .missing {
            ToolchainMissing()
        } else if let outcome = app.playground.outcome {
            ScrollView {
                RunOutput(
                    outcome: outcome,
                    fileName: app.playground.workspace.activeFile,
                    files: app.playground.fileNames,
                    onReveal: { revealLine = LineReveal(line: $0) },
                    onRevealFile: { file, line in
                        app.playground.selectFile(file)
                        revealLine = LineReveal(line: line)
                    }
                )
                .padding(14)
            }
            .opacity(app.playground.running ? 0.55 : 1)
        } else if app.playground.running {
            ProgressView(app.t("Compiling…", "Compilando…")).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            EmptyState(
                symbol: "play.circle",
                title: app.t("Write and run", "Escreva e execute"),
                text: app.playground.engine == .cargo
                    ? app.t("Use Run (⌘↩) for `cargo run` or Test (⇧⌘↩) for `cargo test`. Add modules in the tab bar or feed text via Input (stdin).",
                            "Use Executar (⌘↩) para `cargo run` ou Testar (⇧⌘↩) para `cargo test`. Crie módulos na barra de abas ou envie dados pela aba Entrada (stdin).")
                    : app.t("Use Run (⌘↩) or Test (⇧⌘↩). rustc compiles edition \(Toolchain.edition) with multi-file modules, stdin and Debug/Release.",
                            "Use Executar (⌘↩) ou Testar (⇧⌘↩). O rustc compila na edição \(Toolchain.edition) com vários arquivos, stdin e Depuração/Release.")
            )
        }
    }
}

struct PlaygroundInspector: View {
    @Environment(AppModel.self) private var app
    @State private var selectedCategory: PlaygroundExperiment.Category? = nil
    @State private var showChapterSamples = false
    @State private var pending: PlaygroundWorkspace?

    private var experiments: [PlaygroundExperiment] {
        let all = PlaygroundExperiment.library(app.language)
        guard let selectedCategory else { return all }
        return all.filter { $0.category == selectedCategory }
    }

    private var chapterSamples: [(title: String, workspace: PlaygroundWorkspace)] {
        app.course.chapters.compactMap { chapter in
            chapter.sample.map { ("\(chapter.number). \(chapter.title)", PlaygroundWorkspace.single($0)) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho")).font(Theme.panelTitle)
                    MarkdownText(text: app.t(
                        "Explore interactive experiments, pass `stdin`, add module files, switch Debug/Release or build with **Cargo**. Your project is saved between launches.",
                        "Explore experimentos interativos, envie dados pelo `stdin`, adicione módulos, alterne Depuração/Release ou compile com **Cargo**. O projeto fica salvo entre sessões."), size: 13)
                }

                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("Interactive experiments", "Experimentos interativos"))
                    categoryBar
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(experiments) { exp in
                            experimentRow(exp)
                        }
                    }
                }

                DisclosureGroup(isExpanded: $showChapterSamples) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(chapterSamples, id: \.title) { sample in
                            Button { load(sample.workspace) } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "book").font(.caption).foregroundStyle(Theme.secondary)
                                    Text(sample.title).font(.callout).foregroundStyle(Theme.prose).lineLimit(1)
                                    Spacer()
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                } label: {
                    LabelText(app.t("Chapter examples (\(chapterSamples.count))", "Exemplos dos capítulos (\(chapterSamples.count))"))
                }

                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it runs", "Como roda"))
                    MarkdownText(text: app.t("""
                    - **Debug** turns integer overflow into `panic!`; **Release** enables optimizations (`-O` / `--release`) for timing comparisons.
                    - **Input (`stdin`)** feeds text directly into `std::io::stdin()`.
                    - **Multi-file:** add `.rs` modules in the tab bar and import them with `mod name;`.
                    - **Cargo:** edits `Cargo.toml`, supports `lib.rs` + `main.rs`, and runs `cargo build` / `cargo test` locally.
                    - Execution stops after \(RustRunner.runTimeLimit.components.seconds) s.
                    """, """
                    - **Depuração** transforma estouro de inteiro em `panic!`; **Release** ativa otimizações (`-O` / `--release`) para comparar desempenho.
                    - **Entrada (`stdin`)** envia texto diretamente para `std::io::stdin()`.
                    - **Vários arquivos:** crie módulos `.rs` na barra de abas e importe com `mod nome;`.
                    - **Cargo:** edita `Cargo.toml`, suporta `lib.rs` + `main.rs` e executa `cargo build` / `cargo test` localmente.
                    - A execução é interrompida depois de \(RustRunner.runTimeLimit.components.seconds) s.
                    """), size: 12.5)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
        .confirmationDialog(app.t("Replace the Playground project?", "Trocar o projeto do Rascunho?"),
                            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button(app.t("Replace", "Trocar"), role: .destructive) {
                if let pending { app.playground.open(pending) }
                pending = nil
            }
        } message: {
            Text(app.t("The current files and input in the Playground will be replaced by the chosen experiment.",
                       "Os arquivos e a entrada atuais do Rascunho dão lugar ao experimento escolhido."))
        }
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                categoryChip(title: app.t("All", "Todos"), active: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(PlaygroundExperiment.Category.allCases) { category in
                    categoryChip(title: category.title(app.language), active: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func categoryChip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(active ? .semibold : .regular))
                .foregroundStyle(active ? .white : Theme.prose)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(active ? Theme.accent : Theme.panel.opacity(0.8))
                )
        }
        .buttonStyle(.plain)
    }

    private func experimentRow(_ exp: PlaygroundExperiment) -> some View {
        Button { load(exp.workspace) } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: exp.category.symbol)
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                    Text(exp.title)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
                Text(exp.summary)
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                let tags = experimentTags(exp)
                if !tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(tags, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    .padding(.top, 1)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel.opacity(0.55), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func experimentTags(_ exp: PlaygroundExperiment) -> [String] {
        var tags: [String] = []
        if exp.workspace.engine == .cargo { tags.append("Cargo") }
        if exp.workspace.files.count > 1 {
            tags.append(app.t("\(exp.workspace.files.count) files", "\(exp.workspace.files.count) arquivos"))
        }
        if !exp.workspace.stdin.isEmpty { tags.append("stdin") }
        if exp.workspace.profile == .release { tags.append("Release") }
        return tags
    }

    private func load(_ next: PlaygroundWorkspace) {
        let current = app.playground.workspace
        let isUnmodifiedTemplate = PlaygroundExperiment.library(app.language).contains { $0.workspace == current }
            || chapterSamples.contains { $0.workspace == current }
        if isUnmodifiedTemplate {
            app.playground.open(next)
        } else {
            pending = next
        }
    }
}
