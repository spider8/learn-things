/// Patroni's leader key, in seconds since the last renewal, with the defaults from the documentation.
package struct LeaderLease: Hashable, Sendable {
    package enum Trouble: CaseIterable, Sendable {
        /// The primary is left alone; the replicas and etcd keep talking to each other.
        case isolated
        /// etcd loses the majority: nobody renews or takes the key.
        case noQuorum
    }
    package enum Guardian: CaseIterable, Sendable {
        case patroni
        /// The agent hung, and PostgreSQL is still up.
        case hung
        case hungWithWatchdog
    }

    package static let ttl = 30, loopWait = 10, safetyMargin = 5, horizon = 50
    /// Electing and promoting is not instantaneous; one second is illustration, not measurement.
    package static let promotion = 1
    package static let rowsPerSecond = 10

    package var trouble = Trouble.isolated
    package var guardian = Guardian.patroni
    package var cut = 4
    package var retryTimeout = 10
    package var synchronous = false

    package init() {}

    package var respectsRule: Bool { Self.loopWait + 2 * retryTimeout <= Self.ttl }

    /// Until when node A accepts writes. The next turn of the loop tries for `retry_timeout` and
    /// then gives up.
    package var oldStops: Int {
        switch guardian {
        case .patroni: min(Self.loopWait + retryTimeout, Self.horizon)
        case .hung: Self.horizon
        case .hungWithWatchdog: Self.ttl - Self.safetyMargin
        }
    }

    /// When node B starts accepting writes; without a majority in etcd, never.
    package var newStarts: Int? { trouble == .isolated ? Self.ttl + Self.promotion : nil }

    /// With `synchronous_mode`, the isolated node A stops confirming right at the failure: each
    /// COMMIT waits for the replica, and Patroni can only remove it from
    /// `synchronous_standby_names` after removing it from the `/sync` key, which is in etcd.
    package var waitsForReplica: Bool { synchronous && trouble == .isolated }

    /// Until when node A confirms writes.
    package var oldConfirms: Int { waitsForReplica ? min(cut, oldStops) : oldStops }

    /// Nobody confirms writes.
    package var nobody: Range<Int>? {
        let end = newStarts ?? Self.horizon
        return oldConfirms < end ? oldConfirms..<end : nil
    }

    package var both: Range<Int>? { newStarts.flatMap { $0 < oldStops ? $0..<oldStops : nil } }

    /// Rows confirmed by node A that didn't reach anyone and disappear when it comes back as a replica.
    package var lostRows: Int { trouble == .isolated ? max(0, oldConfirms - cut) * Self.rowsPerSecond : 0 }
}
