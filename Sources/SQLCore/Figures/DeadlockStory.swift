/// Duas transferências entre as contas 1 e 2, com o relógio do detector: cada sessão procura um ciclo uma
/// vez, `deadlock_timeout` depois de começar a esperar. A vítima sai daí.
public struct DeadlockStory: Sendable {
    public enum Order: String, CaseIterable, Sendable {
        /// Cada uma começa pela conta de onde sai o dinheiro.
        case crossed
        /// As duas começam pela conta 1.
        case byID
    }

    /// Uma espera na régua do tempo.
    public struct Wait: Sendable, Equatable {
        public let session: String
        public let from: Double
        public let to: Double
        /// A hora em que o detector desta sessão roda, se ela ainda espera.
        public var check: Double? { from + DeadlockStory.timeout <= to ? from + DeadlockStory.timeout : nil }
    }

    /// O padrão de `deadlock_timeout`, em segundos.
    public static let timeout = 1.0

    public let script: LockScript
    /// A hora de cada passo, em segundos desde o primeiro `UPDATE`.
    public let seconds: [Double]
    public let waits: [Wait]
    public let victim: String?

    /// - pause: quanto passa entre a primeira espera e o comando seguinte.
    /// - accounts: os nomes das contas 1 e 2 no idioma da tela.
    public init(_ order: Order, pause: Double, accounts: (String, String)) {
        let change = LockMode.row(.forNoKeyUpdate)
        func update(_ session: String, _ amount: String, _ account: Int) -> LockScript.Step {
            .init(session, "UPDATE accounts SET balance = balance \(amount) WHERE id = \(account)", .request([(account == 1 ? accounts.0 : accounts.1, change)]))
        }
        func detector(_ session: String) -> LockScript.Step { .init(session, "", .run) }

        switch order {
        case .crossed:
            let first = 0.5, closed = first + pause
            var steps = [update("A", "- 10", 1), update("B", "- 20", 2), update("A", "+ 10", 2)]
            seconds = [0, 0.1, first] + (first + Self.timeout < closed
                ? [first + Self.timeout, closed, closed + Self.timeout, closed + Self.timeout + 0.1]
                : [closed, first + Self.timeout, first + Self.timeout + 0.1])
            // O detector de A só acha alguma coisa se B já fechou o ciclo.
            let early = first + Self.timeout < closed, loser = early ? "B" : "A", winner = early ? "A" : "B"
            if early { steps.append(detector("A")) }
            steps += [update("B", "+ 20", 1), .init(loser, "", .fail("40P01", aborts: true)), .init(winner, "COMMIT", .end)]
            script = LockScript(sessions: ["A", "B"], steps)
            victim = loser
            let end = (early ? closed : first) + Self.timeout
            waits = [Wait(session: "A", from: first, to: end), Wait(session: "B", from: closed, to: end)]
        case .byID:
            let blocked = 0.3, moves = blocked + pause
            var steps = [update("A", "- 10", 1), update("B", "+ 20", 1)]
            let checks = blocked + Self.timeout < moves
            seconds = [0, blocked] + (checks ? [blocked + Self.timeout] : []) + [moves, moves + 0.1, moves + 0.2, moves + 0.3]
            if checks { steps.append(detector("B")) }
            steps += [update("A", "+ 10", 2), .init("A", "COMMIT", .end), update("B", "- 20", 2), .init("B", "COMMIT", .end)]
            script = LockScript(sessions: ["A", "B"], steps)
            victim = nil
            waits = [Wait(session: "B", from: blocked, to: moves + 0.1)]
        }
    }

    /// Se o passo é a hora de um detector que não acha ciclo.
    public func checksInVain(at step: Int) -> Bool {
        if case .run = script.steps[step].action { true } else { false }
    }
}
