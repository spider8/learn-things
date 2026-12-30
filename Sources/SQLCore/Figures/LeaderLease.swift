/// A chave de líder do Patroni, em segundos desde a última renovação, com os padrões da documentação.
package struct LeaderLease: Hashable, Sendable {
    package enum Trouble: CaseIterable, Sendable {
        /// O primário fica sozinho; as réplicas e o etcd continuam se falando.
        case isolated
        /// O etcd perde a maioria: ninguém renova nem pega a chave.
        case noQuorum
    }
    package enum Guardian: CaseIterable, Sendable {
        case patroni
        /// O agente travou, e o PostgreSQL continua no ar.
        case hung
        case hungWithWatchdog
    }

    package static let ttl = 30, loopWait = 10, safetyMargin = 5, horizon = 50
    /// Eleger e promover não é instantâneo; um segundo é ilustração, não medida.
    package static let promotion = 1
    package static let rowsPerSecond = 10

    package var trouble = Trouble.isolated
    package var guardian = Guardian.patroni
    package var cut = 4
    package var retryTimeout = 10
    package var synchronous = false

    package init() {}

    package var respectsRule: Bool { Self.loopWait + 2 * retryTimeout <= Self.ttl }

    /// Até quando o nó A aceita escrita. A próxima volta do laço tenta por `retry_timeout` e então desiste.
    package var oldStops: Int {
        switch guardian {
        case .patroni: min(Self.loopWait + retryTimeout, Self.horizon)
        case .hung: Self.horizon
        case .hungWithWatchdog: Self.ttl - Self.safetyMargin
        }
    }

    /// Quando o nó B passa a aceitar escrita; sem maioria no etcd, nunca.
    package var newStarts: Int? { trouble == .isolated ? Self.ttl + Self.promotion : nil }

    /// Com `synchronous_mode`, o nó A isolado deixa de confirmar já na falha: cada COMMIT espera a réplica, e o Patroni
    /// só pode tirá-la de `synchronous_standby_names` depois de tirá-la da chave `/sync`, que está no etcd.
    package var waitsForReplica: Bool { synchronous && trouble == .isolated }

    /// Até quando o nó A confirma escrita.
    package var oldConfirms: Int { waitsForReplica ? min(cut, oldStops) : oldStops }

    /// Ninguém confirma escrita.
    package var nobody: Range<Int>? {
        let end = newStarts ?? Self.horizon
        return oldConfirms < end ? oldConfirms..<end : nil
    }

    package var both: Range<Int>? { newStarts.flatMap { $0 < oldStops ? $0..<oldStops : nil } }

    /// Linhas confirmadas pelo nó A que não chegaram a ninguém e somem quando ele volta como réplica.
    package var lostRows: Int { trouble == .isolated ? max(0, oldConfirms - cut) * Self.rowsPerSecond : 0 }
}
