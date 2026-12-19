import Foundation
import LearnCore
import PieceCore

/// Os fontes do editor: o sucrase, o núcleo que junta as peças, as peças de referência, os casos
/// conferidos com o Vim e a página do Editor de bolso.
public struct EditorSources: Sendable {
    public let sucrase: String
    /// O `Doc`, o `Walker` e o `Editor`: o que liga as peças e não é peça do aluno.
    public let kernel: String
    /// As dezesseis peças de referência, cortadas pelos marcadores `Checkpoint N`.
    public let pieces: String
    /// Os casos que o Vim deste Mac rodou, gerados pelo `tools/editor/conform.mjs`.
    public let vimCases: String
    /// O que os testes das peças usam: abrir um editor, fotografar a tela, conferir casos do Vim.
    public let testkit: String
    /// A lista das peças que o aluno troca, em `__reference`.
    public let reference: String
    /// O script da página: tela, teclado e o estado que vai para o painel.
    public let page: String
    /// O HTML e o CSS da página, com os lugares onde o script e o estilo entram.
    public let html: String
    public let css: String
    public let harness: String

    public static func load(from resources: URL) throws -> EditorSources {
        func read(_ path: String) throws -> String {
            try String(contentsOf: resources.appendingPathComponent(path), encoding: .utf8)
        }
        return EditorSources(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            kernel: try read("js/kernel.ts"),
            pieces: try read("js/pieces.ts"),
            vimCases: try read("js/vimcases.ts"),
            testkit: try read("js/testkit.ts"),
            reference: try read("js/reference.ts"),
            page: try read("web/page.ts"),
            html: try read("web/editor.html"),
            css: try read("web/editor.css"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/editor`: `js/`, `web/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .editor) }
}

/// As quatro partes do curso, cada uma com `checkpoints/` e `readings/` em `<idioma>/<parte>/`.
/// As peças de todas estão no mesmo `pieces.ts`, numeradas de 1 a 16.
public enum EditorPart: String, Sendable, CaseIterable {
    /// O buffer: linhas, gap buffer, piece table e o índice das linhas.
    case text
    /// Teclas, cursor, modo Inserção e a tela.
    case keys
    /// Palavras, busca na linha, o leitor de comandos, trechos, operadores e objetos de texto.
    case grammar
    /// Desfazer e repetir.
    case history

    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        resources.appendingPathComponent(language.rawValue).appendingPathComponent(rawValue).appendingPathComponent(name)
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: EditorSources, part: EditorPart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: sources.pieces, language: language)
    }

    static func items(from resources: URL, part: EditorPart, language: AppLanguage) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    static func loadAll(from resources: URL, part: EditorPart, language: AppLanguage) throws -> [Reading] {
        try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// O que a busca global procura no curso: as leituras, uma seção por documento, e os checkpoints.
public enum EditorSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        EditorPart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
