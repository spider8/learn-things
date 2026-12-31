/// Two transfers between accounts 1 and 2, with the detector's clock: each session looks for a
/// cycle once, `deadlock_timeout` after it starts waiting. The victim comes out of that.
public struct DeadlockStory: Sendable {
    public enum Order: String, CaseIterable, Sendable {
        /// Each one starts with the account the money comes from.
        case crossed
        /// Both start with account 1.
        case byID
    }

    /// A wait on the timeline.
    public struct Wait: Sendable, Equatable {
        public let session: String
        public let from: Double
        public let to: Double
        /// The time at which this session's detector runs, if it is still waiting.
        public var check: Double? { from + DeadlockStory.timeout <= to ? from + DeadlockStory.timeout : nil }
    }

    /// The default of `deadlock_timeout`, in seconds.
    public static let timeout = 1.0

    public let script: LockScript
    /// The time of each step, in seconds since the first `UPDATE`.
    public let seconds: [Double]
    public let waits: [Wait]
    public let victim: String?

    /// - pause: how long passes between the first wait and the next statement.
    /// - accounts: the names of accounts 1 and 2 in the interface language.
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
            // A's detector only finds something if B has already closed the cycle.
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

    /// Whether the step is the time of a detector that finds no cycle.
    public func checksInVain(at step: Int) -> Bool {
        if case .run = script.steps[step].action { true } else { false }
    }
}
