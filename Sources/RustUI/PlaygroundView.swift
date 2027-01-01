import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore
import CodeUI
import RustCore

/// The Playground: one or more Rust files, standard input (`stdin`), Debug/Release, and Cargo support.
@MainActor
@Observable
final class Playground: CoursePlayground {
    @ObservationIgnored let progress: ProgressStore
    @ObservationIgnored weak var app: CourseModel?
    @ObservationIgnored private(set) var language: AppLanguage

    /// The experiments of the panel, in the current language. If the content fails to load, the
    /// panel shows the error and the Playground starts empty.
    private(set) var library: Result<[PlaygroundExperiment], any Error>
    var experiments: [PlaygroundExperiment] { (try? library.get()) ?? [] }

    var workspace: PlaygroundWorkspace {
        didSet {
            if workspace != oldValue {
                progress.setPlaygroundWorkspace(Self.encode(workspace))
            }
        }
    }

    /// Code of the file open in the active tab.
    var code: String {
        get { workspace.activeCode }
        set {
            guard newValue != workspace.activeCode else { return }
            workspace.activeCode = newValue
        }
    }

    /// Standard input sent to the program when it runs.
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
    /// The learner stopped the last run; `outcome` has what the program printed up to then, if it got to run.
    private(set) var stopped = false
    enum RunKind { case run, test, clippy, format }
    private(set) var lastRun = RunKind.run
    /// Clippy read the code to the end. It doesn't run the program, and `outcome.ran` is false. A
    /// rule that Clippy treats as an error is still a suggestion from it: the code compiles.
    var analyzed: Bool { lastRun == .clippy && outcome?.errors.allSatisfy { $0.lint != nil } == true }
    /// Snapshot of the files from the last run, so the editor marks only hold while they don't change.
    private var ranFiles: [PlaygroundFile]?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var runs = 0
    @ObservationIgnored private var carrier: DraftCarrier

    init(progress: ProgressStore, language: AppLanguage) {
        self.progress = progress
        self.language = language
        let library = Self.loadLibrary(language)
        self.library = library
        carrier = DraftCarrier(progress)
        workspace = Self.loadInitial(from: progress, library: library)
    }

    private static func loadLibrary(_ language: AppLanguage) -> Result<[PlaygroundExperiment], any Error> {
        Result { try PlaygroundExperiment.load(language) }
            .mapError { CourseResourceError(LearnResources.content(.rust, language).appendingPathComponent("playground"), $0) }
    }

    /// The first experiment is the project the Playground starts and restarts with.
    private static func starter(_ library: Result<[PlaygroundExperiment], any Error>) -> PlaygroundWorkspace {
        (try? library.get())?.first?.workspace ?? .single("")
    }

    private static func loadInitial(from progress: ProgressStore, library: Result<[PlaygroundExperiment], any Error>) -> PlaygroundWorkspace {
        if let saved = progress.playgroundWorkspace.flatMap(decode), !saved.files.isEmpty {
            return saved
        }
        return progress.playground.map { .single($0) } ?? starter(library)
    }

    // The progress stores the project as generic JSON: the on-disk format is the usual one, but
    // only this Playground knows what is inside.
    private static func encode(_ workspace: PlaygroundWorkspace) -> JSONValue? {
        guard let data = try? JSONEncoder().encode(workspace) else { return nil }
        return try? JSONDecoder().decode(JSONValue.self, from: data)
    }

    private static func decode(_ value: JSONValue) -> PlaygroundWorkspace? {
        guard let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(PlaygroundWorkspace.self, from: data)
    }

    private var runner: RustRunner? { app?.runner as? RustRunner }

    var screen: AnyView { AnyView(PlaygroundView().environment(self).figureControls(from: .regular)) }
    var inspector: AnyView { AnyView(PlaygroundInspector().environment(self)) }
    var toolbarButtons: [ScreenButton] { [.named(app?.t("Test", "Testar") ?? "", keys: "⇧⌘↩"), .named(app?.t("Run", "Executar") ?? "")] }

