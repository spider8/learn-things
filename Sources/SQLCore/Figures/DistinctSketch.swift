/// A estimativa por k menores valores (KMV) do `c32-x27`, com o mesmo hash do servidor.
package enum DistinctSketch {
    package static let sessions = 1...20_000
    package static let januaryFebruary = 1...4_997
    package static let februaryMarch = 2_626...7_623

    package static func position(_ session: Int) -> Double { (Double(PostgresHash.int4(session)) + 2_147_483_648) / 4_294_967_296 }

    package static func smallest(_ k: Int, of sessions: ClosedRange<Int>) -> [Double] {
        Array(sessions.map(position).sorted().prefix(k))
    }

    package static func estimate(_ kept: [Double]) -> Int {
        guard let last = kept.last, last > 0 else { return kept.count }
        return Int((Double(kept.count - 1) / last).rounded())
    }

    package static func merged(_ a: [Double], _ b: [Double], k: Int) -> [Double] { Array(Set(a).union(b).sorted().prefix(k)) }
}
