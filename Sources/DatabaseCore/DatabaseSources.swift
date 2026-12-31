import Foundation
import LearnCore
import PieceCore

/// The engine's sources: sucrase, the ready-made core, the reference pieces, the ready-made SQL,
/// the command layer, and the lab, all in TypeScript.
public struct DatabaseSources: Sendable {
    public let sucrase: String
    /// The disk, the WAL file, UTF-8, and the file header: what is not a learner's piece.
    public let kernel: String
    /// The reference pieces of parts 1 and 2, cut by the `Checkpoint N` markers (1 to 8).
    public let pieces: String
    /// The parser, name resolution, tree access, and the assembly of a query.
    public let sql: String
    /// The reference pieces of part 3 (9 to 12).
    public let query: String
    /// The reference pieces of part 4 (13 to 16).
    public let wal: String
    /// The reference pieces for affinity, from part 5 (17).
    public let closer: String
    /// The reference piece for ALTER TABLE, from part 5 (18).
    public let alter: String
    /// The WAL index (the `-shm`): the ready-made format and the pieces of checkpoint 19.
    public let shm: String
    /// The log shared between processes, on top of the pieces: the Two processes lab.
    public let processes: String
    /// The list of the pieces the learner swaps, in `__reference`.
    public let reference: String
    /// The lab's commands, on top of the pieces: transactions, connections, and both modes.
    public let commands: String
    /// What the lab screen asks the database.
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

    /// `Resources/database`: `js/` and one folder per language.
    public static var resourceDirectory: URL { LearnResources.directory(for: .database) }
}

/// The course's parts: the file (varint, record, page, pager), the tree (cursor, insert, delete,
/// index), the query (catalog, operators, join, planner), the crash (WAL, recovery, checkpoint,
/// snapshot), and what brings the database closer to SQLite: type affinity, ALTER TABLE, and the
/// WAL index that different processes share. The first two share `pieces.ts`.
public enum DatabasePart: String, Sendable, CaseIterable {
    case file, tree, query, crash, closer

    /// Where the part's `checkpoints/` and `readings/` are inside `<lang>/`. The first part lives
    /// in the language's root, from before there were others.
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

    /// The reference file that the solution of each checkpoint of the part comes from.
    func reference(in sources: DatabaseSources) -> String {
        switch self {
        case .file, .tree: sources.pieces
        case .query: sources.query
        case .crash: sources.wal
        case .closer: [sources.closer, sources.alter, sources.shm].map(Self.solutions).joined(separator: "\n")
        }
    }

    /// A reference file from the first `Checkpoint N` marker on: what comes before is ready-made,
    /// not solution. This way the files of a part with pieces in more than one can be joined.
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

/// What the global search looks for in the course: the readings, one section per document, and the
/// checkpoints.
public enum DatabaseSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        DatabasePart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}