    func runAtLaunch(_ code: String?) {
        if let code { self.code = code }
        run()
    }

    func reload(language: AppLanguage, carriesWork: Bool) {
        let mine = workspace, hasSaved = progress.playgroundWorkspace != nil || progress.playground != nil
        self.language = language
        library = Self.loadLibrary(language)
        workspace = Self.loadInitial(from: progress, library: library)
        if carriesWork, carrier.replaces(hasSaved ? draft : nil, isExample: holdsOnlyAnExample, in: progress) {
            workspace = mine
            carrier.matched(draft, in: progress)
        } else {
            carrier.kept(in: progress)
        }
        forgetRun()
    }

    /// The project, without the open tab: switching tabs is not touching the code.
    private var draft: String {
        let files = workspace.files.flatMap { [$0.name, $0.content] }
        return (files + [workspace.stdin, workspace.engine.rawValue, workspace.profile.rawValue]).joined(separator: "\u{0}")
    }

    func run() {
        execute(test: false)
    }

    func runTests() {
        execute(test: true)
    }

    func runClippy() {
        guard let runner else { return }
        start(.clippy) { await runner.clippy($0) }
    }

    enum Formatting { case done, unreadable, failed(String) }

    /// A file that can't be read is left as it is, and its errors go to the bottom panel. Returns
    /// `nil` if the code changed while rustfmt was running.
    func formatActiveFile() async -> Formatting? {
        guard let runner, workspace.activeFile.hasSuffix(".rs") else { return nil }
        let snapshot = workspace
        let result = await runner.format(snapshot)
        guard workspace == snapshot else { return nil }
        switch result {
        case .formatted(let formatted):
            code = formatted
            // The errors from the previous attempt no longer speak about this code.
            if lastRun == .format { forgetRun() }
            return .done
        case .unreadable(let errors):
            forgetRun()
            (lastRun, ranFiles, outcome) = (.format, snapshot.files, errors)
            return .unreadable
        case .failed(let message):
            return .failed(message)
        }
    }

    private func execute(test: Bool) {
        guard let runner else { return }
        start(test ? .test : .run) { await runner.runProject($0, test: test) }
    }

    private func start(_ kind: RunKind, _ work: @escaping (PlaygroundWorkspace) async -> RunOutcome) {
        forgetRun()
        running = true
        lastRun = kind
        runs += 1
        let id = runs
        let snapshot = workspace
        ranFiles = snapshot.files
        task = Task {
            let result = await work(snapshot)
            guard running, id == runs else { return }
            // The program may have finished on its own before Stop reached it: then the result is its own.
            if let process = result.process, process.timedOut || process.status != 128 + SIGKILL { stopped = false }
            // Stopped before running (still compiling), there is no error or output to show.
            outcome = stopped && !result.ran ? nil : result
            running = false
        }
    }

    /// Forgets the last run; one in progress is cancelled, and what it returns doesn't show.
    private func forgetRun() {
        task?.cancel()
        task = nil
        outcome = nil
        running = false
        stopped = false
    }

    /// Ends whatever is compiling or running, and only that.
    func stop() {
        guard running else { return }
        stopped = true
        task?.cancel()
    }

    var holdsOnlyAnExample: Bool {
        if experiments.contains(where: { $0.workspace == workspace }) { return true }
        let code = workspace.mainCode
        return workspace == .single(code) && (code.isEmpty || app?.isChapterExample(code) == true)
    }

    /// Replaces the Playground code with a single-file example and opens the screen.
    func open(_ source: String) {
        open(.single(source))
    }

    /// Opens a complete project (experiment with several files, stdin, Cargo, or profile) in the Playground.
    func open(_ next: PlaygroundWorkspace) {
        if !holdsOnlyAnExample { carrier.gaveUp(in: progress) }
        workspace = next
        forgetRun()
        app?.route = .playground
    }

