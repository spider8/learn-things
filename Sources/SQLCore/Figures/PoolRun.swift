/// Three clients, a PgBouncer, and two real connections: what a statement from client A leaves behind.
package struct PoolRun: Sendable {
    package enum Mode: CaseIterable, Sendable { case transaction, session }

    package enum Command: CaseIterable, Sendable {
        case set, setLocal, lock, xactLock, prepare, listen, temp

        package var sql: String {
            switch self {
            case .set: "SET work_mem = '256MB'"
            case .setLocal: "SET LOCAL work_mem = '256MB'"
            case .lock: "SELECT pg_advisory_lock(42)"
            case .xactLock: "SELECT pg_advisory_xact_lock(43)"
            case .prepare: "PREPARE search AS SELECT 1"
            case .listen: "LISTEN avisos"
            case .temp: "CREATE TEMP TABLE draft (id int)"
            }
        }

        /// What the real connection now carries.
        package var state: String {
            switch self {
            case .set, .setLocal: "work_mem = 256MB"
            case .lock: "advisory lock 42"
            case .xactLock: "advisory lock 43"
            case .prepare: "PREPARE busca"
            case .listen: "LISTEN avisos"
            case .temp: "TEMP rascunho"
            }
        }

        package var survivesCommit: Bool { self != .setLocal && self != .xactLock }

        /// What client A tries in the next transaction, counting on what it did in the first.
        package var next: String {
            switch self {
            case .set, .setLocal: "SHOW work_mem"
            case .lock: "SELECT pg_advisory_unlock(42)"
            case .xactLock: "SELECT pg_try_advisory_xact_lock(43)"
            case .prepare: "EXECUTE busca"
            case .listen: "SELECT count(*) FROM pg_listening_channels()"
            case .temp: "SELECT count(*) FROM draft"
            }
        }

        /// What the other connection answers: a value or a SQLSTATE.
        package var answer: String {
            switch self {
            case .set, .setLocal: "4MB"
            case .lock: "false"
            case .xactLock: "true"
            case .prepare: "26000"
            case .listen: "0"
            case .temp: "42P01"
            }
        }
    }

    package struct Frame: Hashable, Sendable {
        /// The client on each real connection; clients are 0, 1, and 2.
        package var holders: [Int?] = [nil, nil]
        package var waiting: Set<Int> = []
        package var carried: String?
        /// The connection carries something its client didn't put there.
        package var foreign = false
        package var phase: Phase = .idle
    }
    package enum Phase: Sendable { case idle, ran, committed, handedOver, returned, waiting, released }

    package let frames: [Frame]

    package init(_ mode: Mode, _ command: Command) {
        let kept = command.survivesCommit ? command.state : nil
        frames = switch mode {
        case .transaction: [
            Frame(),
            Frame(holders: [0, nil], carried: command.state, phase: .ran),
            Frame(carried: kept, phase: .committed),
            Frame(holders: [1, nil], carried: kept, foreign: kept != nil, phase: .handedOver),
            Frame(holders: [1, 0], carried: kept, foreign: kept != nil, phase: .returned),
        ]
        case .session: [
            Frame(),
            Frame(holders: [0, 1], waiting: [2], carried: command.state, phase: .ran),
            Frame(holders: [0, 1], waiting: [2], carried: kept, phase: .waiting),
            Frame(holders: [2, 1], phase: .released),
        ]
        }
    }
}
