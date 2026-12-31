import Foundation

/// The 64-bit bloom filter of the toy LSM from chapter 23, with the same hash.
package struct BloomBits: Sendable, Equatable {
    package static let size = 64
    /// The keys of `sstable_2`.
    package static let stored = [2, 5, 13, 14, 15, 16].map(name)
    /// The ones that can be added, in order.
    package static let extra = (20..<44).map(name)
    /// Is there, isn't there, isn't there, and one that isn't there but highlights all three by chance.
    package static let asked = ["user:005", "user:010", "user:999", "z700"]

    package static func name(_ n: Int) -> String { String(format: "user:%03d", n) }
    package static func positions(_ key: String) -> [Int] {
        let hash = PostgresHash.text(key)
        return [hash, hash >> 6, hash >> 12].map { Int($0 & 63) }
    }

    package let keys: [String]
    package let lit: Set<Int>
    package init(extra: Int = 0) {
        keys = Self.stored + Self.extra.prefix(extra)
        lit = Set(keys.flatMap(Self.positions))
    }

    package func maybe(_ key: String) -> Bool { Self.positions(key).allSatisfy(lit.contains) }
    /// The chance that a key that isn't there finds all three bits set.
    package var falsePositive: Double { pow(Double(lit.count) / Double(Self.size), 3) }
}
