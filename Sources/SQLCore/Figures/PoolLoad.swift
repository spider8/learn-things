/// Little's law in a pool: busy connections = arrivals per second × duration of the transaction.
package struct PoolLoad: Sendable {
    package static let sizes = [10, 33, 100], arrivals = [100, 500, 1_000, 5_000]
    /// 16 cores × 2 + 1 disk: above that, more connections working don't yield more.
    package static let useful = 33
    package static let work = 0.005, call = 0.2

    package let size: Int, arrivals: Int
    /// The HTTP call happens with the transaction open.
    package let inside: Bool

    package init(size: Int, arrivals: Int, inside: Bool) {
        self.size = size
        self.arrivals = arrivals
        self.inside = inside
    }

    /// How long each transaction holds the connection. The 5 ms of database work fit within the 200
    /// of the call that the text describes.
    package var hold: Double { inside ? Self.call : Self.work }
    /// Transactions per second, at most.
    package var capacity: Int { Int((min(Double(size) / hold, Double(Self.useful) / Self.work)).rounded()) }
    package var needed: Double { Double(arrivals) * hold }
    package var busy: Int { min(size, Int(needed.rounded(.up))) }
    /// Of the busy ones, those making the database work at this instant.
    package var working: Int { min(busy, max(1, Int((Double(min(arrivals, capacity)) * Self.work).rounded(.up)))) }
    /// How much the queue grows per second.
    package var backlog: Int { max(0, arrivals - capacity) }
}
