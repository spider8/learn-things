/// The same two sessions, statement by statement, at any level. What each one reads, who waits, and
/// who fails is not written down: it comes from the snapshots, versions, and dependencies, as in
/// the server.
public struct AnomalyStory: Sendable {
    public enum Anomaly: String, CaseIterable, Sendable { case changingRead, phantom, readSkew, lostUpdate, writeSkew }

    public enum Verdict: Sendable, Equatable {
        case happens, prevented
        /// One of the transactions fails with `40001`.
        case refused
    }

    public struct Row: Sendable, Hashable {
        public let name: String
        public let value: Int
    }

    public enum Outcome: Sendable, Equatable {
        case value(String)
        case done, waits, failed
    }

    public struct Step: Sendable {
        public let session: String
        public internal(set) var sql: String
        let act: Act
    }

    enum Act: Sendable {
        case one(String), total, onDuty
        case set(String, Int), add(String, Int)
        /// Outside `BEGIN`: commits by itself.
        case insert(Row)
        case commit
    }

    public struct Moment: Sendable {
        /// What is committed.
        public let table: [Row]
        /// The last snapshot of each session.
        public let photos: [String: [Row]]
        /// The step at which each snapshot was taken. It goes away with the transaction.
        public let taken: [String: Int]
        /// The result of each step so far. One that was waiting changes when the wait ends.
        public let outcomes: [Outcome]
        public let open: Set<String>
    }

    public let anomaly: Anomaly
    public let level: IsolationLevel
    public private(set) var steps: [Step]
    public let moments: [Moment]
    public let verdict: Verdict

    /// Both sessions read before deciding, and both snapshots matter.
    public var bothRead: Bool { anomaly == .lostUpdate || anomaly == .writeSkew }

