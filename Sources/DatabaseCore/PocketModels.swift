import Foundation
import LearnCore

/// What a lab command returned, with the trace of what it did in the pages.
public struct CommandResult: Decodable, Sendable, Hashable {
    public let ok: Bool
    public let columns: [String]?
    /// At most the first 200 rows; `total` counts them all.
    public let rows: [[JSONValue]]?
    public let total: Int?
    public let message: String?
    /// How the query was done, one line per table, in the format of EXPLAIN QUERY PLAN.
    public let plan: [String]?
    /// The columns SQLite shows as real: 3 in a REAL column comes out as 3.0.
    public let reals: [Bool]?
    public let error: String?
    /// The `message` or the `error` in the other language: the history stays on screen when it changes.
    public let translated: String?
    /// A SQL error (a table that doesn't exist, a wrong type), not an exception from a piece.
    public let sqlError: Bool?
    /// The first steps of the trace; `eventsDropped` says how many were left out. The counts for
    /// the whole command are `splits` and `touched`.
    public let events: [TraceEvent]
    public let eventsDropped: Int
    public let splits: Int
    public let touched: [Int]
    /// Pages read from disk and written to it during the command, in the database and in the WAL.
    public let reads: Int
    public let writes: Int
    /// The connection that ran the command, and the database's state after it.
    public let connection: String?
    public let mode: JournalMode?
    public let openA: Bool?
    public let openB: Bool?
    public let frames: Int?

    /// Some connection was left in the middle of a BEGIN … COMMIT.
    public var transactionOpen: Bool { openA == true || openB == true }
}

/// With no log, as parts 1 and 2 write, or with the WAL turned on by `PRAGMA journal_mode = WAL`.
public enum JournalMode: String, Decodable, Sendable, Hashable {
    case off, wal
}

/// A step of the trace: the pager found the page in the cache or read it from disk, wrote,
/// allocated, freed, split a page in two.
public struct TraceEvent: Decodable, Sendable, Hashable {
    public let kind: String
    public let page: Int?
    /// In a split, the two pages that came out of it.
    public let into: [Int]?
    /// The split was at the root, which keeps its number and sends both halves to new pages.
    public let root: Bool?
    /// In a sync, which file: "db" or "wal".
    public let file: String?
    /// In a read from the WAL, the frame.
    public let frame: Int?
    /// In a write to the WAL, where it starts in the file and how many bytes it has.
    public let offset: Int?
    public let size: Int?

    /// The frame a write to the WAL wrote; nil for the header.
    public var writtenFrame: Int? {
        guard kind == "wal-write", let offset, offset >= 32 else { return nil }
        return (offset - 32) / 4120 + 1
    }
}

/// The whole file at a glance: the header, the schema, and each page.
public struct FileOverview: Decodable, Sendable, Hashable {
    public let pageCount: Int
    public let changeCounter: Int
    public let schemaCookie: Int
    public let freeCount: Int
    public let schema: [SchemaEntry]
    public let pages: [PageInfo]
    public let mode: JournalMode?
    public let frames: Int?
    public let openA: Bool?
    public let openB: Bool?

    public var isWAL: Bool { mode == .wal }
    /// Some connection is in the middle of a BEGIN … COMMIT.
    public var transactionOpen: Bool { openA == true || openB == true }

    public static let empty = FileOverview(pageCount: 0, changeCounter: 0, schemaCookie: 0, freeCount: 0, schema: [], pages: [],
                                           mode: .off, frames: 0, openA: false, openB: false)
}

public struct SchemaEntry: Decodable, Sendable, Hashable, Identifiable {
    public let type: String
    public let name: String
    public let table: String
    public let root: Int
    public let sql: String

    public var id: String { name }
    public var isIndex: Bool { type == "index" }
}

/// A page's type, by the first byte of the header; 0 is a page of the freelist.
public enum PageKind: Int, Sendable, Hashable, CaseIterable {
    case free = 0
    case indexInterior = 2
    case tableInterior = 5
    case indexLeaf = 10
    case tableLeaf = 13
    /// A byte that isn't a tree page's: the file is corrupted.
    case unknown = -1

    public var isLeaf: Bool { self == .tableLeaf || self == .indexLeaf }
    public var isIndex: Bool { self == .indexLeaf || self == .indexInterior }
}

public struct PageInfo: Decodable, Sendable, Hashable, Identifiable {
    public let n: Int
    let kind: Int
    /// The table or index the page belongs to; nil for a free page.
    public let owner: String?
    public let cells: Int
    public let used: Int
    public let free: Int
    /// The newest version of the page is in a WAL frame, not in the database file.
    public let inWal: Bool?

