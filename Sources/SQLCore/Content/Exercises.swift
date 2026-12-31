import Foundation
import LearnCore

/// The exercises of the SQL Playground, with automatic tests.
public struct ExerciseBook: Decodable, Sendable {
    public let modules: [String]
    public let exercises: [Exercise]

    public static func load(from directory: URL) throws -> ExerciseBook {
        try JSONDecoder().decode(ExerciseBook.self, from: Data(contentsOf: directory.appendingPathComponent("exercises.json")))
    }

    /// The exercises in order, with only the id and title, without decoding the rest of the file.
    public static func items(from directory: URL) throws -> [CourseItem] {
        try JSONDecoder().decode(Items.self, from: Data(contentsOf: directory.appendingPathComponent("exercises.json"))).exercises
    }

    private struct Items: Decodable {
        let exercises: [CourseItem]
    }

    public func exercise(id: String) -> Exercise? { exercises.first { $0.id == id } }
    public func exercises(inModule m: Int) -> [Exercise] { exercises.filter { $0.module == m } }
}

public struct Exercise: Decodable, Sendable, Hashable, Identifiable {
    public struct Rule: Decodable, Sendable, Hashable {
        public let pattern: String
        public let message: String
    }

    /// Extra message that appears when something typical goes wrong: `on` is "fail", "timeout" or
    /// "code:SQLSTATE".
    public struct Trap: Decodable, Sendable, Hashable {
        public let on: String
        public let pattern: String?
        public let message: String
    }

    public let id: String
    public let module: Int
    public let title: String
    public let concept: String
    /// Guide sections that explain the subject (ids like "c04-3").
    public let manual: [String]
    public let summary: String
    public let cols: [String]?
    public let ordered: Bool
    public let hints: [String]
    public let starter: String
    public let solution: String
    public let searchPath: String
    public let needs: [String]
    public let prep: String
    public let limitMs: Int
    public let forbid: [Rule]
    public let traps: [Trap]
    public let tests: [ExerciseTest]
}

/// A test. `check`: rows (last query vs. solution), state (verification query after the code),
/// probe (a command that must pass or fail with a SQLSTATE), plan (EXPLAIN nodes), stmts (how many
/// commands).
public struct ExerciseTest: Decodable, Sendable, Hashable {
    public enum Check: String, Decodable, Sendable { case rows, state, probe, plan, stmts }

    public let name: String
    public let detail: String?
    public let check: Check
    public let setup: String
    public let verify: String?
    public let ordered: Bool
    public let names: Bool
    public let sql: String?
    public let expect: String?
    public let target: String?
    public let has: [String]
    public let hasText: String?
    public let not: [String]
    public let notText: String?
    public let max: Int?
}

/// The recordings of the guide's concurrency labs.
public struct LabRecording: Decodable, Sendable, Hashable, Identifiable {
    public struct Observe: Decodable, Sendable, Hashable {
        public let command: String?
        public let fields: [PGField]
        public let rows: [[String?]]
    }

    public struct Step: Decodable, Sendable, Hashable {
        /// Session: "A", "B" or "C".
        public let s: String
        public let sql: String
        public let note: String
        public let status: String
        public let command: String?
        public let fields: [PGField]?
        public let rows: [[String?]]?
        public let waits: [JSONValue]?
        public let observe: Observe?
        public let wasBlocked: Bool?
        public let completedAfter: Int?
        public let error: JSONValue?

        public var result: PGResult? {
            guard let fields else { return nil }
            return PGResult(fields: fields, rows: rows ?? [], command: command ?? "")
        }

        public var errorMessage: String? {
            guard let error else { return nil }
            if let s = error.string { return s }
            let code = error["code"]?.string
            let msg = error["message"]?.string ?? ""
            return code.map { "\($0): \(msg)" } ?? msg
        }
    }

    public let id: String
    public let server: String?
    public let setupError: String?
    public let steps: [Step]

    public var sessions: [String] { ["A", "B", "C"].filter { s in steps.contains { $0.s == s } } }

    public static func loadAll(from directory: URL) throws -> [String: LabRecording] {
        try JSONDecoder().decode([String: LabRecording].self, from: Data(contentsOf: directory.appendingPathComponent("labs.json")))
    }
}

/// The "loja" database: what runs to create it, and the schema for reference.
public struct DatabaseInfo: Decodable, Sendable {
    public struct Column: Decodable, Sendable, Hashable {
        public let name: String
        public let type: String
        public let nullable: Bool
        public let key: String
    }

    public struct Table: Decodable, Sendable, Hashable, Identifiable {
        public let key: String
        public let name: String
        public let schema: String
        public let rows: Int
        public let columns: [Column]
        public var id: String { key }
    }

    public let bootstrap: String
    public let seed: String
    public let extensions: [String]
    public let setups: [String: String]
    public let schema: [Table]

    public static func load(from directory: URL) throws -> DatabaseInfo {
        try JSONDecoder().decode(DatabaseInfo.self, from: Data(contentsOf: directory.appendingPathComponent("database.json")))
    }

    /// The store's real tables (public), without those of chapters and exercises.
    public var storeTables: [Table] { schema.filter { $0.schema == "public" } }

    /// Changes when the database content changes: the app recreates the template.
    public var fingerprint: String {
        var h: UInt64 = 1469598103934665603
        for byte in (bootstrap + seed + setups.keys.sorted().map { $0 + (setups[$0] ?? "") }.joined()).utf8 {
            h = (h ^ UInt64(byte)) &* 1099511628211
        }
        return String(h, radix: 36)
    }
}
