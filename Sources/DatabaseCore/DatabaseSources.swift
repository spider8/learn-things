import Foundation
import LearnCore
import PieceCore

/// Os fontes do motor: o sucrase, o núcleo pronto, as peças de referência, o SQL pronto, a camada
/// de comandos e o laboratório, todos em TypeScript.
public struct DatabaseSources: Sendable {
    public let sucrase: String
    /// O disco, o arquivo do WAL, o UTF-8 e o cabeçalho do arquivo: o que não é peça do aluno.
    public let kernel: String
    /// As peças de referência das partes 1 e 2, cortadas pelos marcadores `Checkpoint N` (1 a 8).
    public let pieces: String
    /// O parser, o encaixe dos nomes, os acessos às árvores e a montagem de uma consulta.
    public let sql: String
    /// As peças de referência da parte 3 (9 a 12).
    public let query: String
    /// As peças de referência da parte 4 (13 a 16).
    public let wal: String
    /// As peças de referência da afinidade, da parte 5 (17).
    public let closer: String
    /// A peça de referência do ALTER TABLE, da parte 5 (18).
    public let alter: String
    /// O índice do WAL (o `-shm`): o formato pronto e as peças do checkpoint 19.
    public let shm: String
    /// O log dividido entre processos, em cima das peças: o laboratório Dois processos.
    public let processes: String
    /// A lista das peças que o aluno troca, em `__reference`.
    public let reference: String
    /// Os comandos do laboratório, em cima das peças: transações, conexões e os dois modos.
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
            sql: try read("sql.ts"),
            query: try read("query.ts"),
            wal: try read("wal.ts"),
            closer: try read("closer.ts"),
            alter: try read("alter.ts"),
            shm: try read("shm.ts"),
            processes: try read("processes.ts"),
            reference: try read("reference.ts"),
            commands: try read("commands.ts"),
            lab: try read("lab.ts"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/database`: `js/` e uma pasta por idioma.
    public static var resourceDirectory: URL { LearnResources.directory(for: .database) }
}

/// As partes do curso: o arquivo (varint, registro, página, pager), a árvore (cursor, inserir,
/// remover, índice), a consulta (catálogo, operadores, junção, planner), a queda (WAL,
/// recuperação, checkpoint, snapshot) e o que deixa o banco mais perto do SQLite: a afinidade de
/// tipo, o ALTER TABLE e o índice do WAL que processos diferentes dividem. As duas primeiras dividem
/// o `pieces.ts`.
public enum DatabasePart: String, Sendable, CaseIterable {
    case file, tree, query, crash, closer

    /// Onde ficam `checkpoints/` e `readings/` da parte dentro de `<lang>/`. A primeira parte mora
    /// na raiz do idioma, de antes de haver outras.
    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        let base = resources.appendingPathComponent(language.rawValue)
        return (self == .file ? base : base.appendingPathComponent(rawValue)).appendingPathComponent(name)
    }

    public func title(_ language: AppLanguage) -> String {
        switch self {
        case .file: language.t("The File", "O arquivo")
        case .tree: language.t("The Tree", "A árvore")
        case .query: language.t("The Query", "A consulta")
        case .crash: language.t("The Crash", "A queda")
        case .closer: language.t("Closer to SQLite", "Mais perto do SQLite")
        }
    }

    /// O arquivo de referência de onde sai a solução de cada checkpoint da parte.
    func reference(in sources: DatabaseSources) -> String {
        switch self {
        case .file, .tree: sources.pieces
        case .query: sources.query
        case .crash: sources.wal
        case .closer: [sources.closer, sources.alter, sources.shm].map(Self.solutions).joined(separator: "\n")
        }
    }

    /// Um arquivo de referência a partir do primeiro marcador `Checkpoint N`: o que vem antes é
    /// pronto, e não solução. Assim os arquivos de uma parte com peças em mais de um se juntam.
    static func solutions(_ source: String) -> String {
        guard let first = source.range(of: "/* ---------- Checkpoint ") else { return source }
        return String(source[first.lowerBound...])
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: DatabaseSources, part: DatabasePart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: part.reference(in: sources), language: language)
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
