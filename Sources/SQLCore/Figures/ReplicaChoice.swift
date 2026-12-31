/// A leitura que vem 3 s depois da escrita, na fotografia das quatro réplicas (`replicas_snapshot`).
package struct ReplicaChoice: Hashable, Sendable {
    package enum Replica: String, CaseIterable, Sendable {
        case a, b, c, d
        package var replayed: String {
            switch self {
            case .a: "5A/1F7FFF00"
            case .b: "5A/1F000000"
            case .c: "5A/1F800010"
            case .d: "59/F0000000"
            }
        }
        /// Há quanto tempo foi confirmada a última transação que ela reaplicou.
        package var millisecondsBehind: Int {
            switch self {
            case .a: 200
            case .b: 3_900
            case .c: 50
            case .d: 82_100
            }
        }
    }

    package enum Technique: Hashable, CaseIterable, Sendable {
        case none, twoSeconds, fiveSeconds, sticky, token
        package var primaryFor: Int? { self == .twoSeconds ? 2_000 : self == .fiveSeconds ? 5_000 : nil }
    }

    package static let token = "5A/1F7FFF00"
    package static let sinceWrite = 3_000

    package var replica: Replica
    package var technique: Technique

    package init(_ replica: Replica, _ technique: Technique) {
        self.replica = replica
        self.technique = technique
    }

    package var replicaHasWrite: Bool { replica.millisecondsBehind < Self.sinceWrite }

    package var readsPrimary: Bool {
        technique.primaryFor.map { Self.sinceWrite < $0 } ?? (technique == .token && !replicaHasWrite)
    }
    package var seesWrite: Bool { readsPrimary || replicaHasWrite }
}
