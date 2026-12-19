import Foundation
import LearnCore
import PieceCore

/// Os fontes do motor: o sucrase, o núcleo pronto, as peças de referência, a camada de comandos e
/// o laboratório, todos em TypeScript.
public struct DatabaseSources: Sendable {
    public let sucrase: String
    /// O disco, o UTF-8 e o cabeçalho do arquivo: o que não é peça do aluno.
    public let kernel: String
    /// As oito peças de referência, cortadas pelos marcadores `Checkpoint N`.
    public let pieces: String
    /// A lista das peças que o aluno troca, em `__reference`.
    public let reference: String
    /// O SQL pequeno do laboratório, em cima das peças.
    public let commands: String
    /// O que a tela do laboratório pergunta ao banco.
    public let lab: String
    public let harness: String

    public static func load(from resources: URL) throws -> DatabaseSources {
        let js = resources.appendingPathComponent("js")
        func read(_ name: String) throws -> String {
            try String(contentsOf: js.appendingPathComponent(name), encoding: .utf8)
        }
        return DatabaseSources(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            kernel: try read("kernel.ts"),
            pieces: try read("pieces.ts"),
            reference: try read("reference.ts"),
            commands: try read("commands.ts"),
            lab: try read("lab.ts"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/database`: `js/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .database) }
}

/// As duas partes do curso: o arquivo (varint, registro, página, pager) e a árvore (cursor,
/// inserir, remover, índice). As peças das duas estão no mesmo `pieces.ts`, numeradas de 1 a 8.
public enum DatabasePart: String, Sendable, CaseIterable {
    case file, tree

    /// Onde ficam `checkpoints/` e `readings/` da parte dentro de `<lang>/`.
    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        let base = resources.appendingPathComponent(language.rawValue)
        return (self == .file ? base : base.appendingPathComponent("tree")).appendingPathComponent(name)
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: DatabaseSources, part: DatabasePart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: sources.pieces, language: language)
    }

    static func items(from resources: URL, part: DatabasePart, language: AppLanguage) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    static func loadAll(from resources: URL, part: DatabasePart, language: AppLanguage) throws -> [Reading] {
        try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// O que a busca global procura no curso: as leituras, uma seção por documento, e os checkpoints.
public enum DatabaseSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        DatabasePart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
