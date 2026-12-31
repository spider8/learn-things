/// Saving an order and publishing an event, with a crash between two steps.
package struct OutboxRun: Hashable, Sendable {
    package enum Order: CaseIterable, Sendable { case writeFirst, publishFirst, outbox }
    package enum Act: Sendable { case insert, commit, publish, insertEvent, pick, mark }

    package var order: Order
    /// How many steps finished before the crash.
    package var done: Int

    package init(_ order: Order, done: Int) {
        self.order = order
        self.done = done
    }

    package static func acts(_ order: Order) -> [Act] {
        switch order {
        case .writeFirst: [.insert, .commit, .publish]
        case .publishFirst: [.insert, .publish, .commit]
        case .outbox: [.insert, .insertEvent, .commit, .pick, .publish, .mark]
        }
    }

    package var acts: [Act] { Self.acts(order) }
    package var crashes: Bool { done < acts.count }
    package var hasOrder: Bool { acts.prefix(done).contains(.commit) }

    /// Events in the queue after everything comes back. In the outbox, another consumer finds the
    /// unmarked row and publishes.
    package var events: Int {
        let before = acts.prefix(done).contains(.publish) ? 1 : 0
        guard order == .outbox, hasOrder, crashes else { return before }
        return before + 1
    }
}
