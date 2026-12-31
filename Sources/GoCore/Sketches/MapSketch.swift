import LearnCore

/// A map like Go's since version 1.24: groups of eight slots, a seven-bit tag per slot, and the
/// table that doubles when it goes past 7/8 occupancy (`internal/runtime/maps`). The hash function
/// is a toy and fixed, so the figure always comes out the same; Go's uses a random seed per map.
package struct MapSketch: Equatable, Sendable {
    package struct Slot: Equatable, Sendable {
        package let key: String
        package let value: Int
        package let tag: UInt8
    }

    package struct Place: Equatable, Sendable {
        package let group: Int
        package let slot: Int

        package init(group: Int, slot: Int) {
            self.group = group
            self.slot = slot
        }
    }

    /// The path of a lookup, step by step.
    package struct Search: Equatable, Sendable {
        package let hash: UInt64
        package let group: Int
        /// The group's slots whose tag is equal.
        package let matches: [Int]
        /// The key's slot; nil when it doesn't exist.
        package let found: Int?
        package let value: Int
    }

    package static let slotsPerGroup = 8

    package let seed: UInt64
    package private(set) var groups: [[Slot?]] = [Array(repeating: nil, count: slotsPerGroup)]
    package private(set) var count = 0

    package init(seed: UInt64) { self.seed = seed }

    /// How many pairs fit before growing. A single group fills to the end; the table stops at 7/8.
    package var limit: Int { groups.count == 1 ? Self.slotsPerGroup : groups.count * 7 }

    package func hash(_ key: String) -> UInt64 {
        var hash = seed
        for byte in key.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01B3 }
        hash ^= hash >> 32
        hash = hash &* 0xD6E8_FEB8_6659_FD93
        return hash ^ (hash >> 32)
    }

    /// The top 57 bits: the group comes from them.
    package static func high(_ hash: UInt64) -> UInt64 { hash >> 7 }
    /// The bottom 7: the tag.
    package static func tag(_ hash: UInt64) -> UInt8 { UInt8(hash & 0x7F) }

    package mutating func insert(_ key: String, _ value: Int) {
        if count == limit {
            let old = groups.joined().compactMap { $0 }
            groups = Array(repeating: Array(repeating: nil, count: Self.slotsPerGroup), count: groups.count * 2)
            old.forEach { put($0) }
        }
        put(Slot(key: key, value: value, tag: Self.tag(hash(key))))
        count += 1
    }

    package func search(_ key: String) -> Search {
        let hash = hash(key), tag = Self.tag(hash)
        var search = Search(hash: hash, group: 0, matches: [], found: nil, value: 0)
        for group in probe(hash) {
            let matches = groups[group].indices.filter { groups[group][$0]?.tag == tag }
            let found = matches.first { groups[group][$0]?.key == key }
            search = Search(hash: hash, group: group, matches: matches, found: found, value: found.flatMap { groups[group][$0]?.value } ?? 0)
            // An empty slot in the group ends the lookup: the key would be there.
            if found != nil || groups[group].contains(nil) { break }
        }
        return search
    }

    package func place(of key: String) -> Place? {
        let search = search(key)
        return search.found.map { Place(group: search.group, slot: $0) }
    }

    private mutating func put(_ slot: Slot) {
        for group in probe(hash(slot.key)) {
            if let free = groups[group].firstIndex(of: nil) {
                groups[group][free] = slot
                return
            }
        }
    }

    /// The groups in the order Go searches: the one the hash picks, then the others.
    private func probe(_ hash: UInt64) -> [Int] {
        var order: [Int] = [], offset = Int(Self.high(hash) % UInt64(groups.count))
        for step in 1...groups.count {
            order.append(offset)
            offset = (offset + step) % groups.count
        }
        return order
    }

    // MARK: The figures' stock

    /// The products in the order they go in, with the quantity of each one.
    package static func stock(_ language: AppLanguage) -> [(key: String, value: Int)] {
        let names = language.t("coffee bread milk cake juice egg rice beans salt oil garlic corn flour cheese honey sugar",
                               "café pão leite bolo suco ovo arroz feijão sal óleo alho milho fubá queijo mel açúcar").split(separator: " ")
        let amounts = [3, 10, 6, 1, 4, 12, 8, 5, 2, 7, 9, 11, 13, 18, 15, 16]
        return zip(names, amounts).map { (String($0), $1) }
    }

    /// The keys of the lookup figure: three that exist and two that don't. The first of the missing
    /// ones has the tag of a key in the same group.
    package static func asked(_ language: AppLanguage) -> [String] {
        language == .pt ? ["café", "leite", "queijo", "chá", "coco"] : ["coffee", "milk", "cheese", "tea", "cocoa"]
    }

    package static func seed(_ language: AppLanguage) -> UInt64 { language == .pt ? 17_559 : 10_269 }
}