    func reset() {
        workspace = Self.starter(library)
        forgetRun()
    }

    func selectFile(_ name: String) {
        guard workspace.files.contains(where: { $0.name == name }) else { return }
        workspace.activeFile = name
    }

    /// Creates a new `.rs` module in the Playground and switches to it. Returns `false` if the name
    /// is invalid or repeated.
    @discardableResult
    func addFile(named raw: String) -> Bool {
        guard let name = PlaygroundWorkspace.sanitizeModuleFileName(raw),
              !workspace.files.contains(where: { $0.name == name }) else { return false }
        let modName = String(name.dropLast(3))
        let content = language == .pt ? """
        // Importe no main.rs com `mod \(modName);`

        pub fn greeting(name: &str) -> String {
            format!("Olá de \(modName), {name}!")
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

    @Environment(CourseModel.self) private var app
    @Environment(Playground.self) private var playground
    @Environment(\.textScale) private var scale
    @State private var revealLine: LineReveal?
    @State private var bottomTab: BottomTab = .output
    @State private var addingFile = false
    @State private var removing: PlaygroundFile?
    @State private var newFileName = ""
    @State private var newFileError: String?
    /// The short notice next to the tabs: "Formatado", "Exportado em…" or the error of one of the two.
    @State private var status: (text: String, failed: Bool)?
    @State private var statusTimer: Task<Void, Never>?

    var body: some View {
        @Bindable var playground = self.playground
        VStack(spacing: 0) {
            header
            Divider().overlay(Theme.hairline)
            fileTabBar
            Divider().overlay(Theme.hairline)
            AdaptiveSplit(.playground) {
                CodeEditor(text: $playground.code, language: EditorLanguage(app.engine), palette: CodePalette.editor,
                           marks: playground.marks, revealLine: revealLine, document: playground.workspace.activeFile,
                           name: playground.workspace.activeFile) {
                    bottomTab = .output
                    playground.run()
                }
                .background(Theme.panel)
            } second: {
                bottomPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarSpacer(.flexible, placement: .primaryAction)
            // Without width for both, the one that goes to the overflow menu (») is Test.
            if #available(macOS 26.1, *) {
                testAction.visibilityPriority(.low)
                ToolbarSpacer(.fixed, placement: .primaryAction)
                runAction.visibilityPriority(.high)
            } else {
                testAction
                ToolbarSpacer(.fixed, placement: .primaryAction)
                runAction
            }
        }
        .onChange(of: playground.workspace) { if status?.failed == true { status = nil } }
        .onChange(of: playground.outcome.map { $0.ran || playground.analyzed }) { _, compiled in
            guard let compiled, !playground.stopped else { return }
            AccessibilityNotification.Announcement(playground.analyzed ? clippySummary : compiled
                ? app.t("Program ran.", "Programa executado.")
                : app.t("Did not compile.", "Não compilou.")).post()
        }
    }

    private var runningText: String {
        switch playground.lastRun {
        case .run: app.t("Compiling and running", "Compilando e rodando")
        case .test: app.t("Compiling and testing", "Compilando e testando")
        case .clippy, .format: app.t("Analyzing", "Analisando")
        }
    }

    private var clippySummary: String {
        switch playground.outcome.map({ $0.errors.count + $0.warnings.count }) ?? 0 {
        case 0: app.t("Clippy has no suggestions.", "O Clippy não tem sugestões.")
        case 1: app.t("Clippy has 1 suggestion.", "O Clippy tem 1 sugestão.")
        case let count: app.t("Clippy has \(count) suggestions.", "O Clippy tem \(count) sugestões.")
        }
    }

    private var cannotRun: Bool { app.runner == nil || (playground.engine == .cargo && app.rustToolchain?.cargo == nil) }

    private var missing: String? {
        app.missingTool ?? (cannotRun && app.runner != nil ? app.t("Cargo isn't installed", "O Cargo não está instalado") : nil)
    }

    private var testAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                bottomTab = .output
                playground.runTests()
            } label: {
                HStack(spacing: 5) {
                    Label(app.t("Test", "Testar"), systemImage: "checkmark.seal").labelStyle(.titleAndIcon)
                    KeyHint(keys: "⇧⌘↩")
                }
                .fixedSize()
            }
            .disabled(cannotRun)
            .accessibilityLabel(app.t("Run Tests", "Testar"))
            .help(missing ?? (playground.engine == .cargo
                  ? app.t("Run cargo test (⇧⌘↩)", "Executar cargo test (⇧⌘↩)")
                  : app.t("Compile and run tests with rustc --test (⇧⌘↩)", "Compilar e rodar testes com rustc --test (⇧⌘↩)")))
            .id(missing)
        }
    }

    private var runAction: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            RunButton(running: playground.running, stopped: playground.stopped, disabled: cannotRun, missing: missing,
                      help: playground.engine == .cargo
                          ? app.t("Build and run with Cargo", "Compilar e executar com Cargo")
                          : app.t("Compile and run with rustc", "Compilar e executar com rustc")) {
                bottomTab = .output
                playground.run()
            } stop: {
                playground.stop()
            }
        }
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 14) {
                heading.fixedSize()
                Spacer(minLength: 8)
                engineMenu
                statusPill.fixedSize()
            }
            VStack(alignment: .leading, spacing: 10) {
                heading
                HStack(spacing: 14) {
                    engineMenu
                    Spacer(minLength: 0)
                    statusPill.fixedSize()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var heading: some View {
        let engineTag = playground.engine.label(app.language)
        return VStack(alignment: .leading, spacing: 4) {
            LabelText(app.t(
                "\(playground.workspace.activeFile) · \(engineTag) · edition \(RustToolchain.edition)",
                "\(playground.workspace.activeFile) · \(engineTag) · edição \(RustToolchain.edition)"),
                      color: CourseID.rust.accessibleColor, lines: 2)
                .fixedSize(horizontal: false, vertical: true)
            Text(app.t("Playground", "Rascunho"))
                .font(Theme.screenTitle(scale))
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(Theme.text)
        }
    }

    private var engineMenu: some View {
        @Bindable var playground = self.playground
        return Menu {
            Picker(app.t("Engine", "Motor"), selection: $playground.engine) {
                ForEach(PlaygroundEngine.allCases, id: \.self) { engine in
                    Text(engine.label(app.language)).tag(engine)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Picker(app.t("Profile", "Perfil"), selection: $playground.profile) {
                ForEach(BuildProfile.allCases, id: \.self) { profile in
                    Text(profile.label(app.language)).tag(profile)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Text("\(playground.engine.label(app.language)) · \(playground.profile.label(app.language))")
        }
        .menuStyle(.button)
        .figureControls()
        .fixedSize()
        .help(app.t("Choose rustc or Cargo, and Debug (overflow checks) or Release (optimizations)",
                    "Escolha rustc ou Cargo, e Depuração (verifica estouros) ou Release (otimizações)"))
    }

    @ViewBuilder private var statusPill: some View {
        if playground.running {
            Pill(text: runningText, symbol: "circle.dotted")
        } else if playground.stopped {
            Pill(text: app.t("Stopped", "Parado"), symbol: "stop.fill")
        } else if let outcome = playground.outcome {
            if playground.analyzed {
                Pill(text: app.t("Analyzed", "Analisado"), color: outcome.diagnostics.isEmpty ? Theme.pass : Theme.warn, symbol: "wand.and.stars")
            } else if !outcome.ran {
                Pill(text: app.t("Doesn't compile", "Não compila"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
            } else if outcome.process?.stopped == true {
                Pill(text: app.t("Stopped", "Interrompido"), color: Theme.warn, symbol: "hourglass")
            } else if outcome.panic != nil {
                Pill(text: app.t("Panic", "Pânico"), color: Theme.fail, symbol: "exclamationmark.triangle.fill")
            } else if let status = outcome.process?.status, status != 0 {
                Pill(text: app.t("Failed", "Falhou"), color: Theme.fail, symbol: "xmark")
            } else {
                Pill(text: playground.lastRun == .test ? app.t("Passed", "Passou") : app.t("Ran", "Executado"),
                     color: Theme.pass, symbol: "checkmark")
            }
        }
    }

    /// Without room for everything the buttons lose their names, which remain in the tooltip, and
    /// only then do the tabs scroll: before that, with large text in the minimum window, the open
    /// file's tab was down to three letters. The + and the file list stay outside the scrolling
    /// part.
    private var fileTabBar: some View {
        ViewThatFits(in: .horizontal) {
            fileTabRow { fileTabs.fixedSize() } tools: { fileTools.labelStyle(.titleAndIcon) }
            fileTabRow { fileTabs.fixedSize() } tools: { fileTools.labelStyle(.iconOnly) }
            HStack(spacing: 10) {
                ScrollingTabs(active: playground.workspace.activeFile) { fileTabs }
                allFiles
                addFileButton
                if status != nil { statusText.frame(maxWidth: 160) }
                fileTools.labelStyle(.iconOnly)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .background(Theme.panel.opacity(0.45))
    }

    private func fileTabRow(@ViewBuilder tabs: () -> some View, @ViewBuilder tools: () -> some View) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                tabs()
                addFileButton
            }
            // The message takes whatever is left: showing up doesn't change the layout of the toolbar.
            statusText.frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .trailing)
            tools()
        }
    }

    private var statusText: some View {
        Text(status?.text ?? "")
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3))
            .foregroundStyle(status?.failed == true ? Theme.fail : Theme.pass)
            .lineLimit(1)
            .help(status?.text ?? "")
    }

    private var fileTabs: some View {
        HStack(spacing: 4) {
            ForEach(playground.workspace.files) { file in
                fileTab(file).id(file.name)
            }
        }
    }

    private var addFileButton: some View {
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
        .accessibilityLabel(app.t("Add a Rust module file", "Adicionar um módulo Rust"))
        .help(app.t("Add a Rust module file (e.g. stats.rs)", "Adicionar um módulo Rust (ex.: stats.rs)"))
        .popover(isPresented: $addingFile, arrowEdge: .bottom) {
            addFilePopover
        }
    }

    /// All the files in a menu, for those the bar doesn't show.
    private var allFiles: some View {
        Menu {
            Picker(app.t("Files", "Arquivos"), selection: Binding(get: { playground.workspace.activeFile }, set: { playground.selectFile($0) })) {
                ForEach(playground.workspace.files) { Text($0.name).tag($0.name) }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.secondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(app.t("All files", "Todos os arquivos"))
        .help(app.t("All files in this Playground", "Todos os arquivos deste Rascunho"))
    }

    private var fileTools: some View {
        HStack(spacing: 14) {
            if playground.workspace.activeFile.hasSuffix(".rs"), app.rustToolchain?.rustfmt != nil {
                Button {
                    Task {
                        switch await playground.formatActiveFile() {
                        case .done: show(app.t("Formatted", "Formatado"))
                        case .unreadable:
                            bottomTab = .output
                            show(app.t("Not formatted: fix the error first", "Não formatou: corrija o erro antes"), failed: true)
                        case .failed(let error): show(error, failed: true)
                        case nil: break
                        }
                    }
                } label: {
                    Label(app.t("Format", "Formatar"), systemImage: "text.alignleft")
                }
                .help(app.t("Format the active file with rustfmt", "Formatar o arquivo atual com rustfmt"))
            }
            if app.rustToolchain?.hasClippy == true, app.rustToolchain?.cargo != nil {
                Button {
                    bottomTab = .output
                    playground.runClippy()
                } label: {
                    Label("Clippy", systemImage: "wand.and.stars")
                }
                .disabled(playground.running)
                .help(app.t("Lint the project with cargo clippy", "Analisar o projeto com cargo clippy"))
            }
            Button {
                exportCargoProject()
            } label: {
                Label(app.t("Export Cargo…", "Exportar Cargo…"), systemImage: "square.and.arrow.up")
            }
            .help(app.t("Save this Playground as a standalone Cargo project folder",
                        "Salvar este Rascunho como uma pasta de projeto Cargo independente"))
        }
        .fixedSize()
        .buttonStyle(.borderless)
        .figureControls()
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.3))
        .foregroundStyle(Theme.secondary)
    }

    private func fileTab(_ file: PlaygroundFile) -> some View {
        let active = playground.workspace.activeFile == file.name
        let removable = playground.canRemoveFile(file.name)
        return HStack(spacing: 5) {
            Button {
                playground.selectFile(file.name)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: file.name == "Cargo.toml" ? "shippingbox" : "doc.text")
                        .font(.system(size: max(10.5 * min(scale, 1.3), Theme.minimumSize)))
                        .foregroundStyle(active ? Theme.accent : Theme.secondary)
                    Text(file.name)
                        .font(.system(size: max(12 * min(scale, 1.35), Theme.minimumSize), weight: active ? .semibold : .regular, design: .monospaced))
                        .foregroundStyle(active ? Theme.text : Theme.secondary)
                }
            }
            .buttonStyle(.plain)
            if removable {
                Button {
                    if file.content.allSatisfy(\.isWhitespace) {
                        playground.removeFile(file.name)
                    } else {
                        removing = file
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: Theme.minimumSize, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.t("Remove \(file.name)", "Remover \(file.name)"))
                .help(app.t("Remove \(file.name)", "Remover \(file.name)"))
                .confirmationDialog(app.t("Delete \(file.name)?", "Apagar \(file.name)?"),
                                    isPresented: Binding(get: { removing?.name == file.name }, set: { if !$0 { removing = nil } })) {
                    Button(app.t("Delete", "Apagar"), role: .destructive) { playground.removeFile(file.name) }
                } message: {
                    Text(app.t("The code in this file is deleted. This cannot be undone.",
                               "O código deste arquivo é apagado. Não dá para desfazer."))
                }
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
            TextField(app.t("e.g. stats.rs", "ex.: stats.rs"), text: $newFileName)
                .accessibilityLabel(app.t("File name", "Nome do arquivo"))
                .textFieldStyle(.roundedBorder)
                .frame(width: 210)
                .onSubmit { submitNewFile() }
            if let newFileError {
                Text(newFileError)
                    .font(.caption)
                    .foregroundStyle(Theme.fail)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: 210, alignment: .leading)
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
        if playground.addFile(named: newFileName) {
            addingFile = false
            newFileError = nil
        } else {
            newFileError = playground.workspace.hasModule(named: newFileName)
                ? app.t("There is already a file with this name.", "Já existe um arquivo com esse nome.")
                : app.t("Use only letters without accents, numbers and _, and don't start with a number.",
                        "Use só letras sem acento, números e _, sem começar por número.")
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
            try playground.exportCargoProject(to: url)
            show(app.t("Exported to \(url.lastPathComponent)", "Exportado em \(url.lastPathComponent)"))
        } catch {
            show(error.localizedDescription, failed: true)
        }
    }

    /// A new notice replaces the previous one and disappears on its own; an error stays twice as long.
    private func show(_ text: String, failed: Bool = false) {
        status = (text, failed)
        statusTimer?.cancel()
        statusTimer = Task {
            try? await Task.sleep(for: .seconds(failed ? 8 : 4))
            guard !Task.isCancelled else { return }
            status = nil
        }
    }

    private var bottomPane: some View {
        @Bindable var playground = self.playground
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
            .padding(.horizontal, 20)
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
                Image(systemName: symbol).accessibilityRemoveTraits(.isSelected).font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                Text(title).font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: active ? .semibold : .regular))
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
        @Bindable var playground = self.playground
        return VStack(alignment: .leading, spacing: 6) {
            Text(MarkdownText.attributed(
                app.t("Text typed here is sent to standard input (`std::io::stdin()`) when you run the program.",
                      "O texto digitado aqui é enviado à entrada padrão (`std::io::stdin()`) ao executar o programa."),
                size: max(12 * min(scale, 1.4), Theme.minimumSize)
            ))
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 20)
            .padding(.top, 10)
            TextEditor(text: $playground.stdin)
                .accessibilityLabel(app.t("Standard input", "Entrada padrão"))
                .font(.system(size: max(12.5 * scale, Theme.minimumSize), design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var output: some View {
        if app.toolchainState.isMissing {
            ToolchainMissing()
        } else if let outcome = playground.outcome {
            ScrollView {
                if playground.analyzed {
                    Label(clippySummary, systemImage: "wand.and.stars")
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding([.horizontal, .top], 20)
                }
                RunOutput(
                    outcome: outcome,
                    fileName: playground.workspace.activeFile,
                    files: playground.fileNames,
                    stopped: playground.stopped,
                    onReveal: { revealLine = LineReveal(line: $0) },
                    onRevealFile: { file, line in
                        playground.selectFile(file)
                        revealLine = LineReveal(line: line)
                    }
                )
                .padding(20)
            }
        } else if playground.running {
            ProgressView(runningText + "…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if playground.stopped {
            StoppedBeforeRunning()
        } else {
            EmptyState(
                symbol: "play.circle",
                title: app.t("Write and run", "Escreva e execute"),
                text: playground.engine == .cargo
                    ? app.t("Use Run (⌘↩) for `cargo run` or Test (⇧⌘↩) for `cargo test`. Add modules in the tab bar or feed text via Input (stdin).",
                            "Use Executar (⌘↩) para `cargo run` ou Testar (⇧⌘↩) para `cargo test`. Crie módulos na barra de abas ou envie dados pela aba Entrada (stdin).")
                    : app.t("Use Run (⌘↩) or Test (⇧⌘↩). rustc compiles edition \(RustToolchain.edition) with multi-file modules, stdin and Debug/Release.",
                            "Use Executar (⌘↩) ou Testar (⇧⌘↩). O rustc compila na edição \(RustToolchain.edition) com vários arquivos, stdin e Depuração/Release.")
            )
        }
    }
}

struct PlaygroundInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(Playground.self) private var playground
    @Environment(\.textScale) private var scale
    @State private var selectedCategory: PlaygroundExperiment.Category? = nil
    @State private var showChapterSamples = false
    @State private var pending: PlaygroundWorkspace?

    private var experiments: [PlaygroundExperiment] {
        let all = playground.experiments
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
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("Playground", "Rascunho"))
                        .font(Theme.panelTitle(scale))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Theme.text)
                    MarkdownText(text: app.t(
                        "Explore interactive experiments, pass `stdin`, add module files, switch Debug/Release or build with **Cargo**. Your project is saved between launches.",
                        "Explore experimentos interativos, envie dados pelo `stdin`, adicione módulos, alterne Depuração/Release ou compile com **Cargo**. O projeto fica salvo entre sessões."), size: 13.5)
                }

                VStack(alignment: .leading, spacing: 10) {
                    LabelText(app.t("Interactive experiments", "Experimentos interativos"))
                    if case .failure(let error) = playground.library {
                        Text(app.t("The experiments couldn’t be loaded: \(error)", "Os experimentos não carregaram: \(error)"))
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                            .foregroundStyle(Theme.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        categoryBar
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(experiments) { exp in
                                ExperimentCard(exp: exp, tags: experimentTags(exp)) {
                                    load(exp.workspace)
                                }
                            }
                        }
                    }
                }

                DisclosureGroup(isExpanded: $showChapterSamples) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(chapterSamples, id: \.title) { sample in
                            ChapterSampleRow(title: sample.title) {
                                load(sample.workspace)
                            }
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
                    """), size: 13)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .confirmationDialog(app.t("Replace the Playground project?", "Trocar o projeto do Rascunho?"),
                            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button(app.t("Replace", "Trocar"), role: .destructive) {
                if let pending { playground.open(pending) }
                pending = nil
            }
        } message: {
            Text(app.t("The current files and input in the Playground will be replaced by the chosen experiment.",
                       "Os arquivos e a entrada atuais do Rascunho dão lugar ao experimento escolhido."))
        }
    }

    private var categoryBar: some View {
        ChipFlowLayout(spacing: 6) {
            categoryChip(title: app.t("All", "Todos"), active: selectedCategory == nil) {
                selectedCategory = nil
            }
            ForEach(PlaygroundExperiment.Category.allCases) { category in
                categoryChip(title: category.title(app.language), active: selectedCategory == category) {
                    selectedCategory = category
                }
            }
        }
    }

    private func categoryChip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? Color.white : Theme.prose)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(active ? Theme.accent : Theme.fill)
                )
                .overlay(
                    Capsule().strokeBorder(active ? Color.clear : Theme.hairline, lineWidth: 1)
                )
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
        if playground.holdsOnlyAnExample {
            playground.open(next)
        } else {
            pending = next
        }
    }
}

