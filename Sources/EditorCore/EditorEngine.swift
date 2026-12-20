import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// O que a página do Editor de bolso recebe: o HTML inteiro, com o script e o estilo dentro.
public struct EditorPage: Sendable, Hashable {
    public let html: String
    /// Uma peça do aluno que não carregou: a página segue com a referência no lugar dela.
    public let refused: CompileError?
}

/// Monta a página do Editor de bolso e roda os testes das peças. O editor em si roda na página,
/// no WebKit; aqui as peças do aluno só são compiladas e conferidas num contexto do
/// JavaScriptCore antes de irem para lá, para um erro aparecer como erro de compilação.
public final class EditorEngine: @unchecked Sendable {
    /// Prazo para um arquivo do aluno carregar, sem contar os testes. É tempo de CPU da thread
    /// do JavaScript, como o `Watchdog` mede: com a máquina carregada, o corte chega mais tarde
    /// no relógio de parede.
    private let loadLimit: TimeInterval

    public let pieces: PieceRunner
    private let sources: EditorSources
    private let kernel: PieceScript
    private let piecesScript: PieceScript
    private let reference: PieceScript
    private let page: PieceScript

    public init(sources: EditorSources, loadLimit: TimeInterval = 5) {
        self.sources = sources
        self.loadLimit = loadLimit
        kernel = PieceScript(name: "kernel", source: sources.kernel)
        piecesScript = PieceScript(name: "pieces", source: sources.pieces)
        reference = PieceScript(name: "reference", source: sources.reference)
        page = PieceScript(name: "page", source: sources.page)
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [kernel, piecesScript, PieceScript(name: "vimcases", source: sources.vimCases),
                                          PieceScript(name: "testkit", source: sources.testkit), reference],
                             harness: sources.harness)
    }

    /// A página com as peças de referência e, no lugar delas, as do aluno em `mine`. `title` vai
    /// para o `<title>`, `text` é o que o editor abre e `buffer` a estrutura que guarda o texto
    /// (`lines`, `gap` ou `pieces`).
    public func page(mine: [MinePiece], text: String, buffer: String, title: String, language: AppLanguage) async -> Result<EditorPage, EngineFailure> {
        await pieces.perform { self.build(mine: mine, text: text, buffer: buffer, title: title, language: language) }
    }

    private func build(mine: [MinePiece], text: String, buffer: String, title: String, language: AppLanguage) -> Result<EditorPage, EngineFailure> {
        var scripts: [String] = []
        do {
            for script in [kernel, piecesScript, reference] { scripts.append(try pieces.compiled(script)) }
        } catch let failure as EngineFailure {
            return .failure(failure)
        } catch {
            return .failure(.message("\(error)"))
        }
        var refused: CompileError?
        if !mine.isEmpty {
            switch pieces.pageScript(installing: mine, after: scripts, loadLimit: loadLimit, language: language) {
            case .success(let user): scripts.append(user)
            case .failure(let error): refused = error
            }
        }
        if mine.isEmpty || refused != nil { scripts.append("var __pieces = __reference;") }
        do {
            scripts.append(try pieces.compiled(page))
        } catch {
            return .failure(.message("\(error)"))
        }
        scripts.append("__page.start(\(PieceRunner.jsString(text)), \(PieceRunner.jsString(language.rawValue)), \(PieceRunner.jsString(buffer)));")
        let html = sources.html
            .replacingOccurrences(of: "/*TITLE*/", with: PieceRunner.htmlEscaped(title))
            .replacingOccurrences(of: "/*STYLE*/", with: sources.css)
            .replacingOccurrences(of: "/*SCRIPT*/", with: scripts.joined(separator: "\n;\n").replacingOccurrences(of: "</script", with: "<\\/script"))
        return .success(EditorPage(html: html, refused: refused))
    }
}
