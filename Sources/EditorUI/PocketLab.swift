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
    @ObservationIgnored private(set) lazy var web = EditorWebPage(lab: self)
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
    /// O desafio ainda vai perguntar em quantos pedaços o texto está, e o painel ao lado mostraria a resposta.
    var isAskingForPieces: Bool {
        guard let run = challengeRun, let asked = challenge?.steps.firstIndex(where: { $0.asks == .pieces }) else { return false }
        return run.step < asked || run.step == asked && run.picked == nil
    }
    /// O que mandar à página assim que ela terminar de carregar.
    @ObservationIgnored private var onLoad: [String] = []
    @ObservationIgnored private var pageReady = false

    /// O texto com que a página foi montada: vale enquanto ela não carrega.
    @ObservationIgnored private var builtText: String?
    /// O último texto que veio do progresso ou foi para ele. Um texto diferente ainda não foi gravado.
    @ObservationIgnored private var lastSaved: String?
    @ObservationIgnored private var textBeforeChallenge: String?
    /// O editor de antes de a página ser montada de novo, ou de antes do desafio: além do texto, o
    /// cursor, o desfazer e o registrador.
    @ObservationIgnored private var builtSession: String?
    @ObservationIgnored private var sessionBeforeChallenge: String?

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
            Task { await rebuildKeepingText() }
        }
    }

    var buffer: Buffer {
        get { progress.extra("buffer")?.string.flatMap(Buffer.init) ?? .pieces }
        set {
            guard newValue != buffer else { return }
            progress.setExtra("buffer", .string(newValue.rawValue))
            sendOrQueue("__page.setBuffer('\(newValue.rawValue)')")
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
            color = "verde"
            function add(a, b) {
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
        await rebuild(text: nil)
    }

    /// Remonta a página, com o texto de agora, se as peças do aluno mudaram desde a última montagem.
    func refreshPieces() async {
        guard page != nil, !building, minePieces != builtWith else { return }
        await rebuildKeepingText()
    }

    private func rebuildKeepingText() async {
        let session = await currentSession()
        await rebuild(text: currentText(), session: session)
    }

    /// Outro idioma tem outro progresso, e abre com o texto dele. O que ainda não foi gravado fica, e também o
    /// gravado, se lá não há nenhum. O desafio segue no passo em que estava.
    func reload(language next: AppLanguage) {
        let sample = Self.sample(language)
        language = next
        let run = challengeRun
        onLoad = []
        guard page != nil || building else { return }
        Task {
            var session = run != nil ? sessionBeforeChallenge : await currentSession()
            var text = run != nil ? textBeforeChallenge : await currentText()
            if text == lastSaved {
                if progress.extra("text")?.string == nil, let own = text, own != sample {
                    progress.setExtra("text", .string(own))
                } else {
                    (text, session) = (nil, nil)
                }
            }
            await rebuild(text: text, session: session)
            guard let run, challengeRun != nil, let loaded = try? Challenge.load(from: EditorSources.resourceDirectory, language: next) else { return }
            (textBeforeChallenge, sessionBeforeChallenge) = (text, session)
            challenge = loaded
            replay(loaded, through: run.picked == nil ? run.step - 1 : run.step)
        }
    }

    func progressWasReset() {
        leaveChallenge()
        savedNote = nil
        guard page != nil || building else { return }
        Task { await rebuild(text: nil) }
    }

    private func leaveChallenge() {
        guard challengeRun != nil else { return }
        challengeRun = nil
        onLoad = []
    }

    /// A página terminou de carregar: o que esperava por ela vai agora.
    func pageLoaded() {
        pageReady = true
        if let session = builtSession { web.run("__page.restore(\(Self.jsString(session)))") }
        builtSession = nil
        let pending = onLoad
        onLoad = []
        for js in pending { web.run(js) }
    }

    private func sendOrQueue(_ js: String) {
        if pageReady { web.run(js) } else { onLoad.append(js) }
    }

    /// Monta a página outra vez, com `text` ou, sem ele, com o que está gravado. A `session` acompanha
    /// o `text`: é o mesmo editor, com o desfazer e o cursor.
    private func rebuild(text unsaved: String?, session: String? = nil) async {
        building = true
        defer { building = false }
        let mine = minePieces
        builtWith = mine
        if unsaved == nil { lastSaved = savedText }
        let text = unsaved ?? savedText
        let title = t("Pocket Editor", "Editor de bolso")
        switch await engine.page(mine: mine, text: text, buffer: buffer.rawValue, title: title, language: language) {
        case .success(let built):
            failure = nil
            pageReady = false
            page = built
            builtText = text
            builtSession = unsaved == nil ? nil : session
            web.load(built.html)
        case .failure(let error):
            failure = t("The editor failed to load: \(error)", "O editor não carregou: \(error)")
        }
    }

    /// O texto da página de agora, como o `:w` gravaria.
    private func currentText() async -> String? {
        guard pageReady else { return builtText }
        return await withCheckedContinuation { continuation in
            web.text { continuation.resume(returning: $0) }
        }
    }

    private func currentSession() async -> String? {
        guard pageReady else { return builtSession }
        return await withCheckedContinuation { continuation in
            web.session { continuation.resume(returning: $0) }
        }
    }

    // MARK: O que a página conta

    func received(_ message: [String: Any]) {
        if let content = message["write"] as? String {
            progress.setExtra("text", .string(content))
            progress.flush()
            lastSaved = content
            savedNote = t("Saved. The Pocket Editor opens with this text next time.",
                          "Gravado. O Editor de bolso abre com este texto da próxima vez.")
        }
        if let raw = message["state"], JSONSerialization.isValidJSONObject(raw),
           let data = try? JSONSerialization.data(withJSONObject: raw) {
            let next = try? JSONDecoder().decode(PageState.self, from: data)
            // O aviso de gravado vale até a primeira mudança.
            if state?.modified == false, next?.modified == true { savedNote = nil }
            state = next
        }
    }

    // MARK: Ações

    /// Volta ao texto de exemplo e esquece o que o `:w` gravou.
    func resetText() {
        challengeRun = nil
        progress.setExtra("text", .null)
        lastSaved = savedText
        savedNote = nil
        sendOrQueue("__page.reset(\(Self.jsString(Self.sample(language))))")
    }

    /// Abre uma cópia de um arquivo de texto. O `:w` grava a cópia no curso, nunca o original.
    func openFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.text]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = t("The editor opens a copy, which replaces the text in the editor and the one saved with :w. The file itself never changes.",
                          "O editor abre uma cópia, que toma o lugar do texto do editor e do gravado com :w. O arquivo nunca muda.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        switch TextFile.read(url) {
        case .success(let text):
            challengeRun = nil
            progress.setExtra("text", .string(text))
            progress.flush()
            lastSaved = text
            failure = nil
            savedNote = t("Opened a copy of \(url.lastPathComponent). :w saves the copy; the file stays as it was.",
                          "Aberta uma cópia de \(url.lastPathComponent). O :w grava a cópia; o arquivo fica como estava.")
            sendOrQueue("__page.reset(\(Self.jsString(text)))")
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
        if challengeRun == nil {
            textBeforeChallenge = builtText
            sessionBeforeChallenge = builtSession
            builtSession = nil
            if pageReady {
                web.session { [weak self] in self?.sessionBeforeChallenge = $0 }
                web.text { [weak self] in self?.textBeforeChallenge = $0 }
            }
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

    /// Sai do desafio e volta ao editor de antes dele, com o texto e o desfazer.
    func endChallenge() {
        challengeRun = nil
        if let session = sessionBeforeChallenge {
            sendOrQueue("__page.restore(\(Self.jsString(session)))")
        } else {
            sendOrQueue("__page.reset(\(Self.jsString(textBeforeChallenge ?? savedText)))")
        }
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
        if pageReady { web.run("__page.peek(\(index.map(String.init) ?? "null"))") }
    }

    static func jsString(_ text: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [text])) ?? Data("[\"\"]".utf8)
        return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
    }
}
