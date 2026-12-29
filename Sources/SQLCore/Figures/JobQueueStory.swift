/// Três workers tiram jobs da mesma tabela, com três jeitos de escolher o próximo.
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

        /// O comando de dequeue de um worker.
        public func sql(worker: String) -> String {
            let guarded = self == .plain ? " AND status = 'pendente'" : ""
            return "UPDATE jobs SET status = 'rodando', worker = '\(worker)' WHERE id = (SELECT id FROM jobs WHERE status = 'pendente' ORDER BY id LIMIT 1\(clause))\(guarded) RETURNING id"
        }
    }

    public enum Hand: Sendable, Equatable {
        case idle
        case works(Int)
        case waits(Int)
        /// `UPDATE 0`: o job escolhido já era de outro.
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
        /// Os jobs que cada worker encontrou travados e pulou.
        public var skipped: [String: [Int]] = [:]
        /// Segundos desde o primeiro dequeue.
        public var seconds = 0.0

        public var done: Int { jobs.count { if case .done = $0 { true } else { false } } }
    }

    public static let workers = ["A", "B", "C"]
    public static let count = 5
    /// Quanto cada job leva, em segundos: um valor de exemplo.
    public static let work = 2.0

    public let moments: [Moment]
    /// Quem age em cada passo; `nil` no primeiro, em que nada aconteceu.
    public let actors: [String?]

    /// - falls: o worker A cai no meio do job, e a transação dele é desfeita.
    public init(_ pick: Pick, falls: Bool) {
        var now = Moment(), moments = [now], actors: [String?] = [nil]
        /// Quem tem cada job preso na sua transação, e o tempo em que começou.
        var started: [String: Double] = [:]

        func take(_ worker: String) {
            switch pick {
            case .skipLocked:
                let locked = now.jobs.indices.filter { if case .held = now.jobs[$0] { true } else { false } }
                guard let next = now.jobs.firstIndex(of: .pending) else { return now.hands[worker] = .empty }
                now.skipped[worker] = locked.filter { $0 < next }.map { $0 + 1 }
                hold(worker, next)
            case .plain, .forUpdate:
                // Os dois param no primeiro job que ainda não foi concluído.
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
                // Sem lock na subconsulta, o job já foi escolhido: se outro o concluiu, não há segunda escolha.
                if pick == .plain, !crash { now.hands[other] = .empty } else { take(other) }
            }
            moments.append(now)
            actors.append(worker)
        }
        self.moments = moments
        self.actors = actors
    }
}
