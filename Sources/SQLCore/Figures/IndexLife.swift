/// The leaves of an index of 100 thousand integers after a `DELETE` in a range (10,001 to 90,000)
/// or a scattered one (nine out of ten), `VACUUM`, 50 thousand new keys at the end, and `REINDEX`.
package struct IndexLife: Hashable, Sendable {
    package enum Pattern: CaseIterable, Sendable { case range, scattered }
    package enum Stage: Int, CaseIterable, Sendable { case built, deleted, vacuumed, inserted, reindexed }

    /// How many entries `nbtree` leaves in a leaf that grows at the end, with `fillfactor` 90.
    package static let perLeaf = 366

    /// How many entries there are in each leaf, in file order; `nil` is a deleted page, waiting to be used.
    package let leaves: [Int?]
    /// The dead ones that stay there until `VACUUM`.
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
            // The last leaf fills up first. The following ones take the deleted pages and, when
            // there are none, extend the file.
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
        // Plus the metapage and the root; above 407 leaves, two internal nodes under a new root.
        filePages = leaves.count + (leaves.count > IntIndex.capacity ? 4 : 2)
    }

    package var used: Int { leaves.count { $0 != nil } }
    package var free: Int { leaves.count - used }
    package var entries: Int { leaves.reduce(0) { $0 + ($1 ?? 0) } }
}
