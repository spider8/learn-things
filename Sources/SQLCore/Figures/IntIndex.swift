/// Um índice B-tree sobre um `int` sem repetição, dividido como o `nbtree` divide: quantas chaves cabem numa
/// folha, onde ela se parte e que número de bloco nasce. Guarda as folhas e o pai delas, o que basta até
/// uns 400 × 366 inteiros.
package struct IntIndex: Equatable, Sendable {
    package struct Leaf: Equatable, Sendable, Identifiable {
        /// O número do bloco.
        package let id: Int
        package fileprivate(set) var keys: [Int]
        /// A *high key*: a primeira chave que já mora na vizinha. A folha mais à direita não tem.
        package fileprivate(set) var high: Int?
        /// O que ocupa lugar na página: as chaves e a *high key*.
        package var items: Int { keys.count + (high == nil ? 0 : 1) }
    }

    /// 8.192 bytes menos os cabeçalhos dão 8.152; cada entrada gasta 16 e mais 4 do ponteiro dela.
    package static let capacity = 407

    package private(set) var leaves = [Leaf(id: 1, keys: [])]
    /// O bloco do pai. Com uma folha só não há pai: ela é a raiz.
    package private(set) var root: Int?
    /// A folha que nasceu na última divisão.
    package private(set) var newest: Int?

    package init() {}

    package init(_ keys: some Sequence<Int>) { for key in keys { insert(key) } }

    package var levels: Int { root == nil ? 1 : 2 }
    package var count: Int { leaves.reduce(0) { $0 + $1.keys.count } }
    /// Quanto das folhas está ocupado, de 0 a 1.
    package var fill: Double { Double(leaves.reduce(0) { $0 + $1.items }) / Double(leaves.count * Self.capacity) }

    package mutating func insert(_ key: Int) {
        let at = leaves.firstIndex { $0.high.map { key < $0 } ?? true }!
        var keys = leaves[at].keys
        keys.insert(key, at: keys.partition { $0 >= key })
        guard keys.count + (leaves[at].high == nil ? 0 : 1) > Self.capacity else {
            leaves[at].keys = keys
            return
        }
        // Na raiz que é folha, a vizinha recebe o bloco seguinte, e o pai, o que vem depois dela.
        let block = (leaves.map(\.id) + [root ?? 0]).max()! + 1
        if root == nil { root = block + 1 }
        let cut = Self.cut(keys.count, rightmost: leaves[at].high == nil)
        let right = Leaf(id: block, keys: Array(keys[cut...]), high: leaves[at].high)
        leaves[at].keys = Array(keys[..<cut])
        leaves[at].high = keys[cut]
        leaves.insert(right, at: at + 1)
        newest = block
    }

    /// Quantas chaves ficam à esquerda. A folha mais à direita se enche até 90% (o `fillfactor`); as outras
    /// se partem onde as duas metades sobram com o espaço mais parecido.
    package static func cut(_ count: Int, rightmost: Bool) -> Int {
        let page = 8152.0, entry = 20.0
        func imbalance(_ left: Int) -> Double {
            // A esquerda guarda também a high key nova, com 8 bytes de folga para o endereço da linha.
            let leftFree = page - entry * Double(left + 1) - 8
            let rightFree = page - entry * Double(count - left) - (rightmost ? 0 : entry)
            guard leftFree >= 0, rightFree >= 0 else { return .infinity }
            return abs(rightmost ? 0.9 * leftFree - 0.1 * rightFree : leftFree - rightFree)
        }
        return (1..<count).min { imbalance($0) < imbalance($1) }!
    }
}

private extension Array where Element == Int {
    /// A posição da primeira chave que atende, com o array em ordem.
    func partition(_ past: (Int) -> Bool) -> Int {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if past(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}

/// O primeiro split da tabela `sp` do capítulo: 2.000 chaves pares, e depois os ímpares a partir do 3.
package struct SplitStory: Sendable {
    package let before: IntIndex
    package let full: IntIndex
    package let after: IntIndex
    /// A chave que não coube.
    package let extra: Int
    /// A primeira chave que muda de folha: vira a *high key* da esquerda e a separadora no pai.
    package let separator: Int

    package init() {
        before = IntIndex(stride(from: 2, through: 4000, by: 2))
        var index = before, key = 3
        while index.leaves[0].items < IntIndex.capacity { index.insert(key); key += 2 }
        (full, extra) = (index, key)
        index.insert(key)
        after = index
        separator = index.leaves[0].high!
    }
}

/// O mesmo conjunto de chaves chegando em duas ordens.
package struct IndexGrowth: Sendable {
    package enum Order: CaseIterable, Sendable { case ascending, shuffled }

    package struct Moment: Sendable {
        package let count: Int
        package let index: IntIndex
        /// A folha que nasceu na última divisão, da esquerda para a direita.
        package let newest: Int?
    }

    package static let stops = [100, 300, 407, 408, 500, 774, 1000, 1500, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000]
    package static let ascending = IndexGrowth(.ascending)
    package static let shuffled = IndexGrowth(.shuffled)

    package let moments: [Moment]

    private init(_ order: Order) {
        var index = IntIndex(), arrived = 0
        moments = Self.stops.map { stop in
            // Cada parada é uma tabela enchida do zero: a ordem embaralhada depende de quantas chaves são.
            if order == .shuffled { (index, arrived) = (IntIndex(), 0) }
            let keys = order == .ascending ? Array(arrived + 1...stop) : (1...stop).sorted { PostgresHash.int4($0) < PostgresHash.int4($1) }
            for key in keys { index.insert(key) }
            arrived = stop
            let newest = index.newest
            return Moment(count: stop, index: index, newest: index.leaves.firstIndex { $0.id == newest })
        }
    }
}
