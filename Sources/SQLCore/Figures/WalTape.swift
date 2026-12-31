/// A primary and a physical replica on the same WAL tape, hour by hour: something breaks at hour 1,
/// and the model says who needs to keep what. All in GB.
package struct WalTape: Sendable {
    /// - network: the replica stops receiving. - replay: it receives, and doesn't replay.
    package enum Trouble: CaseIterable, Sendable { case network, replay }
    package enum Slot: CaseIterable, Sendable { case none, unlimited, limited }
    /// The `wal_status` of `pg_replication_slots`.
    package enum Status: String, Sendable { case reserved, extended, lost }

    package struct Frame: Sendable {
        package enum Event: Sendable {
            case normal, breaks, waits
            /// The primary recycled WAL the replica didn't have yet, or the slot went past the ceiling.
            case recycled, slotLost
            case primaryFull, replicaFull
            /// The cause is gone: the replica catches up, or asks for a segment that no longer exists.
            case caughtUp, refused
        }
        package let hour: Int
        package let event: Event
        package let insert: Int
        package let received: Int
        package let replayed: Int
        /// From where on the primary still has the tape.
        package let keptFrom: Int
        package let status: Status?
        package var primaryDisk: Int { min(insert - keptFrom, WalTape.disk) }
        package var replicaDisk: Int { min(received - replayed + WalTape.floor, WalTape.disk) }
        package var behind: Int { insert - replayed }
    }

    package static let rate = 20
    package static let disk = 120
    /// The ceiling per slot and the leftover without a slot, those of the chapter's `postgresql.conf`.
    package static let limit = 100
    package static let floor = 2
    /// Up to where the retained WAL still counts as `reserved`: `max_wal_size`.
    package static let reserved = 4

    package let frames: [Frame]
    package let hours: Int

    /// - hours: how long the problem lasts.
    package init(_ trouble: Trouble, slot: Slot, hours: Int) {
        self.hours = hours
        var insert = Self.rate, received = insert, replayed = insert, lost = false, frames: [Frame] = []
        for hour in 0...(hours + 2) {
            if hour > 0 { insert += Self.rate }
            let broken = (2...(hours + 1)).contains(hour), back = hour == hours + 2
            if broken, trouble == .replay { received = insert }
            if !broken, !lost { (received, replayed) = (insert, insert) }

            var keptFrom = insert - Self.floor, event: Frame.Event = broken ? .waits : hour == 1 ? .breaks : back ? (lost ? .refused : .caughtUp) : .normal
            var status: Status?
            if slot != .none, !lost {
                keptFrom = min(keptFrom, received)
                if slot == .limited, insert - keptFrom > Self.limit { (keptFrom, lost, event) = (insert - Self.floor, true, .slotLost) }
                status = insert - keptFrom > Self.reserved ? .extended : .reserved
            } else if slot == .none, broken, !lost, received < keptFrom {
                (lost, event) = (true, .recycled)
            }
            if slot != .none, lost { status = .lost }
            if insert - keptFrom >= Self.disk { event = .primaryFull }
            if received - replayed >= Self.disk { event = .replicaFull }
            frames.append(Frame(hour: hour, event: event, insert: insert, received: received, replayed: replayed, keptFrom: keptFrom, status: status))
            if event == .primaryFull || event == .replicaFull { break }
        }
        self.frames = frames
    }
}
