/// Um primário e uma réplica física sobre a mesma fita de WAL, hora a hora: alguma coisa quebra na hora 1, e
/// o modelo diz quem precisa guardar o quê. Tudo em GB.
package struct WalTape: Sendable {
    /// - network: a réplica para de receber. - replay: ela recebe, e não reaplica.
    package enum Trouble: CaseIterable, Sendable { case network, replay }
    package enum Slot: CaseIterable, Sendable { case none, unlimited, limited }
    /// O `wal_status` de `pg_replication_slots`.
    package enum Status: String, Sendable { case reserved, extended, lost }

    package struct Frame: Sendable {
        package enum Event: Sendable {
            case normal, breaks, waits
            /// O primário reciclou WAL que a réplica ainda não tinha, ou o slot passou do teto.
            case recycled, slotLost
            case primaryFull, replicaFull
            /// A causa sumiu: a réplica alcança, ou pede um segmento que não existe mais.
            case caughtUp, refused
        }
        package let hour: Int
        package let event: Event
        package let insert: Int
        package let received: Int
        package let replayed: Int
        /// De onde em diante o primário ainda tem a fita.
        package let keptFrom: Int
        package let status: Status?
        package var primaryDisk: Int { min(insert - keptFrom, WalTape.disk) }
        package var replicaDisk: Int { min(received - replayed + WalTape.floor, WalTape.disk) }
        package var behind: Int { insert - replayed }
    }

    package static let rate = 20
    package static let disk = 120
    /// O teto por slot e a sobra sem slot, os do `postgresql.conf` do capítulo.
    package static let limit = 100
    package static let floor = 2
    /// Até onde o WAL retido ainda conta como `reserved`: o `max_wal_size`.
    package static let reserved = 4

    package let frames: [Frame]
    package let hours: Int

    /// - hours: quanto tempo dura o problema.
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
