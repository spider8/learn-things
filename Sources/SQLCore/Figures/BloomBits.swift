import Foundation

/// O bloom filter de 64 bits do LSM de brinquedo do capítulo 23, com o mesmo hash.
package struct BloomBits: Sendable, Equatable {
    package static let size = 64
    /// As chaves da `sstable_2`.
    package static let stored = [2, 5, 13, 14, 15, 16].map(name)
    /// As que se pode acrescentar, na ordem.
    package static let extra = (20..<44).map(name)
    /// Está, não está, não está, e uma que não está mas acende os três por acaso.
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
    /// A chance de uma chave que não está encontrar os três bits acesos.
    package var falsePositive: Double { pow(Double(lit.count) / Double(Self.size), 3) }
}
