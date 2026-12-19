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

    /// Os comandos que a vista manda à página: a vista os roda e esvazia a fila.
    @ObservationIgnored var send: ((String) -> Void)?

    init(engine: EditorEngine, progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.engine = engine
        self.progress = progress
        self.language = language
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
        guard page == nil, !building else { return }
        await rebuild(keepingText: false)
    }

    func reload(language next: AppLanguage) {
        language = next
        Task { await rebuild(keepingText: true) }
    }

    /// Monta a página outra vez. Com `keepingText`, o texto de agora passa para a nova página, mesmo
    /// sem `:w`.
    private func rebuild(keepingText: Bool) async {
        building = true
        defer { building = false }
        var text = savedText
        if keepingText, let current = await currentText() { text = current }
        let title = t("Pocket Editor", "Editor de bolso")
        switch await engine.page(mine: minePieces, text: text, buffer: buffer.rawValue, title: title, language: language) {
        case .success(let built):
            failure = nil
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
        progress.setExtra("text", .null)
        savedNote = nil
        send?("__page.reset(\(Self.jsString(Self.sample(language))))")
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

    static func jsString(_ text: String) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [text])) ?? Data("[\"\"]".utf8)
        return String(String(decoding: data, as: UTF8.self).dropFirst().dropLast())
    }
}
