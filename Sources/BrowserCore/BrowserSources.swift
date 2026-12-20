import Foundation
import LearnCore
import PieceCore

/// Os fontes do navegador: o sucrase, as fontes de bolso, o núcleo que junta as peças, as peças de
/// referência e o que os testes usam.
public struct BrowserSources: Sendable {
    public let sucrase: String
    /// A tabela das fontes de bolso, gerada do CoreText pelo `tools/browser/fonts.swift`.
    public let fonts: String
    /// Os tipos, a medida do texto e o `render`: o que liga as peças e não é peça do aluno.
    public let kernel: String
    /// As doze peças de referência, cortadas pelos marcadores `Checkpoint N`.
    public let pieces: String
    /// Páginas e o que o WebKit fez com cada uma, gravadas pelo `tools/browser/conform.swift --write`.
    public let webkitCases: String
    /// Os testes de tokenizador e de árvore do html5lib, filtrados pelo `tools/browser/suites.mjs`.
    public let html5lib: String
    /// Os casos de URL do WPT, filtrados pelo mesmo `suites.mjs`.
    public let urlCases: String
    /// O que os testes das peças usam além das peças: o juiz que compara com o WebKit e as
    /// conferências das suítes.
    public let testkit: String
    /// A lista das peças que o aluno troca, em `__reference`.
    public let reference: String
    /// O script da página do Navegador de bolso: os dois lados, os cliques e o estado do painel.
    public let page: String
    /// O HTML e o CSS da página, com os lugares onde o script e o estilo entram.
    public let html: String
    public let css: String
    public let harness: String

    public static func load(from resources: URL) throws -> BrowserSources {
        func read(_ path: String) throws -> String {
            try String(contentsOf: resources.appendingPathComponent(path), encoding: .utf8)
        }
        return BrowserSources(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            fonts: try read("js/fonts.ts"),
            kernel: try read("js/kernel.ts"),
            pieces: try read("js/pieces.ts"),
            webkitCases: try read("js/webkitcases.ts"),
            html5lib: try read("js/html5lib.ts"),
            urlCases: try read("js/urlcases.ts"),
            testkit: try read("js/testkit.ts"),
            reference: try read("js/reference.ts"),
            page: try read("web/page.ts"),
            html: try read("web/browser.html"),
            css: try read("web/browser.css"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/browser`: `js/`, `web/`, `site/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .browser) }

    /// As páginas do site de bolso num idioma, pelo nome do arquivo: o que o navegador abre em
    /// `http://pocket.test/`.
    public static func site(from resources: URL, language: AppLanguage) throws -> [String: String] {
        let folder = resources.appendingPathComponent("site").appendingPathComponent(language.rawValue)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".html") }
        var pages: [String: String] = [:]
        for name in names {
            pages[name] = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        }
        return pages
    }
}

/// As partes do curso, cada uma com `checkpoints/` e `readings/` em `<idioma>/<parte>/`. As peças
/// de todas estão no mesmo `pieces.ts`, numeradas de 1 a 12. As partes entram aqui à medida que o
/// curso as ganha.
public enum BrowserPart: String, Sendable, CaseIterable {
    /// Do texto à árvore: o tokenizador e a árvore.
    case markup
    /// Do CSS ao estilo: o parser de CSS, os seletores e a cascata.
    case style
    /// Caixas e linhas: a árvore de caixas, os blocos, a quebra de linhas e o layout em linha.
    case layout
    /// Pixels e cliques: a lista de pintura, o teste de clique e a navegação.
    case pixels

    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        resources.appendingPathComponent(language.rawValue).appendingPathComponent(rawValue).appendingPathComponent(name)
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: BrowserSources, part: BrowserPart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: sources.pieces, language: language)
    }

    static func items(from resources: URL, part: BrowserPart, language: AppLanguage) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    static func loadAll(from resources: URL, part: BrowserPart, language: AppLanguage) throws -> [Reading] {
        try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// O que a busca global procura no curso: as leituras, uma seção por documento, e os checkpoints.
public enum BrowserSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        BrowserPart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}

/// O que a página do Navegador de bolso recebe: o HTML inteiro, com o script e o estilo dentro.
public struct BrowserPage: Sendable, Hashable {
    public let html: String
    /// Uma peça do aluno que não carregou: a página segue com a referência no lugar dela.
    public let refused: CompileError?
}

/// Roda os testes das peças e monta a página do Navegador de bolso. O motor inteiro mora nos
/// fontes: as peças do aluno entram no lugar das de referência pelo nome, como nos outros cursos
/// de peças. Na página ele roda no WebKit, ao lado do próprio WebKit.
public final class BrowserEngine: @unchecked Sendable {
    /// Prazo para um arquivo do aluno carregar, sem contar os testes.
    private let loadLimit: TimeInterval = 5

    public let pieces: PieceRunner
    private let sources: BrowserSources
    private let fonts: PieceScript
    private let kernel: PieceScript
    private let piecesScript: PieceScript
    private let testkit: PieceScript
    private let reference: PieceScript
    private let page: PieceScript

    public init(sources: BrowserSources) {
        self.sources = sources
        fonts = PieceScript(name: "fonts", source: sources.fonts)
        kernel = PieceScript(name: "kernel", source: sources.kernel)
        piecesScript = PieceScript(name: "pieces", source: sources.pieces)
        testkit = PieceScript(name: "testkit", source: sources.testkit)
        reference = PieceScript(name: "reference", source: sources.reference)
        page = PieceScript(name: "page", source: sources.page)
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [fonts, kernel, piecesScript,
                                          PieceScript(name: "webkitcases", source: sources.webkitCases),
                                          PieceScript(name: "html5lib", source: sources.html5lib),
                                          PieceScript(name: "urlcases", source: sources.urlCases),
                                          testkit, reference],
                             harness: sources.harness)
    }

    /// A página com as peças de referência e, no lugar delas, as do aluno em `mine`. `site` são as
    /// páginas de `http://pocket.test/`, e `address` a que abre primeiro (nil para a inicial).
    public func page(mine: [MinePiece], site: [String: String], address: String?, title: String,
                     language: AppLanguage) async -> Result<BrowserPage, EngineFailure> {
        await pieces.perform { self.build(mine: mine, site: site, address: address, title: title, language: language) }
    }

    private func build(mine: [MinePiece], site: [String: String], address: String?, title: String,
                       language: AppLanguage) -> Result<BrowserPage, EngineFailure> {
        var scripts: [String] = []
        do {
            // O testkit traz a foto do WebKit e o juiz que compara os dois lados.
            for script in [fonts, kernel, piecesScript, testkit, reference] { scripts.append(try pieces.compiled(script)) }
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
        let pages = (try? JSONSerialization.data(withJSONObject: site, options: [.sortedKeys]))
            .map { String(decoding: $0, as: UTF8.self).replacingOccurrences(of: "</", with: "<\\/") } ?? "{}"
        let start = address.map(PieceRunner.jsString) ?? "null"
        let usesMine = !mine.isEmpty && refused == nil
        scripts.append("__page.start(\(pages), \(PieceRunner.jsString(language.rawValue)), \(start), \(usesMine));")
        let html = sources.html
            .replacingOccurrences(of: "/*TITLE*/", with: PieceRunner.htmlEscaped(title))
            .replacingOccurrences(of: "/*STYLE*/", with: sources.css)
            .replacingOccurrences(of: "/*SCRIPT*/", with: scripts.joined(separator: "\n;\n").replacingOccurrences(of: "</script", with: "<\\/script"))
        return .success(BrowserPage(html: html, refused: refused))
    }
}
