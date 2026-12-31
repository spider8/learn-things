/// `SELECT count(*) FROM events WHERE account = f()`, com a mesma função prometendo três coisas. Medido no capítulo 25.
package enum Volatility: String, CaseIterable, Sendable {
    case volatile = "VOLATILE", stable = "STABLE", immutable = "IMMUTABLE"

    package static let pages = 736
    package static let rows = 100_000

    package var callsPlanning: Int { self == .volatile ? 0 : 1 }
    package var callsRunning: Int {
        switch self {
        case .volatile: Self.rows
        case .stable: 1
        case .immutable: 0
        }
    }
    package var usesIndex: Bool { self != .volatile }
    /// Com o índice: duas páginas dele e uma da tabela por linha achada.
    package var pagesRead: Int { usesIndex ? 102 : Self.pages }

    /// As páginas da tabela onde estão as cem linhas da conta 7, uma a cada mil linhas.
    package static let hits: Set<Int> = Set((0..<100).map { ($0 * 1000 + 6) / 136 })
}
