import Foundation
import JavaScriptCore
import LearnCore
import PieceCore

/// What the pocket editor's page receives: the whole HTML, with the script and the style inside.
public struct EditorPage: Sendable, Hashable {
    public let html: String
    /// A learner piece that did not load: the page goes on with the reference in its place.
    public let refused: CompileError?
}

/// Builds the pocket editor's page and runs the piece tests. The editor itself runs in the page, in
/// WebKit; here the learner's pieces are only compiled and checked in a JavaScriptCore context
/// before they go there, so an error shows up as a compile error.
public final class EditorEngine: @unchecked Sendable {
    /// Time limit for a learner's file to load, not counting the tests. It is CPU time of the
    /// JavaScript thread, as `Watchdog` measures it: with the machine under load, the cutoff comes
    /// later in wall-clock time.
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

    /// The page with the reference pieces and, in their place, the learner's in `mine`. `title`
    /// goes into `<title>`, `text` is what the editor opens and `buffer` the structure that holds
    /// the text (`lines`, `gap` or `pieces`).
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