    public var id: Int { n }
    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }
}

/// A page from the inside.
public struct PageDetail: Decodable, Sendable, Hashable {
    public let n: Int
    let kind: Int
    /// A free page that is a trunk of the list, not a leaf of it.
    public let trunk: Bool?
    /// The 4,096 bytes, two hexadecimal digits each.
    public let hex: String
    /// 100 on page 1, where the file header comes first; 0 on the others.
    public let start: Int
    public let headerSize: Int
    public let cellCount: Int
    public let contentStart: Int
    public let free: Int
    public let rightChild: Int?
    public let cells: [CellInfo]
    /// The WAL frame the page came from; 0 when it came from the database file.
    public let frame: Int?

    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }

    /// Where the cell pointers end: the start of the free space.
    public var pointersEnd: Int { start + headerSize + 2 * cellCount }

    public var bytes: [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(hex.utf8.count / 2)
        var high: UInt8?
        for c in hex.utf8 {
            let v: UInt8 = c <= 57 ? c - 48 : c - 87
            if let h = high { out.append(h << 4 | v); high = nil } else { high = v }
        }
        return out
    }
}

public struct CellInfo: Decodable, Sendable, Hashable, Identifiable {
    public let i: Int
    public let offset: Int
    public let size: Int
    /// The left child, in an interior page cell.
    public let child: Int?
    /// The decoded cell: "7: 'ana', 12.5" in a table leaf, "≤ 40" in an interior one.
    public let text: String

    public var id: Int { i }
}

/// A tree from the root, for drawing.
public struct TreeNode: Decodable, Sendable, Hashable, Identifiable {
    public let page: Int
    let kind: Int
    public let cells: Int
    public let used: Int
    /// The keys that fit in a label: all of them up to 6, otherwise the first three and the last three.
    public let keys: [String]
    public let elided: Bool
    public let children: [TreeNode]

    public var id: Int { page }
    public var pageKind: PageKind { PageKind(rawValue: kind) ?? .unknown }

    /// The nodes by depth, from the root to the leaves.
    public var levels: [[TreeNode]] {
        var out: [[TreeNode]] = []
        var level = [self]
        while !level.isEmpty {
            out.append(level)
            level = level.flatMap(\.children)
        }
        return out
    }
}

/// The -wal file frame by frame.
public struct WalOverview: Decodable, Sendable, Hashable {
    public let mode: JournalMode
    public let size: Int
    public let magic: Int?
    public let checkpointSeq: Int?
    public let salt1: Int?
    public let salt2: Int?
    /// The last frame of the last whole commit.
    public let committed: Int?
    /// Up to which frame the content has already gone back into the database file.
    public let backfilled: Int?
    public let dbSize: Int?
    /// The mark of each open reader, and the writer's.
    public let readers: [Int]?
    public let writer: Int?
    public let frames: [WalFrame]

    public static let empty = WalOverview(mode: .off, size: 0, magic: nil, checkpointSeq: nil, salt1: nil, salt2: nil,
                                          committed: 0, backfilled: 0, dbSize: 0, readers: [], writer: nil, frames: [])

    public var bigEndian: Bool { magic == 0x377f_0683 }
}

public struct WalFrame: Decodable, Sendable, Hashable, Identifiable {
    public let k: Int
    public let page: Int
    /// The database size after the commit, in the last frame of a transaction; 0 in the others.
    public let commit: Int
    public let sum1: Int
    public let sum2: Int
    /// Has the header's salts and belongs to a whole commit.
    public let current: Bool
    /// It is the newest version of the page.
    public let latest: Bool
    /// Already copied back into the database file.
    public let copied: Bool

    public var id: Int { k }
    public var isCommit: Bool { commit != 0 }
}

// MARK: Power failure

public enum CrashScenario: String, CaseIterable, Sendable, Hashable, Identifiable {
    case transfer, inserts, checkpoint
    public var id: String { rawValue }
}

/// A recorded script: each disk operation it did, in order, and where each transaction was
/// committed.
public struct CrashRecording: Decodable, Sendable, Hashable {
    public let scenario: String
    public let mode: JournalMode
    public let error: String?
    public let script: [String]
    public let commits: [CrashCommit]
    public let ops: [DiskOp]

    public static let empty = CrashRecording(scenario: "", mode: .off, error: nil, script: [], commits: [], ops: [])
}