private struct ExperimentCard: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let exp: PlaygroundExperiment
    let tags: [String]
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: exp.category.symbol)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(CourseID.rust.accessibleColor)
                        .accessibilityHidden(true)
                    Text(exp.title)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                }
                Text(MarkdownText.attributed(exp.summary, size: max(12 * min(scale, 1.45), Theme.minimumSize)))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !tags.isEmpty {
                    HStack(spacing: 5) {
                        ForEach(tags, id: \.self) { tag in
                            Text(tag)
                                .font(Theme.scaled(10, scale: scale, maxFactor: 1.3, weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(Theme.hairline))
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}

private struct ChapterSampleRow: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "book")
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.prose)
                    .lineLimit(1)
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

/// Wraps filter chips onto multiple lines so that no label is cut in half.
private struct ChipFlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            let right = x + size.width
            maxLineWidth = max(maxLineWidth, right)
            x = right + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : maxLineWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// The tabs that don't fit: they scroll sideways, fade out at the edge where there are more, and
/// the open file's tab comes into view.
private struct ScrollingTabs<Tabs: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hidden = Hidden()
    let active: String
    @ViewBuilder let tabs: Tabs

    private struct Hidden: Equatable {
        var left = false
        var right = false
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal, showsIndicators: false) { tabs }
                .onScrollGeometryChange(for: Hidden.self) {
                    Hidden(left: $0.visibleRect.minX > 1, right: $0.visibleRect.maxX < $0.contentSize.width - 1)
                } action: { _, now in hidden = now }
                .mask {
                    HStack(spacing: 0) {
                        LinearGradient(colors: [hidden.left ? .clear : .black, .black], startPoint: .leading, endPoint: .trailing).frame(width: 28)
                        Color.black
                        LinearGradient(colors: [.black, hidden.right ? .clear : .black], startPoint: .leading, endPoint: .trailing).frame(width: 28)
                    }
                }
                .onChange(of: active, initial: true) {
                    withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) { scroll.scrollTo(active) }
                }
        }
    }
}

extension Playground {
    var menu: MenuContent {
        MenuContent(title: language.t("Playground", "Rascunho"), items: [
            .init(language.t("Run", "Executar"), shortcut: .run) { self.run() },
            .init(language.t("Run Tests", "Testar"), shortcut: KeyboardShortcut(.return, modifiers: [.command, .shift])) { self.runTests() },
            .init(language.t("Stop", "Parar"), shortcut: .stop, enabled: running) { self.stop() },
        ])
    }
}

extension CourseModel {
    /// The `rustc` that was found, with Cargo, rustfmt, and Clippy next to it, if present.
    var rustToolchain: RustToolchain? { toolchainState.toolchain as? RustToolchain }
}
