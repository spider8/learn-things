import AppKit
import EditorCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import UniformTypeIdentifiers

/// O que a página manda depois de cada tecla: o estado do editor que o painel mostra.
struct PageState: Decodable, Equatable {
    struct Cursor: Decodable, Equatable {
        let row: Int
        let col: Int
    }

    struct Register: Decodable, Equatable {
        let text: String
        let linewise: Bool
    }

    struct Key: Decodable, Equatable {
        let key: String
        let mode: String
        let pending: String
        let beep: Bool
    }

    struct Piece: Decodable, Equatable {
        let source: String
        let start: Int
        let length: Int
        let text: String
    }

    /// A estrutura do buffer por dentro; os campos dependem de `kind`.
    struct Buffer: Decodable, Equatable {
        let kind: String
        let lines: Int?
        let size: Int?
        let gapStart: Int?
        let gapEnd: Int?
        let before: String?
        let after: String?
        let original: Int?
        let added: Int?
        let pieces: [Piece]?
    }

    let mode: String
    let pending: String
    let cursor: Cursor
    let want: Int
    let lines: Int
    let length: Int
    let register: Register?
    let message: String
    let error: String?
    let modified: Bool
    let buffer: Buffer
    let undo: Int
    let redo: Int
    let dot: String?
    let keys: [Key]
    /// O trecho do último operador entre as teclas da fita; `at` é a tecla que o fechou.
    let range: LastRange?
    /// A tecla da fita cuja tela está à mostra, ou nil para a de agora.
    let peek: Int?

    struct LastRange: Decodable, Equatable {
        let at: Int
        let kind: String
        let start: Cursor
        let end: Cursor?
        let first: Int?
        let last: Int?
    }
}

/// O laboratório Editor de bolso: o editor roda numa página do WebKit, com as peças de referência
/// ou as do aluno; aqui fica o que a página precisa (o HTML, o texto, o buffer) e o que ela conta.
@MainActor
@Observable
final class PocketLab {
    enum Buffer: String, CaseIterable, Hashable {
        case lines, gap, pieces
    }

    let engine: EditorEngine
    private let progress: PieceProgressStore
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    /// A página montada; muda quando as peças, o idioma ou o texto inicial mudam.
    private(set) var page: EditorPage?
    /// Muda a cada página nova, para a vista recarregar mesmo com o mesmo HTML.
    private(set) var generation = 0
    private(set) var failure: String?
    private(set) var state: PageState?
    private(set) var savedNote: String?
    private var building = false
    /// As peças do aluno com que a página foi montada. Resolver uma peça de novo não remonta a
    /// página na hora: a próxima vez que o laboratório aparece, ele compara e remonta.
    @ObservationIgnored private var builtWith: [MinePiece] = []

    /// O desafio final em curso: o passo, a escolha feita nele, quantas respondeu e quantas acertou.
    /// Aberto num passo adiante (`-step`), os de antes contam como feitos, não como respondidos.
    struct ChallengeRun: Equatable {
        var step = 0
        var picked: Int?
        var answered = 0
        var right = 0
    }

    private(set) var challenge: Challenge?
    private(set) var challengeRun: ChallengeRun?
    /// O que mandar à página assim que ela terminar de carregar.
    @ObservationIgnored private var onLoad: [String] = []
    @ObservationIgnored private var pageReady = false

    /// Os comandos que a vista manda à página: a vista os roda e esvazia a fila.
    @ObservationIgnored var send: ((String) -> Void)?