public struct CrashCommit: Decodable, Sendable, Hashable {
    /// After how many operations the commit returned to the caller.
    public let after: Int
    public let statement: Int
}

public struct DiskOp: Decodable, Sendable, Hashable, Identifiable {
    public let i: Int
    /// "db" or "wal".
    public let file: String
    /// "write", "sync", or "truncate".
    public let kind: String
    /// The script command that did the operation.
    public let statement: Int
    public let page: Int?
    public let frame: Int?
    public let header: Bool?
    /// The page the frame holds.
    public let walPage: Int?

    public var id: Int { i }
    public var isWAL: Bool { file == "wal" }
    public var isSync: Bool { kind == "sync" }
}

/// What was left after a power cut.
public struct CrashVerdict: Decodable, Sendable, Hashable {
    public let survived: Bool
    /// "confirmed": the state of the last committed transaction; "inFlight": that of the one on its
    /// way, whole; "broken": neither of the two.
    public let outcome: String
    public let problem: String?
    /// How many transactions had been committed before the cut.
    public let confirmed: Int
    /// The rows of the check query, in JSON.
    public let state: String?
    public let expected: String
    public let inFlight: String?

    /// What a cut left different from the last committed transaction: one row of the check per
    /// `id`, with the expected value and the one found (nil when the row doesn't exist on that
    /// side).
    public struct Damage: Sendable, Hashable {
        public struct Row: Sendable, Hashable {
            public let id: Int
            public let expected: JSONValue?
            public let found: JSONValue?
        }

        public let rows: [Row]
        /// The sum of the values on each side, when all are numbers.
        public let expectedSum: Int?
        public let foundSum: Int?
    }

    /// Only for a database that didn't survive and whose query still ran.
    public var damage: Damage? {
        guard !survived, let state, let found = Self.values(state), let wanted = Self.values(expected) else { return nil }
        let rows = Set(found.keys).union(wanted.keys).sorted()
            .map { Damage.Row(id: $0, expected: wanted[$0], found: found[$0]) }
            .filter { $0.expected != $0.found }
        guard !rows.isEmpty else { return nil }
        return Damage(rows: rows, expectedSum: Self.sum(wanted), foundSum: Self.sum(found))
    }

    private static func values(_ json: String) -> [Int: JSONValue]? {
        guard let rows = try? JSONDecoder().decode([[JSONValue]].self, from: Data(json.utf8)) else { return nil }
        let pairs = rows.compactMap { row in row.count == 2 ? row[0].int.map { ($0, row[1]) } : nil }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }

    private static func sum(_ values: [Int: JSONValue]) -> Int? {
        let numbers = values.values.compactMap(\.int)
        return numbers.count == values.count ? numbers.reduce(0, +) : nil
    }
}

public struct CrashSummary: Decodable, Sendable, Hashable {
    /// How many cut points the script has.
    public let points: Int
    /// The cuts done: three per point, one for each fate of the cache.
    public private(set) var total: Int
    public private(set) var survived: Int
    public private(set) var firstFailure: CrashFailure?

    /// The cuts of the whole script.
    public var expected: Int { points * 3 }

    mutating func add(_ next: CrashSummary) {
        total += next.total
        survived += next.survived
        firstFailure = firstFailure ?? next.firstFailure
    }
}

public struct CrashFailure: Decodable, Sendable, Hashable {
    public let point: Int
    public let lose: Bool
    public let torn: Bool
    public let problem: String?
}

// MARK: Challenges

public enum ChallengeID: String, CaseIterable, Sendable, Hashable, Identifiable {
    case row, name, cover, first, join, range, crash
    public var id: String { rawValue }

    /// The reference pieces, which follow the rules of checkpoint 12, don't pass: it needs statistics.
    public var beyondTheCourse: Bool { self == .range }
}

public struct ChallengeResult: Decodable, Sendable, Hashable {
    public let id: String
    public let sql: String?
    /// Pages read; in the crash challenge, how many cuts didn't survive.
    public let reads: Int
    public let budget: Int
    /// The result matches the reference's.
    public let correct: Bool
    public let passed: Bool
    public let plan: [String]?
    public let error: String?
    public let rows: Int?
    public let expectedRows: Int?
    /// Only in the crash challenge: how many cuts, and how many survived.
    public let total: Int?
    public let survived: Int?
    /// The same question by another path, with the reference.
    public let other: Other?

    public struct Other: Decodable, Sendable, Hashable {
        public let sql: String
        public let reads: Int
        public let plan: [String]
    }
}
