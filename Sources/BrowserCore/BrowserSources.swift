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
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/browser`: `js/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .browser) }
}

/// As partes do curso, cada uma com `checkpoints/` e `readings/` em `<idioma>/<parte>/`. As peças
/// de todas estão no mesmo `pieces.ts`, numeradas de 1 a 12. As partes entram aqui à medida que o
/// curso as ganha.
public enum BrowserPart: String, Sendable, CaseIterable {
    /// Do texto à árvore: o tokenizador e a árvore.
    case markup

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

/// Roda os testes das peças. O motor inteiro mora nos fontes: as peças do aluno entram no lugar
/// das de referência pelo nome, como nos outros cursos de peças.
public final class BrowserEngine: @unchecked Sendable {
    public let pieces: PieceRunner

    public init(sources: BrowserSources) {
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [PieceScript(name: "fonts", source: sources.fonts),
                                          PieceScript(name: "kernel", source: sources.kernel),
                                          PieceScript(name: "pieces", source: sources.pieces),
                                          PieceScript(name: "webkitcases", source: sources.webkitCases),
                                          PieceScript(name: "html5lib", source: sources.html5lib),
                                          PieceScript(name: "urlcases", source: sources.urlCases),
                                          PieceScript(name: "testkit", source: sources.testkit),
                                          PieceScript(name: "reference", source: sources.reference)],
                             harness: sources.harness)
    }
}
