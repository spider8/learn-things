/// A charge that loses the response on the way and tries again, with the idempotency key or without it.
package struct RetryRun: Sendable {
    package enum Trouble: CaseIterable, Sendable { case beforeInsert, beforeCommit, afterCommit, race }

    package enum Act: Hashable, Sendable {
        case request, insert, insertLost, undone, commit, replyLost, unknown, retry
        case insertAgain, conflict, commitAgain, answer
        case secondRequest, waits, emptyHanded, rereads, commitSecond
    }

    package struct Step: Hashable, Sendable {
        package let act: Act
        /// Charges committed in the database after the step.
        package let charges: Int
    }

    package let steps: [Step]
    package var charges: Int { steps.last?.charges ?? 0 }

    package init(_ trouble: Trouble, withKey: Bool) {
        var steps: [Step] = [], charges = 0
        func add(_ acts: Act...) {
            for act in acts {
                if act == .commit || act == .commitAgain || act == .commitSecond { charges += 1 }
                steps.append(Step(act: act, charges: charges))
            }
        }
        add(.request)
        switch trouble {
        case .race:
            add(.insert, .secondRequest)
            if withKey { add(.waits, .commit, .emptyHanded, .rereads) } else { add(.insertAgain, .commit, .commitSecond) }
            self.steps = steps
            return
        case .beforeInsert: add(.insertLost)
        case .beforeCommit: add(.insert, .undone)
        case .afterCommit: add(.insert, .commit, .replyLost)
        }
        add(.unknown, .retry)
        if withKey, trouble == .afterCommit { add(.conflict) } else { add(.insertAgain, .commitAgain) }
        add(.answer)
        self.steps = steps
    }
}
