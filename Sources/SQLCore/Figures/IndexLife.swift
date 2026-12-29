/// As folhas de um índice de 100 mil inteiros depois de um `DELETE` numa faixa (10.001 a 90.000) ou espalhado (nove em cada
/// dez), do `VACUUM`, de 50 mil chaves novas no fim e do `REINDEX`.
package struct IndexLife: Hashable, Sendable {
    package enum Pattern: CaseIterable, Sendable { case range, scattered }
    package enum Stage: Int, CaseIterable, Sendable { case built, deleted, vacuumed, inserted, reindexed }

    /// Quantas entradas o `nbtree` deixa numa folha que cresce pelo fim, com `fillfactor` 90.
    package static let perLeaf = 366

    /// Quantas entradas há em cada folha, na ordem do arquivo; `nil` é uma página apagada, à espera de uso.
    package let leaves: [Int?]
    /// As mortas que continuam lá até o `VACUUM`.
    package let dead: Int
    package let filePages: Int

    package init(_ pattern: Pattern, _ stage: Stage) {
        func lives(_ key: Int) -> Bool { pattern == .range ? !(10_001...90_000).contains(key) : key % 10 == 0 }
        func packed(_ count: Int) -> [Int?] { stride(from: 0, to: count, by: Self.perLeaf).map { min(Self.perLeaf, count - $0) } }
        var leaves = packed(100_000)
        let kept = (1...100_000).count(where: lives)
        dead = stage == .deleted ? 100_000 - kept : 0
        if stage.rawValue >= Stage.vacuumed.rawValue {
            leaves = leaves.indices.map { leaf in
                let count = (leaf * Self.perLeaf + 1...min((leaf + 1) * Self.perLeaf, 100_000)).count(where: lives)
                return count == 0 ? nil : count
            }
        }
        if stage == .inserted {
            // A última folha enche primeiro. As seguintes ocupam as páginas apagadas e, sem nenhuma, esticam o arquivo.
            var left = 50_000
            let room = Self.perLeaf - 100_000 % Self.perLeaf
            leaves[leaves.count - 1]! += room
            left -= room
            for chunk in packed(left) {
                if let free = leaves.firstIndex(of: nil) { leaves[free] = chunk } else { leaves.append(chunk) }
            }
        }
        if stage == .reindexed { leaves = packed(kept + 50_000) }
        self.leaves = leaves
        // Mais a metapage e a raiz; acima de 407 folhas, dois nós internos embaixo de uma raiz nova.
        filePages = leaves.count + (leaves.count > IntIndex.capacity ? 4 : 2)
    }

    package var used: Int { leaves.count { $0 != nil } }
    package var free: Int { leaves.count - used }
    package var entries: Int { leaves.reduce(0) { $0 + ($1 ?? 0) } }
}
