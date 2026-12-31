import AppKit
import EditorCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import UniformTypeIdentifiers

/// What the page sends after each key: the editor state the panel shows.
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

    /// The buffer structure from the inside; the fields depend on `kind`.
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
    /// The last operator's range among the tape's keys; `at` is the key that closed it.
    let range: LastRange?
    /// The tape key whose screen is on view, or nil for the current one.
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

/// The pocket editor lab: the editor runs in a WebKit page, with the reference pieces or the
/// learner's; here stays what the page needs (the HTML, the text, the buffer) and what it reports.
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

    /// The built page; changes when the pieces, the language or the initial text change.
    private(set) var page: EditorPage?
    @ObservationIgnored private(set) lazy var web = EditorWebPage(lab: self)
    private(set) var failure: String?
    private(set) var state: PageState?
    private(set) var savedNote: String?
    private var building = false
    /// The learner's pieces the page was built with. Solving a piece again doesn't rebuild the page
    /// right away: the next time the lab appears, it compares and rebuilds.
    @ObservationIgnored private var builtWith: [MinePiece] = []

    /// The final challenge in progress: the step, the choice made in it, how many were answered and
    /// how many were right. Opened at a later step (`-step`), the earlier ones count as done, not
    /// as answered.
    struct ChallengeRun: Equatable {
        var step = 0
        var picked: Int?
        var answered = 0
        var right = 0
    }

    private(set) var challenge: Challenge?
    private(set) var challengeRun: ChallengeRun?
    /// The challenge is still going to ask how many pieces the text is in, and the side panel would
    /// show the answer.
    var isAskingForPieces: Bool {
        guard let run = challengeRun, let asked = challenge?.steps.firstIndex(where: { $0.asks == .pieces }) else { return false }
        return run.step < asked || run.step == asked && run.picked == nil
    }
    /// What to send the page as soon as it finishes loading.
    @ObservationIgnored private var onLoad: [String] = []
    @ObservationIgnored private var pageReady = false

    /// The text the page was built with: it applies while the page hasn't loaded.
    @ObservationIgnored private var builtText: String?
    /// The last text that came from the progress or went to it. A different text hasn't been saved yet.
    @ObservationIgnored private var lastSaved: String?
    @ObservationIgnored private var textBeforeChallenge: String?
    /// The editor from before the page was built again, or from before the challenge: besides the
    /// text, the cursor, the undo and the register.
    @ObservationIgnored private var builtSession: String?
    @ObservationIgnored private var sessionBeforeChallenge: String?

    init(engine: EditorEngine, progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.engine = engine
        self.progress = progress
        self.language = language
        // -scenario challenge -step 3: the challenge open at the third step, with the first two done.
        if launch.scenario == "challenge" {
            startChallenge(at: max(0, (launch.step ?? 1) - 1))
        }
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    var refused: CompileError? { page?.refused }

    /// With the learner's pieces that passed everything in place of the reference ones. Switching
    /// builds the page again, with the current text.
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

    /// The text the editor opens: the last `:w`, or the language's example.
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

    // MARK: The page

    func loadIfNeeded() async {
        guard page == nil else { return await refreshPieces() }
        guard !building else { return }
        await rebuild(text: nil)
    }

    /// Rebuilds the page, with the current text, if the learner's pieces changed since the last build.
    func refreshPieces() async {
        guard page != nil, !building, minePieces != builtWith else { return }
        await rebuildKeepingText()
    }

    private func rebuildKeepingText() async {
        let session = await currentSession()
        await rebuild(text: currentText(), session: session)
    }

    /// Another language has other progress, and opens with its text. What hasn't been saved yet
    /// stays, and so does the saved text, if there is none there. The challenge goes on at the step
    /// it was on.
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

    /// The page finished loading: what was waiting for it goes now.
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

    /// Builds the page again, with `text` or, without it, with what is saved. The `session` goes
    /// along with `text`: it is the same editor, with the undo and the cursor.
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

    /// The text of the current page, as `:w` would save it.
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

    // MARK: What the page reports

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
            // The saved notice lasts until the first change.
            if state?.modified == false, next?.modified == true { savedNote = nil }
            state = next
        }
    }

    // MARK: Actions

    /// Goes back to the example text and forgets what `:w` saved.
    func resetText() {
        challengeRun = nil
        progress.setExtra("text", .null)
        lastSaved = savedText
        savedNote = nil
        sendOrQueue("__page.reset(\(Self.jsString(Self.sample(language))))")
    }

    /// Opens a copy of a text file. `:w` saves the copy in the course, never the original.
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

    /// Writes the whole page to an HTML file that opens in any browser, with the pieces in use.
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

    // MARK: Final challenge

    /// Opens the challenge text, without touching what `:w` saved, and performs the steps before `step`.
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

    /// Answers the current step; the page performs the keys so the learner sees the result.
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

    /// Leaves the challenge and goes back to the editor from before it, with the text and the undo.
    func endChallenge() {
        challengeRun = nil
        if let session = sessionBeforeChallenge {
            sendOrQueue("__page.restore(\(Self.jsString(session)))")
        } else {
            sendOrQueue("__page.reset(\(Self.jsString(textBeforeChallenge ?? savedText)))")
        }
    }

    /// The challenge text from the start, with the keys of the steps up to `last`: what the learner
    /// typed in between, or a page built again, doesn't change the next step's answer.
    private func replay(_ challenge: Challenge, through last: Int) {
        let keys = challenge.steps.prefix(max(0, last + 1)).map(\.keys).joined()
        sendOrQueue("__page.reset(\(Self.jsString(challenge.text)))")
        if !keys.isEmpty { sendOrQueue("__page.send(\(Self.jsString(keys)))") }
    }

    /// Shows on the page the screen right after key `index` of the tape; nil goes back to the current one.
    func peek(_ index: Int?) {
        if pageReady { web.run("__page.peek(\(index.map(String.init) ?? "null"))") }
    }

    static func jsString(_ text: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [text])) ?? Data("[\"\"]".utf8)
        return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
    }
}