    init(engine: EditorEngine, progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.engine = engine
        self.progress = progress
        self.language = language
        // -scenario challenge -step 3: o desafio aberto no terceiro passo, com os dois primeiros feitos.
        if launch.scenario == "challenge" {
            startChallenge(at: max(0, (launch.step ?? 1) - 1))
        }
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    var refused: CompileError? { page?.refused }

    /// Com as peças do aluno que passaram em tudo no lugar das de referência. Trocar monta a
    /// página de novo, com o texto de agora.
    var myPieces: Bool {
        get { progress.extra("myPieces")?.bool ?? false }
        set {
            guard newValue != myPieces else { return }
            progress.setExtra("myPieces", .bool(newValue))
            Task { await rebuild(keepingText: true) }
        }
    }

    var buffer: Buffer {
        get { progress.extra("buffer")?.string.flatMap(Buffer.init) ?? .pieces }
        set {
            guard newValue != buffer else { return }
            progress.setExtra("buffer", .string(newValue.rawValue))
            send?("__page.setBuffer('\(newValue.rawValue)')")
        }
    }

    var minePieces: [MinePiece] { myPieces ? (course?.minePieces ?? []) : [] }

    /// O texto que o editor abre: o último `:w`, ou o exemplo do idioma.
    var savedText: String {
        progress.extra("text")?.string ?? Self.sample(language)
    }

    static func sample(_ language: AppLanguage) -> String {
        language.t(
            """
            color = "green"
            function add(a, b) {
            \treturn a + b;
            }

            A pocket editor. Try cw, dap,
            ci", u and the dot. Save with :w.

            """,
            """
            cor = "verde"
            function soma(a, b) {
            \treturn a + b;
            }

            Um editor de bolso. Experimente cw,
            dap, ci", u e o ponto. Grave com :w.

            """
        )
    }

    // MARK: A página

    func loadIfNeeded() async {
        guard page == nil else { return await refreshPieces() }
        guard !building else { return }
        await rebuild(keepingText: false)
    }

    /// Remonta a página, com o texto de agora, se as peças do aluno mudaram desde a última montagem.
    func refreshPieces() async {
        guard page != nil, !building, minePieces != builtWith else { return }
        await rebuild(keepingText: true)
    }

    func reload(language next: AppLanguage) {
        language = next
        if challengeRun != nil {
            challengeRun = nil
            onLoad = ["__page.reset(\(Self.jsString(savedText)))"]
        }
        Task { await rebuild(keepingText: true) }
    }

    /// A página terminou de carregar: o que esperava por ela vai agora.
    func pageLoaded() {
        pageReady = true
        let pending = onLoad
        onLoad = []
        for js in pending { send?(js) }
    }

    private func sendOrQueue(_ js: String) {
        if let send, pageReady { send(js) } else { onLoad.append(js) }
    }

    /// Monta a página outra vez. Com `keepingText`, o texto de agora passa para a nova página, mesmo
    /// sem `:w`.
    private func rebuild(keepingText: Bool) async {
        building = true
        defer { building = false }
        let mine = minePieces
        builtWith = mine
        var text = savedText
        if keepingText, let current = await currentText() { text = current }
        let title = t("Pocket Editor", "Editor de bolso")
        switch await engine.page(mine: mine, text: text, buffer: buffer.rawValue, title: title, language: language) {
        case .success(let built):
            failure = nil
            pageReady = false
            page = built
            generation += 1
        case .failure(let error):
            failure = t("The editor failed to load: \(error)", "O editor não carregou: \(error)")
        }
    }

    /// O texto da página de agora, como o `:w` gravaria. A vista responde por `textProvider`.
    @ObservationIgnored var textProvider: (() async -> String?)?

    private func currentText() async -> String? {
        await textProvider?()
    }

    // MARK: O que a página conta

    func received(_ message: [String: Any]) {
        if let content = message["write"] as? String {
            progress.setExtra("text", .string(content))
            progress.flush()
            savedNote = t("Saved. The Pocket Editor opens with this text next time.",
                          "Gravado. O Editor de bolso abre com este texto da próxima vez.")
        }
        if let raw = message["state"], JSONSerialization.isValidJSONObject(raw),
           let data = try? JSONSerialization.data(withJSONObject: raw) {
            state = try? JSONDecoder().decode(PageState.self, from: data)
        }
    }

    // MARK: Ações

    /// Volta ao texto de exemplo e esquece o que o `:w` gravou.
    func resetText() {
        challengeRun = nil
        progress.setExtra("text", .null)
        savedNote = nil
        send?("__page.reset(\(Self.jsString(Self.sample(language))))")
    }

    /// Abre uma cópia de um arquivo de texto. O `:w` grava a cópia no curso, nunca o original.
    func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.text]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = t("The editor opens a copy: :w saves it in the course, never in the file.",
                          "O editor abre uma cópia: o :w grava no curso, nunca no arquivo.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        switch TextFile.read(url) {
        case .success(let text):
            challengeRun = nil
            progress.setExtra("text", .string(text))
            progress.flush()
            failure = nil
            savedNote = t("Opened a copy of \(url.lastPathComponent). :w saves the copy; the file stays as it was.",
                          "Aberta uma cópia de \(url.lastPathComponent). O :w grava a cópia; o arquivo fica como estava.")
            send?("__page.reset(\(Self.jsString(text)))")
        case .failure(let reason):
            savedNote = nil
            failure = reason.message(language)
        }
    }

    /// Grava a página inteira num arquivo HTML que abre em qualquer navegador, com as peças em uso.
    func exportPage() async {
        let text = await currentText() ?? savedText
        let title = t("Pocket Editor", "Editor de bolso")
        guard case .success(let built) = await engine.page(mine: minePieces, text: text, buffer: buffer.rawValue, title: title, language: language) else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = t("editor.html", "editor.html")
        panel.allowedContentTypes = [.html]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Data(built.html.utf8).write(to: url)
            savedNote = t("Exported. Open the file in any browser.", "Exportado. Abra o arquivo em qualquer navegador.")
        } catch {
            failure = t("Could not save: \(error.localizedDescription)", "Não deu para salvar: \(error.localizedDescription)")
        }
    }

    func dismissNote() { savedNote = nil }

    // MARK: Desafio final

    /// Abre o texto do desafio, sem tocar no que o `:w` gravou, e faz os passos antes de `step`.
    func startChallenge(at step: Int = 0) {
        guard let loaded = try? Challenge.load(from: EditorSources.resourceDirectory, language: language) else {
            failure = t("The final challenge did not load.", "O desafio final não carregou.")
            return
        }
        challenge = loaded
        let start = min(step, loaded.steps.count - 1)
        challengeRun = ChallengeRun(step: start)
        savedNote = nil
        replay(loaded, through: start - 1)
    }

    /// Responde o passo de agora; a página faz as teclas para o aluno ver o resultado.
    func pick(_ choice: Int) {
        guard let challenge, var run = challengeRun, run.picked == nil, run.step < challenge.steps.count else { return }
        run.picked = choice
        run.answered += 1
        if choice == challenge.steps[run.step].answer { run.right += 1 }
        challengeRun = run
        replay(challenge, through: run.step)
    }

    func nextStep() {
        guard var run = challengeRun, run.picked != nil else { return }
        run.step += 1
        run.picked = nil
        challengeRun = run
    }

    /// Sai do desafio e volta ao texto de antes dele.
    func endChallenge() {
        challengeRun = nil
        sendOrQueue("__page.reset(\(Self.jsString(savedText)))")
    }

    /// O texto do desafio do começo, com as teclas dos passos até `last`: o que o aluno digitou
    /// no meio, ou uma página montada de novo, não muda a resposta do passo seguinte.
    private func replay(_ challenge: Challenge, through last: Int) {
        let keys = challenge.steps.prefix(max(0, last + 1)).map(\.keys).joined()
        sendOrQueue("__page.reset(\(Self.jsString(challenge.text)))")
        if !keys.isEmpty { sendOrQueue("__page.send(\(Self.jsString(keys)))") }
    }

    /// Mostra na página a tela logo depois da tecla `index` da fita; nil volta para a de agora.
    func peek(_ index: Int?) {
        send?("__page.peek(\(index.map(String.init) ?? "null"))")
    }

    static func jsString(_ text: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [text])) ?? Data("[\"\"]".utf8)
        return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
    }
}