    public init(_ anomaly: Anomaly, at level: IsolationLevel) {
        self.anomaly = anomaly
        self.level = level
        let begin = "BEGIN ISOLATION LEVEL \(level.rawValue)"
        let balance = "SELECT balance FROM accounts WHERE id = "
        let count = "SELECT count(*) FROM on_call_shifts WHERE on_call"
        let totals = "SELECT count(*), sum(balance) FROM accounts"
        func leave(_ name: String) -> String { "UPDATE on_call_shifts SET on_call = false WHERE doctor = '\(name)'" }
        let start: [Row]
        switch anomaly {
        case .changingRead:
            start = [Row(name: "Ana", value: 1_000), Row(name: "Bruno", value: 500)]
            steps = [Step(session: "A", sql: balance + "1", act: .one("Ana")),
                     Step(session: "B", sql: "UPDATE accounts SET balance = 0 WHERE id = 1", act: .set("Ana", 0)),
                     Step(session: "A", sql: balance + "1", act: .one("Ana")),
                     Step(session: "B", sql: "COMMIT", act: .commit),
                     Step(session: "A", sql: balance + "1", act: .one("Ana")),
                     Step(session: "A", sql: "COMMIT", act: .commit)]
        case .phantom:
            start = [Row(name: "Ana", value: 1_000), Row(name: "Bruno", value: 500)]
            steps = [Step(session: "A", sql: totals, act: .total),
                     Step(session: "B", sql: "INSERT INTO accounts VALUES (3, 'Carla', 250)", act: .insert(Row(name: "Carla", value: 250))),
                     Step(session: "A", sql: totals, act: .total),
                     Step(session: "A", sql: "COMMIT", act: .commit)]
        case .readSkew:
            start = [Row(name: "Ana", value: 100), Row(name: "Bruno", value: 100)]
            steps = [Step(session: "A", sql: balance + "1", act: .one("Ana")),
                     Step(session: "B", sql: "UPDATE accounts SET balance = balance - 50 WHERE id = 1", act: .add("Ana", -50)),
                     Step(session: "B", sql: "UPDATE accounts SET balance = balance + 50 WHERE id = 2", act: .add("Bruno", 50)),
                     Step(session: "B", sql: "COMMIT", act: .commit),
                     Step(session: "A", sql: balance + "2", act: .one("Bruno")),
                     Step(session: "A", sql: "COMMIT", act: .commit)]
        case .lostUpdate:
            start = [Row(name: "Ana", value: 100)]
            steps = [Step(session: "A", sql: balance + "1", act: .one("Ana")),
                     Step(session: "B", sql: balance + "1", act: .one("Ana")),
                     Step(session: "A", sql: "UPDATE accounts SET balance = 150 WHERE id = 1", act: .set("Ana", 150)),
                     Step(session: "B", sql: "UPDATE accounts SET balance = 80 WHERE id = 1", act: .set("Ana", 80)),
                     Step(session: "A", sql: "COMMIT", act: .commit),
                     Step(session: "B", sql: "COMMIT", act: .commit)]
        case .writeSkew:
            start = [Row(name: "Alice", value: 1), Row(name: "Bob", value: 1)]
            steps = [Step(session: "A", sql: count, act: .onDuty),
                     Step(session: "B", sql: count, act: .onDuty),
                     Step(session: "A", sql: leave("Alice"), act: .set("Alice", 0)),
                     Step(session: "B", sql: leave("Bob"), act: .set("Bob", 0)),
                     Step(session: "A", sql: "COMMIT", act: .commit),
                     Step(session: "B", sql: "COMMIT", act: .commit)]
        }
        self.begin = begin
        self.start = start

        var table = start, changed: [String: Int] = [:]
        var photos: [String: [Row]] = [:], taken: [String: Int] = [:], pending: [String: [String: Int]] = [:]
        var open: Set<String> = [], dead: Set<String> = [], outcomes: [Outcome] = [], moments: [Moment] = []
        var reads: [String: Set<String>] = [:], writes: [String: Set<String>] = [:], ended: [String: Int] = [:]
        /// The statement that is waiting, whose it is, and at which step.
        var blocked: (session: String, name: String, value: (Int) -> Int, step: Int)?

        /// `false` when the row changed after the snapshot, at a level that promises a single snapshot.
        func write(_ session: String, _ name: String, _ value: (Int) -> Int) -> Bool {
            if level != .readCommitted, let at = changed[name], at > taken[session] ?? 0 { return false }
            let now = table.first { $0.name == name }?.value ?? 0
            pending[session, default: [:]][name] = value(now)
            writes[session, default: []].insert(name)
            return true
        }
        func fail(_ session: String) {
            dead.insert(session)
            pending[session] = nil
        }
        /// A transaction with one arrow coming in and another going out, and the other end already committed.
        func pivot(_ session: String) -> Bool {
            guard level == .serializable, let other = ended.keys.first(where: { $0 != session }), ended[other]! > taken[session] ?? 0 else { return false }
            let out = !(reads[session] ?? []).isDisjoint(with: writes[other] ?? []), into = !(reads[other] ?? []).isDisjoint(with: writes[session] ?? [])
            return out && into
        }

        for index in steps.indices {
            let step = steps[index]
            let me = step.session
            if case .commit = step.act {} else {
                if level == .readCommitted || taken[me] == nil {
                    photos[me] = table
                    taken[me] = index
                }
                if case .insert = step.act {} else { open.insert(me) }
            }
            let seen = (photos[me] ?? []).map { Row(name: $0.name, value: pending[me]?[$0.name] ?? $0.value) }
            var outcome = Outcome.done
            func change(_ name: String, _ value: @escaping (Int) -> Int) {
                if pending.contains(where: { $0.key != me && $0.value[name] != nil }) {
                    blocked = (me, name, value, index)
                    outcome = .waits
                } else if !write(me, name, value) {
                    fail(me)
                    outcome = .failed
                }
            }
            switch step.act {
            case .one(let name):
                reads[me, default: []].insert(name)
                outcome = .value("\(seen.first { $0.name == name }?.value ?? 0)")
            case .total:
                reads[me, default: []].formUnion(["Ana", "Bruno", "Carla"])
                outcome = .value("\(seen.count) | \(seen.reduce(0) { $0 + $1.value })")
            case .onDuty:
                reads[me, default: []].formUnion(seen.map(\.name))
                outcome = .value("\(seen.reduce(0) { $0 + $1.value })")
            case .set(let name, let value): change(name) { _ in value }
            case .add(let name, let amount): change(name) { $0 + amount }
            case .insert(let row):
                table.append(row)
                changed[row.name] = index
                photos[me] = nil
                taken[me] = nil
            case .commit:
                if dead.contains(me) {
                    steps[index].sql = "ROLLBACK"
                } else if pivot(me) {
                    outcome = .failed
                } else {
                    for (name, value) in pending[me] ?? [:] {
                        table = table.map { $0.name == name ? Row(name: name, value: value) : $0 }
                        changed[name] = index
                    }
                    ended[me] = index
                }
                pending[me] = nil
                open.remove(me)
                photos[me] = nil
                taken[me] = nil
                if let waiting = blocked {
                    blocked = nil
                    if write(waiting.session, waiting.name, waiting.value) {
                        outcomes[waiting.step] = .done
                    } else {
                        fail(waiting.session)
                        outcomes[waiting.step] = .failed
                    }
                }
            }
            outcomes.append(outcome)
            moments.append(Moment(table: table, photos: photos, taken: taken, outcomes: outcomes, open: open))
        }
        self.moments = moments

        let last = moments[moments.count - 1]
        if last.outcomes.contains(.failed) {
            verdict = .refused
        } else {
            verdict = switch anomaly {
            case .changingRead, .phantom: Set(last.outcomes.compactMap { if case .value(let v) = $0 { v } else { nil } }).count > 1 ? .happens : .prevented
            case .readSkew: last.outcomes.compactMap { if case .value(let v) = $0 { Int(v) } else { nil } }.reduce(0, +) == 200 ? .prevented : .happens
            case .lostUpdate: last.table[0].value == 80 ? .happens : .prevented
            case .writeSkew: last.table.allSatisfy { $0.value == 0 } ? .happens : .prevented
            }
        }
    }

    /// The `BEGIN` of the two sessions, and the previous rows.
    public let begin: String
    public let start: [Row]

    /// The steps each snapshot covers: those of the statement in `READ COMMITTED`, including the
    /// wait; from the first statement to the end of the transaction, or to the error, in the
    /// others.
    public func bands(of session: String) -> [ClosedRange<Int>] {
        func end(_ step: Int) -> Int { moments.indices.first { $0 >= step && moments[$0].outcomes[step] != .waits } ?? step }
        let mine = steps.indices.filter { steps[$0].session == session }
        let commands = mine.filter { if case .commit = steps[$0].act { false } else { true } }
        guard level != .readCommitted, commands.count < mine.count, let first = commands.first else { return commands.map { $0...end($0) } }
        let failure = commands.first { moments[moments.count - 1].outcomes[$0] == .failed }
        return [first...(failure.map(end) ?? mine[mine.count - 1])]
    }
}
