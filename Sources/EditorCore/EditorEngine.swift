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
    /// Prazo para um arquivo do aluno carregar, sem contar os testes.
    private let loadLimit: TimeInterval = 5

    public let pieces: PieceRunner
    private let sources: EditorSources
    private let kernel: PieceScript
    private let piecesScript: PieceScript
    private let reference: PieceScript
    private let page: PieceScript

    public init(sources: EditorSources) {
        self.sources = sources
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
            switch install(mine, after: scripts, language: language) {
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
        scripts.append("__page.start(\(Self.jsString(text)), \(Self.jsString(language.rawValue)), \(Self.jsString(buffer)));")
        let html = sources.html
            .replacingOccurrences(of: "/*TITLE*/", with: Self.htmlEscaped(title))
            .replacingOccurrences(of: "/*STYLE*/", with: sources.css)
            .replacingOccurrences(of: "/*SCRIPT*/", with: scripts.joined(separator: "\n;\n").replacingOccurrences(of: "</script", with: "<\\/script"))
        return .success(EditorPage(html: html, refused: refused))
    }

    /// Os arquivos do aluno embrulhados e a troca das peças pelo nome, num script só. Antes de ir
    /// para a página, cada arquivo roda num contexto do JavaScriptCore com prazo: um que lança
    /// exceção ou não termina de carregar fica de fora, e a página usa a referência. Um `class` ou
    /// `function` do topo é uma variável global, e a atribuição alcança quem a chama por nome: é
    /// assim que a `Doc` passa a usar a `PieceTable` do aluno.
    private func install(_ mine: [MinePiece], after scripts: [String], language: AppLanguage) -> Result<String, CompileError> {
        let names: [String]
        do { names = try pieces.exportedNames() } catch { return .failure(CompileError(file: "", message: "\(error)", line: nil)) }
        guard let ctx = JSContext(virtualMachine: JSVirtualMachine()) else {
            return .failure(CompileError(file: "", message: EngineFailure.noContext.description, line: nil))
        }
        let watchdog = Watchdog(context: ctx)
        for js in scripts { ctx.evaluateScript(js) }

        var out = ["var __user = [];", "var __pieces = Object.assign({}, __reference);"]
        ctx.evaluateScript(out.joined(separator: "\n"))
        let quiet = "{log(){},info(){},debug(){},warn(){},error(){}}"
        for (index, piece) in mine.enumerated() {
            let js: String
            switch pieces.strip(piece.file, language: language) {
            case .success(let code): js = code
            case .failure(let error): return .failure(error)
            }
            let file = PieceRunner.wrap(js, names: names, console: quiet)
            let swaps = piece.names.filter(names.contains).map {
                "if (typeof __user[\(index)].\($0) === 'function') { \($0) = __user[\(index)].\($0); __pieces.\($0) = \($0); }"
            }
            watchdog.arm(seconds: loadLimit)
            ctx.evaluateScript(file, withSourceURL: URL(string: "user/\(piece.file.name).ts"))
            watchdog.disarm()
            if watchdog.fired {
                return .failure(CompileError(file: piece.file.name, message: language.t(
                    "The file did not finish loading: there is an infinite loop outside functions.",
                    "O arquivo não terminou de carregar: há um laço sem fim fora das funções."
                ), line: nil))
            }
            if let e = ctx.exception {
                return .failure(PieceRunner.compileError(e, file: piece.file.name))
            }
            ctx.evaluateScript(swaps.joined(separator: "\n"))
            out.append(file)
            out.append(contentsOf: swaps)
        }
        return .success(out.joined(separator: "\n"))
    }

    static func jsString(_ text: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [text], options: [])
        let array = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
        return String(array.dropFirst().dropLast()).replacingOccurrences(of: "</", with: "<\\/")
    }

    static func htmlEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
