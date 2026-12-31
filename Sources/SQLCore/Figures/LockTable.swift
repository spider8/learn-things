/// The eight table lock modes, from the weakest to the strongest.
public enum TableLock: Int, CaseIterable, Sendable, Hashable {
    case accessShare, rowShare, rowExclusive, shareUpdateExclusive, share, shareRowExclusive, exclusive, accessExclusive

    /// The name used by `LOCK TABLE` and the documentation.
    public var name: String {
        switch self {
        case .accessShare: "ACCESS SHARE"
        case .rowShare: "ROW SHARE"
        case .rowExclusive: "ROW EXCLUSIVE"
        case .shareUpdateExclusive: "SHARE UPDATE EXCLUSIVE"
        case .share: "SHARE"
        case .shareRowExclusive: "SHARE ROW EXCLUSIVE"
        case .exclusive: "EXCLUSIVE"
        case .accessExclusive: "ACCESS EXCLUSIVE"
        }
    }

    /// The name in `pg_locks.mode`: `ACCESS SHARE` is `AccessShareLock`.
    public var catalogName: String { name.split(separator: " ").map(\.capitalized).joined() + "Lock" }

    /// The matrix from the documentation, row by row. It is symmetric.
    public func conflicts(with other: TableLock) -> Bool {
        let refused: Set<TableLock> = switch self {
        case .accessShare: [.accessExclusive]
        case .rowShare: [.exclusive, .accessExclusive]
        case .rowExclusive: [.share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .shareUpdateExclusive: [.shareUpdateExclusive, .share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .share: [.rowExclusive, .shareUpdateExclusive, .shareRowExclusive, .exclusive, .accessExclusive]
        case .shareRowExclusive: [.rowExclusive, .shareUpdateExclusive, .share, .shareRowExclusive, .exclusive, .accessExclusive]
        case .exclusive: Set(Self.allCases).subtracting([.accessShare])
        case .accessExclusive: Set(Self.allCases)
        }
        return refused.contains(other)
    }
}

/// The four row lock modes, from the weakest to the strongest.
public enum RowLock: Int, CaseIterable, Sendable, Hashable {
    case forKeyShare, forShare, forNoKeyUpdate, forUpdate

    public var name: String {
        switch self {
        case .forKeyShare: "FOR KEY SHARE"
        case .forShare: "FOR SHARE"
        case .forNoKeyUpdate: "FOR NO KEY UPDATE"
        case .forUpdate: "FOR UPDATE"
        }
    }

    public func conflicts(with other: RowLock) -> Bool {
        let refused: Set<RowLock> = switch self {
        case .forKeyShare: [.forUpdate]
        case .forShare: [.forNoKeyUpdate, .forUpdate]
        case .forNoKeyUpdate: [.forShare, .forNoKeyUpdate, .forUpdate]
        case .forUpdate: Set(Self.allCases)
        }
        return refused.contains(other)
    }
}

public enum LockMode: Sendable, Hashable {
    case table(TableLock)
    case row(RowLock)

    public var name: String {
        switch self {
        case .table(let mode): mode.name
        case .row(let mode): mode.name
        }
    }

    public func conflicts(with other: LockMode) -> Bool {
        switch (self, other) {
        case (.table(let a), .table(let b)): a.conflicts(with: b)
        case (.row(let a), .row(let b)): a.conflicts(with: b)
        default: false
        }
    }
}

/// Who holds and who waits for each lock, with the server's rule: a request gets in if it conflicts
/// neither with any holder from another session nor with anyone already waiting. Otherwise, it goes
/// to the end of the queue.
///
/// A row, a transaction, and an advisory lock key are also objects. The last two use the table
/// modes, as in the server: the owner of a transaction has `EXCLUSIVE` on it, and whoever waits for
/// it requests `SHARE`.
public struct LockTable: Sendable, Equatable {
    public struct Claim: Sendable, Hashable, Identifiable {
        public let session: String
        public let mode: LockMode
        public var id: Self { self }
    }

    public struct Object: Sendable, Equatable, Identifiable {
        public let name: String
        public internal(set) var owners: [Claim] = []
        /// In arrival order.
        public internal(set) var queue: [Claim] = []
        public var id: String { name }
    }

    /// In the order they were requested; those with no holder or queue are removed.
    public private(set) var objects: [Object] = []

    public init() {}

    public func object(_ name: String) -> Object { objects.first { $0.name == name } ?? Object(name: name) }

    /// - Returns: whether the lock was granted right away.
    @discardableResult
    public mutating func request(_ session: String, _ name: String, _ mode: LockMode) -> Bool {
        var object = object(name)
        let claim = Claim(session: session, mode: mode)
        guard !object.owners.contains(claim) else { return true }
        // Whoever already holds a lock that blocks someone in the queue goes in ahead of them:
        // waiting for them would be a deadlock.
        let mine = object.owners.filter { $0.session == session }
        let place = object.queue.firstIndex { waiting in mine.contains { $0.mode.conflicts(with: waiting.mode) } } ?? object.queue.count
        let ahead = object.queue[..<place]
        let granted = Self.enters(claim, owners: object.owners, ahead: Array(ahead))
        if granted { object.owners.append(claim) } else { object.queue.insert(claim, at: place) }
        store(object)
        return granted
    }

    /// The end of the transaction: the session releases everything it holds and leaves the queues.
    /// - Returns: who got the lock because of it.
    @discardableResult
    public mutating func release(_ session: String) -> [String] { leave(session, owned: true) }

    /// A statement that gives up waiting, because of `lock_timeout` or a cancellation.
    @discardableResult
    public mutating func giveUp(_ session: String) -> [String] { leave(session, owned: false) }

    /// The same as `pg_blocking_pids`: the conflicting holders and whoever is ahead in the queue.
    /// On a row with several holders, the server waits for one at a time, and only the first in the
    /// queue waits for them: the following ones wait for whoever is ahead.
    public func blockers(of session: String) -> [String] {
        for object in objects {
            guard let place = object.queue.firstIndex(where: { $0.session == session }) else { continue }
            let mode = object.queue[place].mode
            let owners = object.owners.filter { $0.session != session && $0.mode.conflicts(with: mode) }.map(\.session)
            let ahead = object.queue[..<place].filter { $0.mode.conflicts(with: mode) }.map(\.session)
            if case .row = mode { return ahead.isEmpty ? Array(owners.prefix(1)) : ahead }
            return owners + ahead.filter { !owners.contains($0) }
        }
        return []
    }

    /// The cycle of waits that goes through the session, what the deadlock detector looks for.
    public func deadlock(of session: String) -> [String]? {
        func follow(_ path: [String]) -> [String]? {
            for next in blockers(of: path[path.count - 1]) {
                if next == session { return path }
                if !path.contains(next), let cycle = follow(path + [next]) { return cycle }
            }
            return nil
        }
        return follow([session])
    }

    public var waiting: [String] { objects.flatMap(\.queue).map(\.session) }

    private static func enters(_ claim: Claim, owners: [Claim], ahead: [Claim]) -> Bool {
        !owners.contains { $0.session != claim.session && $0.mode.conflicts(with: claim.mode) }
            && !ahead.contains { $0.mode.conflicts(with: claim.mode) }
    }

    private mutating func leave(_ session: String, owned: Bool) -> [String] {
        var woken: [String] = []
        for var object in objects {
            if owned { object.owners.removeAll { $0.session == session } }
            object.queue.removeAll { $0.session == session }
            var still: [Claim] = []
            for claim in object.queue {
                if Self.enters(claim, owners: object.owners, ahead: still) {
                    object.owners.append(claim)
                    woken.append(claim.session)
                } else {
                    still.append(claim)
                }
            }
            object.queue = still
            store(object)
        }
        return woken
    }

    private mutating func store(_ object: Object) {
        let empty = object.owners.isEmpty && object.queue.isEmpty
        if let index = objects.firstIndex(where: { $0.name == object.name }) {
            if empty { objects.remove(at: index) } else { objects[index] = object }
        } else if !empty {
            objects.append(object)
        }
    }
}

/// An exchange between sessions, statement by statement. Who waits for whom is not written down: it
/// comes from the `LockTable`.
public struct LockScript: Sendable {
    public enum Action: Sendable {
        /// A statement that contends for no lock, or something that happens to the session while it waits.
        case run
        /// Requests the locks one by one and stops at the first that isn't granted. - alone: a
        /// statement outside `BEGIN`: the frame still shows it with the lock at the step where it
        /// gets it, and at the next one it has already finished.
        case request([(object: String, mode: LockMode)], alone: Bool = false)
        /// `COMMIT` or `ROLLBACK`.
        case end
        /// Gives up waiting, with the SQLSTATE of the error. - aborts: the transaction goes down
        /// with it and releases what it held.
        case fail(String, aborts: Bool)
    }

    public struct Step: Sendable {
        public let session: String
        public let sql: String
        public let action: Action

        public init(_ session: String, _ sql: String, _ action: Action) {
            self.session = session
            self.sql = sql
            self.action = action
        }
    }

    /// What is seen after a step.
    public struct Moment: Sendable {
        public let table: LockTable
        /// Who is waiting and since which step.
        public let waiting: [String: Int]
        /// Who has an open transaction.
        public let open: Set<String>
        /// Who stopped waiting at this step.
        public let woken: [String]
    }

    public let sessions: [String]
    public let steps: [Step]
    public let moments: [Moment]

    /// For a story whose moments come ready-made.
    init(sessions: [String], _ steps: [Step], moments: [Moment]) {
        self.sessions = sessions
        self.steps = steps
        self.moments = moments
    }

    /// A waiting session sends no statements: its step can only be giving up.
    public init(sessions: [String], _ steps: [Step]) {
        self.sessions = sessions
        self.steps = steps
        var table = LockTable(), waiting: [String: Int] = [:], open: Set<String> = [], moments: [Moment] = []
        /// What remains to be requested by whoever stopped in the middle of a statement.
        var rest: [String: [(object: String, mode: LockMode)]] = [:]
        var alone: Set<String> = []
        func ask(_ session: String, _ wanted: [(object: String, mode: LockMode)], at index: Int) {
            for (place, item) in wanted.enumerated() where !table.request(session, item.object, item.mode) {
                waiting[session] = waiting[session] ?? index
                rest[session] = Array(wanted[(place + 1)...])
                return
            }
            waiting[session] = nil
            rest[session] = nil
        }
        for (index, step) in steps.enumerated() {
            var woken: [String] = []
            for session in sessions where alone.contains(session) && waiting[session] == nil {
                woken += table.release(session)
                alone.remove(session)
                open.remove(session)
            }
            switch step.action {
            case .run:
                break
            case .request(let wanted, let single):
                if single { alone.insert(step.session) }
                ask(step.session, wanted, at: index)
            case .end:
                woken += table.release(step.session)
            case .fail(_, let aborts):
                woken += aborts ? table.release(step.session) : table.giveUp(step.session)
                if aborts { alone.remove(step.session) }
                waiting[step.session] = nil
                rest[step.session] = nil
            }
            for session in woken { ask(session, rest[session] ?? [], at: index) }
            switch step.action {
            case .end, .fail(_, aborts: true): open.remove(step.session)
            case .fail(_, aborts: false): break
            default: open.insert(step.session)
            }
            moments.append(Moment(table: table, waiting: waiting, open: open, woken: woken.filter { waiting[$0] == nil }))
        }
        self.moments = moments
    }
}
