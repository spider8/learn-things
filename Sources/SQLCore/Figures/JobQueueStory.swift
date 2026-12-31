/// Three workers take jobs from the same table, with three ways of choosing the next one.
public struct JobQueueStory: Sendable {
    public enum Pick: String, CaseIterable, Sendable {
        /// `WHERE id = (SELECT … LIMIT 1) AND status = 'pendente'`
        case plain
        case forUpdate, skipLocked

        public var clause: String {
            switch self {
            case .plain: ""
            case .forUpdate: " FOR UPDATE"
            case .skipLocked: " FOR UPDATE SKIP LOCKED"
            }
        }

        /// A worker's dequeue statement.
        public func sql(worker: String) -> String {
            let guarded = self == .plain ? " AND status = 'pendente'" : ""
            return "UPDATE jobs SET status = 'rodando', worker = '\(worker)' WHERE id = (SELECT id FROM jobs WHERE status = 'pendente' ORDER BY id LIMIT 1\(clause))\(guarded) RETURNING id"
        }
    }

    public enum Hand: Sendable, Equatable {
        case idle
        case works(Int)
        case waits(Int)
        /// `UPDATE 0`: the chosen job already belonged to another.
        case empty
        case finished(Int)
        case fell
    }

    public enum Job: Sendable, Equatable {
        case pending
        case held(String)
        case done(String)
    }

    public struct Moment: Sendable, Equatable {
        public var jobs = [Job](repeating: .pending, count: JobQueueStory.count)
        public var hands: [String: Hand] = Dictionary(uniqueKeysWithValues: JobQueueStory.workers.map { ($0, .idle) })
        /// The jobs each worker found locked and skipped.
        public var skipped: [String: [Int]] = [:]
        /// Seconds since the first dequeue.
        public var seconds = 0.0

        public var done: Int { jobs.count { if case .done = $0 { true } else { false } } }
    }

    public static let workers = ["A", "B", "C"]
    public static let count = 5
    /// How long each job takes, in seconds: an example value.
    public static let work = 2.0

    public let moments: [Moment]
    /// Who acts at each step; `nil` at the first, where nothing has happened.
    public let actors: [String?]

    /// - falls: worker A crashes in the middle of the job, and its transaction is rolled back.
    public init(_ pick: Pick, falls: Bool) {
        var now = Moment(), moments = [now], actors: [String?] = [nil]
        /// Who holds each job in their transaction, and the time it started.
        var started: [String: Double] = [:]

        func take(_ worker: String) {
            switch pick {
            case .skipLocked:
                let locked = now.jobs.indices.filter { if case .held = now.jobs[$0] { true } else { false } }
                guard let next = now.jobs.firstIndex(of: .pending) else { return now.hands[worker] = .empty }
                now.skipped[worker] = locked.filter { $0 < next }.map { $0 + 1 }
                hold(worker, next)
            case .plain, .forUpdate:
                // Both stop at the first job that isn't done yet.
                guard let next = now.jobs.firstIndex(where: { if case .done = $0 { false } else { true } }) else { return now.hands[worker] = .empty }
                if case .held = now.jobs[next] { now.hands[worker] = .waits(next + 1) } else { hold(worker, next) }
            }
        }
        func hold(_ worker: String, _ job: Int) {
            now.jobs[job] = .held(worker)
            now.hands[worker] = .works(job + 1)
            started[worker] = now.seconds
        }

        for worker in Self.workers {
            take(worker)
            moments.append(now)
            actors.append(worker)
        }
        for worker in Self.workers {
            guard case .works(let job) = now.hands[worker] else { continue }
            let crash = falls && worker == "A"
            now.seconds = max(now.seconds, (started[worker] ?? 0) + (crash ? Self.work / 2 : Self.work))
            now.jobs[job - 1] = crash ? .pending : .done(worker)
            now.hands[worker] = crash ? .fell : .finished(job)
            for other in Self.workers where now.hands[other] == .waits(job) {
                // Without a lock in the subquery, the job has already been chosen: if another one
                // finished it, there is no second choice.
                if pick == .plain, !crash { now.hands[other] = .empty } else { take(other) }
            }
            moments.append(now)
            actors.append(worker)
        }
        self.moments = moments
        self.actors = actors
    }
}
