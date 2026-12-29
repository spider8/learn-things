/// A lei de Little num pool: conexões ocupadas = chegadas por segundo × duração da transação.
package struct PoolLoad: Sendable {
    package static let sizes = [10, 33, 100], arrivals = [100, 500, 1_000, 5_000]
    /// 16 núcleos × 2 + 1 disco: acima disso, mais conexões trabalhando não rendem mais.
    package static let useful = 33
    package static let work = 0.005, call = 0.2

    package let size: Int, arrivals: Int
    /// A chamada HTTP acontece com a transação aberta.
    package let inside: Bool

    package init(size: Int, arrivals: Int, inside: Bool) {
        self.size = size
        self.arrivals = arrivals
        self.inside = inside
    }

    /// Quanto tempo cada transação segura a conexão. Os 5 ms de banco cabem nos 200 da chamada que o texto conta.
    package var hold: Double { inside ? Self.call : Self.work }
    /// Transações por segundo, no máximo.
    package var capacity: Int { Int((min(Double(size) / hold, Double(Self.useful) / Self.work)).rounded()) }
    package var needed: Double { Double(arrivals) * hold }
    package var busy: Int { min(size, Int(needed.rounded(.up))) }
    /// Das ocupadas, as que estão fazendo o banco trabalhar neste instante.
    package var working: Int { min(busy, max(1, Int((Double(min(arrivals, capacity)) * Self.work).rounded(.up)))) }
    /// Quanto a fila cresce por segundo.
    package var backlog: Int { max(0, arrivals - capacity) }
}
