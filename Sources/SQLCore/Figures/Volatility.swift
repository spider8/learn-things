/// `SELECT count(*) FROM events WHERE account = f()`, with the same function promising three
/// things. Measured in chapter 25.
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
    /// With the index: two of its pages and one of the table per row found.
    package var pagesRead: Int { usesIndex ? 102 : Self.pages }

    /// The table pages where the hundred rows of account 7 are, one every thousand rows.
    package static let hits: Set<Int> = Set((0..<100).map { ($0 * 1000 + 6) / 136 })
}
