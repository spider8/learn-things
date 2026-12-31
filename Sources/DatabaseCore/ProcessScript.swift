import Foundation
import LearnCore

/// Who runs a step of the Two processes lab: this database, with the pieces in use, or
/// `/usr/bin/sqlite3`.
public enum ProcessActor: String, Codable, Sendable, Hashable, CaseIterable {
    case engine, sqlite3
}

/// A command of one of the two processes, with what the screen explains about it and what it must
/// print. The `expect` is checked against the real sqlite3 by the tests.
public struct ProcessStep: Codable, Sendable, Hashable {
    public let who: ProcessActor
    public let sql: String
    public let note: String
    public let expect: [String]?

    public init(who: ProcessActor, sql: String, note: String = "", expect: [String]? = nil) {
        self.who = who
        self.sql = sql
        self.note = note
        self.expect = expect
    }
}

public struct ProcessScenario: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let summary: String
    public let steps: [ProcessStep]
}

/// The lab's scripts, in `<idioma>/closer/processes.json`: the database everyone starts with and
/// the steps of each one. The SQL and the outputs are the same in both languages.
public struct ProcessScript: Codable, Sendable, Hashable {
    /// The commands this database runs alone, in memory, before writing the file and opening the
    /// two processes. The last one turns on the WAL.
    public let setup: [String]
    public let scenarios: [ProcessScenario]

    public static func load(from resources: URL, language: AppLanguage) throws -> ProcessScript {
        let url = DatabasePart.closer.folder("processes.json", in: resources, language: language)
        return try JSONDecoder().decode(ProcessScript.self, from: Data(contentsOf: url))
    }
}

/// What a step printed: the rows, as sqlite3 prints them in list mode, and the error.
public struct ProcessOutput: Codable, Sendable, Hashable {
    public let ok: Bool
    public let lines: [String]
    public let message: String?
    public let error: String?

    public init(ok: Bool, lines: [String], message: String? = nil, error: String? = nil) {
        self.ok = ok
        self.lines = lines
        self.message = message
        self.error = error
    }

    /// What the screen shows and the test compares: the rows, or the error on a single line.
    public var shown: [String] { error.map { lines + [$0] } ?? lines }
}

/// One of the eight locks of the `-shm` (bytes 120 to 127) or the "someone is here" one (128), with
/// who holds it: this process, the other, or both.
public struct ShmLockState: Sendable, Hashable, Identifiable {
    public let byte: Int
    public let ours: ByteLock?
    public let theirs: ByteLock?

    public var id: Int { byte }

    /// The name SQLite gives: WRITE, CKPT, RECOVER, READ 0 to READ 4, DMS.
    public var name: String {
        switch byte - SharedFiles.shmLocks {
        case 0: "WRITE"
        case 1: "CKPT"
        case 2: "RECOVER"
        case 3...7: "READ \(byte - SharedFiles.shmLocks - 3)"
        default: "DMS"
        }
    }
}

/// The `-shm` and the `-wal` after a step, read from the bytes.
public struct SharedState: Decodable, Sendable, Hashable {
    public struct Copy: Decodable, Sendable, Hashable {
        public let change: Int
        public let frames: Int
        public let pages: Int
        public let salt1: UInt32
        public let salt2: UInt32
        public let bigEndian: Bool
        public let valid: Bool
    }

    public struct Frame: Decodable, Sendable, Hashable, Identifiable {
        public let frame: Int
        public let page: Int
        /// The database size in a commit frame; 0 in the others.
        public let commit: Int
        /// The salt and the checksum match, counting from the start of the file.
        public let valid: Bool
        /// The hash table slot that points to this frame, when the index has it.
        public let slot: Int?

        public var id: Int { frame }
    }

    public struct Log: Decodable, Sendable, Hashable {
        /// "big" or "little", the order of the checksums; nil in an empty -wal or one with no valid header.
        public let magic: String?
        public let salt1: UInt32
        public let salt2: UInt32
        public let sequence: Int
        public let frames: [Frame]
        /// Frames that exist after the ones the list shows.
        public let more: Int
    }

    public struct Engine: Decodable, Sendable, Hashable {
        /// The read mark whose lock this database holds, or -1.
        public let slot: Int
        public let writing: Bool
        /// Up to which frame its snapshot sees, inside a transaction.
        public let frames: Int?
        public let transaction: Bool
    }

    public let copies: [Copy]
    public let backfill: Int
    public let attempted: Int
    /// The five read marks; nil is a mark nobody uses (0xffffffff).
    public let marks: [Int?]
    public let log: Log
    public let engine: Engine
    public var locks: [ShmLockState] = []

    enum CodingKeys: String, CodingKey { case copies, backfill, attempted, marks, log, engine }

    /// The header that counts: both copies equal and with the right checksum.
    public var header: Copy? {
        copies.count == 2 && copies[0] == copies[1] && copies[0].valid ? copies[0] : nil
    }
}

/// A step after running: what it printed and how the files ended up.
public struct ProcessRecord: Sendable, Hashable {
    public let step: ProcessStep
    public let output: ProcessOutput
    public let state: SharedState?
}
