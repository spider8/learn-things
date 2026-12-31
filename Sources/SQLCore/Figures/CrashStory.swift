/// The two-row `cr` table, its changes in the WAL, a crash, and recovery. The positions come from a
/// server brought down on purpose, with `full_page_writes` off so that `pd_lsn` decides on its own.
public struct CrashStory: Sendable, Equatable {
    /// The last thing the server did before crashing.
    public enum Crash: CaseIterable, Sendable { case first, second, open, asynchronous }

    public struct Record: Sendable, Equatable {
        public enum Kind: Sendable, Equatable { case change(row: Int, value: Int), commit }
        public let transaction: Int
        public let kind: Kind
        public let start: Int
        public let end: Int
    }

    public struct Version: Sendable, Equatable {
        public let row: Int
        public let value: Int
        /// Zero is the initial load, before the checkpoint.
        public let transaction: Int
    }

    public struct Page: Sendable, Equatable {
        public var lsn: Int
        public var versions: [Version]
    }

    public enum Redo: Sendable, Equatable { case applied, skipped, noted }

    public enum Phase: Sendable, Equatable { case checkpoint, transaction(Int), written, crashed, redo(Int), open }

    public struct Moment: Sendable, Equatable {
        public var phase: Phase
        public var inserted: Int
        public var flushed: Int
        public var memory: Page?
        public var file: Page
        /// What recovery did with each record, in WAL order.
        public var redone: [Redo] = []
        /// The transactions with a visible commit record: from the running server or, after the
        /// crash, from recovery.
        public var committed: Set<Int> = [0]
    }

    public static let redoPointer = 0xAE38
    private static let checkpointEnd = 0xAF08
    private static let loaded = Page(lsn: 0xADB8, versions: [Version(row: 1, value: 100, transaction: 0), Version(row: 2, value: 200, transaction: 0)])

    public let crash: Crash
    /// Whether the background writer wrote the page just before the crash.
    public let written: Bool
    public let records: [Record]
    public let moments: [Moment]

    public init(crash: Crash, written: Bool) {
        self.crash = crash
        self.written = written
        let count = switch crash { case .first: 1; case .second: 2; case .open, .asynchronous: 3 }
        let changes = [(1, 110), (2, 220), (1, crash == .asynchronous ? 111 : 999)].prefix(count)

        var records: [Record] = [], now = Moment(phase: .checkpoint, inserted: Self.checkpointEnd, flushed: Self.checkpointEnd, memory: Self.loaded, file: Self.loaded)
        var moments = [now]
        for (i, change) in changes.enumerated() {
            let id = i + 1, last = id == 3
            records.append(Record(transaction: id, kind: .change(row: change.0, value: change.1), start: now.inserted, end: now.inserted + 72))
            now.memory?.apply(records.last!)
            if !(last && crash == .open) {
                records.append(Record(transaction: id, kind: .commit, start: records.last!.end, end: records.last!.end + 40))
                now.committed.insert(id)
            }
            now.phase = .transaction(id)
            now.inserted = records.last!.end
            if !last { now.flushed = now.inserted }
            moments.append(now)
        }
        if written, let page = now.memory {
            // The WAL goes first, and the flush takes along everything that was already in the buffer.
            now.flushed = now.inserted
            now.file = page
            now.phase = .written
            moments.append(now)
        }
        now.phase = .crashed
        now.memory = nil
        now.inserted = now.flushed
        now.committed = [0]
        moments.append(now)

        let kept = records.filter { $0.end <= now.flushed }
        now.memory = now.file
        for transaction in Set(kept.map(\.transaction)).sorted() {
            for record in kept where record.transaction == transaction {
                if record.kind == .commit {
                    now.committed.insert(transaction)
                    now.redone.append(.noted)
                } else if Self.applies(record, to: now.memory!) {
                    now.memory!.apply(record)
                    now.redone.append(.applied)
                } else {
                    now.redone.append(.skipped)
                }
            }
            now.phase = .redo(transaction)
            moments.append(now)
        }
        now.phase = .open
        moments.append(now)
        self.records = records
        self.moments = moments
    }

    /// The redo rule for a record without a page image.
    public static func applies(_ record: Record, to page: Page) -> Bool { record.end > page.lsn }

    /// What a query sees in each row: the newest version from whoever committed.
    public static func visible(_ page: Page, committed: Set<Int>) -> [Int] {
        [1, 2].map { row in page.versions.last { $0.row == row && committed.contains($0.transaction) }!.value }
    }

    /// The transactions the client heard confirmed and that aren't there at the end.
    public var lost: [Int] {
        let answered = Set(records.filter { $0.kind == .commit }.map(\.transaction))
        return answered.subtracting(moments.last!.committed).sorted()
    }
}

private extension CrashStory.Page {
    mutating func apply(_ record: CrashStory.Record) {
        guard case .change(let row, let value) = record.kind else { return }
        versions.append(.init(row: row, value: value, transaction: record.transaction))
        lsn = record.end
    }
}
