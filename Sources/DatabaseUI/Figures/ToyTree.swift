import Foundation

/// Uma árvore de tabela de brinquedo, com 4 linhas por folha e 3 chaves por página interna, que se divide
/// e se junta com as regras dos checkpoints `insert` e `delete`. `ToyTreeTests` a confere com as peças de
/// referência, numa página de 64 bytes em que cabem exatamente essas quantidades.
nonisolated struct ToyTree: Equatable, Sendable {
    struct Page: Equatable, Sendable {
        /// Os rowids das linhas, numa folha; as chaves, numa página interna.
        var keys: [Int] = []
        var children: [Int] = []
        var isLeaf: Bool { children.isEmpty }
    }

    static let rowsPerLeaf = 4
    static let keysPerInterior = 3
    static let root = 2

    var pages: [Int: Page] = [ToyTree.root: Page()]
    var free: [Int] = []
    private(set) var next = 3

    init() {}

    init(pages: [Int: Page]) {
        self.pages = pages
        next = (pages.keys.max() ?? 2) + 1
    }

    var levels: [[Int]] {
        var out = [[Self.root]]
        while let below = out.last?.flatMap({ pages[$0]!.children }), !below.isEmpty { out.append(below) }
        return out
    }

    var leaves: [Int] { levels.last! }
    var rows: [Int] { leaves.flatMap { pages[$0]!.keys } }
    /// A parte das vagas das folhas que tem linha; uma folha que passou do limite conta como cheia.
    var fill: Double { min(Double(rows.count) / Double(leaves.count * Self.rowsPerLeaf), 1) }

    /// Da raiz à folha onde a linha está ou estaria; em cada página interna, qual filho se segue.
    func path(to row: Int) -> [(page: Int, slot: Int)] {
        var out: [(page: Int, slot: Int)] = [], number = Self.root
        while true {
            let page = pages[number]!
            let slot = page.keys.firstIndex { row <= $0 } ?? page.keys.count
            out.append((number, slot))
            if page.isLeaf { return out }
            number = page.children[slot]
        }
    }

    /// Células do mesmo tamanho: a esquerda vai até a que chega à metade, e a última fica à direita.
    static func cut(_ cells: Int) -> Int { min((cells + 1) / 2, cells - 1) }

    mutating func allocate(_ page: Page) -> Int {
        pages[next] = page
        next += 1
        return next - 1
    }

    mutating func release(_ number: Int) {
        pages[number] = nil
        free.append(number)
    }
}

/// Um passo de uma árvore que muda: como ela está e o que acabou de acontecer.
nonisolated struct TreeFrame: Sendable {
    enum Event: Equatable, Sendable {
        case fits([Int])
        case crowded(row: Int, page: Int, left: [Int], right: [Int])
        case rootHalves(left: Int, right: Int)
        case halves(page: Int, new: Int, moved: [Int])
        case copied(key: Int, to: Int, rising: Int?)
        case rose(key: Int, left: Int, right: Int)
        case removed([Int])
        case emptied(page: Int, row: Int)
        case unlinked(page: Int, from: Int, childless: Bool)
        case lent(by: Int, to: Int, up: Int, down: Int, child: Int)
        case joined(page: Int, into: Int, down: Int)
        case shorter(child: Int)
        case end
    }

    let tree: ToyTree
    let event: Event
    var fresh: Set<Int> = []
    /// A página que passou do que cabe, e quantas células ficam à esquerda do corte.
    var crowded: Int?
    var cut: Int?
    /// Páginas novas para as quais o pai ainda não aponta.
    var waiting: Set<Int> = []
    /// Uma linha de folha com a chave dela em cima, pronta para subir.
    var lifting: Int?
    /// Chaves que acabaram de andar, e a linha da folha de onde a cópia saiu.
    var moved: Set<Int> = []
    var copiedFrom: Int?
}

nonisolated extension ToyTree {
    /// Insere a linha e devolve os quadros da divisão, ou nenhum se ela coube.
    /// - likeSQLite: a maior linha de todas não parte a folha cheia; ela abre uma folha nova sozinha.
    mutating func insert(_ row: Int, likeSQLite: Bool = false) -> [TreeFrame] {
        let path = path(to: row)
        let (leaf, slot) = path.last!
        let largest = row > (rows.last ?? 0)
        pages[leaf]!.keys.insert(row, at: slot)
        let cells = pages[leaf]!.keys
        guard cells.count > Self.rowsPerLeaf else { return [] }

        let at = likeSQLite && largest ? Self.rowsPerLeaf : Self.cut(cells.count)
        let left = Array(cells[..<at]), right = Array(cells[at...]), key = left.last!
        var frames = [TreeFrame(tree: self, event: .crowded(row: row, page: leaf, left: left, right: right), fresh: [row], crowded: leaf, cut: at)]

        guard path.count > 1 else {
            let a = allocate(Page(keys: left)), b = allocate(Page(keys: right))
            pages[leaf] = Page(keys: [], children: [a, b])
            frames.append(TreeFrame(tree: self, event: .rootHalves(left: a, right: b), waiting: [a, b], lifting: key))
            pages[leaf]!.keys = [key]
            frames.append(TreeFrame(tree: self, event: .copied(key: key, to: leaf, rising: nil), moved: [key], copiedFrom: key))
            return frames
        }

        pages[leaf]!.keys = left
        let new = allocate(Page(keys: right))
        let (parent, place) = path[path.count - 2]
        pages[parent]!.children.insert(new, at: place + 1)
        frames.append(TreeFrame(tree: self, event: .halves(page: leaf, new: new, moved: right), waiting: [new], lifting: key))
        pages[parent]!.keys.insert(key, at: place)
        let keys = pages[parent]!.keys
        guard keys.count > Self.keysPerInterior else {
            frames.append(TreeFrame(tree: self, event: .copied(key: key, to: parent, rising: nil), moved: [key], copiedFrom: key))
            return frames
        }

        // Só a raiz enche nas figuras, e a chave do corte sobe em vez de ser copiada.
        precondition(parent == Self.root)
        let middle = Self.cut(keys.count), children = pages[parent]!.children
        frames.append(TreeFrame(tree: self, event: .copied(key: key, to: parent, rising: keys[middle]), crowded: parent, cut: middle, moved: [key], copiedFrom: key))
        let a = allocate(Page(keys: Array(keys[..<middle]), children: Array(children[...middle])))
        let b = allocate(Page(keys: Array(keys[(middle + 1)...]), children: Array(children[(middle + 1)...])))
        pages[parent] = Page(keys: [keys[middle]], children: [a, b])
        frames.append(TreeFrame(tree: self, event: .rose(key: keys[middle], left: a, right: b), moved: [keys[middle]]))
        return frames
    }

    /// Remove a linha e devolve os quadros do que se arruma, ou nenhum se a folha ainda tem linhas.
    mutating func remove(_ row: Int) -> [TreeFrame] {
        var path = path(to: row)
        let leaf = path.removeLast().page
        pages[leaf]!.keys.removeAll { $0 == row }
        guard pages[leaf]!.keys.isEmpty, let (parent, slot) = path.popLast() else { return [] }
        var frames = [TreeFrame(tree: self, event: .emptied(page: leaf, row: row))]

        // Sai a célula que apontava para a folha; se ela era o filho da direita, sai a última célula.
        pages[parent]!.children.remove(at: slot)
        pages[parent]!.keys.remove(at: min(slot, pages[parent]!.keys.count - 1))
        release(leaf)
        let childless = pages[parent]!.keys.isEmpty
        frames.append(TreeFrame(tree: self, event: .unlinked(page: leaf, from: parent, childless: childless)))
        guard childless else { return frames }
        guard let (above, place) = path.popLast() else { return frames + [shorten()] }

        let sibling = pages[above]!.children[place > 0 ? place - 1 : 1], separator = place > 0 ? place - 1 : 0
        let down = pages[above]!.keys[separator]
        if pages[sibling]!.keys.count > 1 {
            let up: Int, child: Int
            if place > 0 {
                up = pages[sibling]!.keys.removeLast()
                child = pages[sibling]!.children.removeLast()
                pages[parent]!.children.insert(child, at: 0)
            } else {
                up = pages[sibling]!.keys.removeFirst()
                child = pages[sibling]!.children.removeFirst()
                pages[parent]!.children.append(child)
            }
            pages[parent]!.keys = [down]
            pages[above]!.keys[separator] = up
            return frames + [TreeFrame(tree: self, event: .lent(by: sibling, to: parent, up: up, down: down, child: child), moved: [up, down])]
        }

        let only = pages[parent]!.children[0]
        pages[sibling]!.keys.insert(down, at: place > 0 ? 1 : 0)
        pages[sibling]!.children.insert(only, at: place > 0 ? 2 : 0)
        pages[above]!.keys.remove(at: separator)
        pages[above]!.children.remove(at: place)
        release(parent)
        frames.append(TreeFrame(tree: self, event: .joined(page: parent, into: sibling, down: down), moved: [down]))
        return pages[above]!.keys.isEmpty ? frames + [shorten()] : frames
    }

    /// Uma raiz com um filho só toma o lugar dele, e a árvore perde um nível.
    private mutating func shorten() -> TreeFrame {
        let child = pages[Self.root]!.children[0]
        pages[Self.root] = pages[child]
        release(child)
        return TreeFrame(tree: self, event: .shorter(child: child))
    }
}

/// As histórias das figuras `tree-grows` e `tree-shrinks`.
nonisolated enum TreeStory: String, CaseIterable, Sendable {
    case ordered, likeSQLite, shuffled

    var rows: [Int] { self == .shuffled ? [9, 3, 14, 6, 1, 12, 16, 5, 10, 2, 15, 7, 13, 4, 11, 8] : Array(1...16) }

    /// As linhas que cabem sem dividir entram juntas num quadro só.
    var frames: [TreeFrame] {
        var tree = ToyTree(), out: [TreeFrame] = [], waiting: [Int] = [], before = tree
        func settle() {
            guard !waiting.isEmpty else { return }
            out.append(TreeFrame(tree: before, event: .fits(waiting), fresh: Set(waiting)))
            waiting = []
        }
        for row in rows {
            let split = tree.insert(row, likeSQLite: self == .likeSQLite)
            if split.isEmpty { waiting.append(row) } else { settle(); out += split }
            before = tree
        }
        settle()
        return out + [TreeFrame(tree: tree, event: .end)]
    }

    static let shrinking: [TreeFrame] = {
        var tree = ToyTree()
        for row in 1...14 { _ = tree.insert(row) }
        var out = [TreeFrame(tree: tree, event: .fits([]))]
        for rows in [[13, 14], [10, 11, 12], [1, 2, 4, 5, 7, 8]] {
            var quiet: [Int] = []
            for row in rows {
                let frames = tree.remove(row)
                if frames.isEmpty { quiet.append(row) } else {
                    if !quiet.isEmpty { out.append(TreeFrame(tree: frames[0].tree.restoring(row), event: .removed(quiet))) }
                    quiet = []
                    out += frames
                }
            }
            if !quiet.isEmpty { out.append(TreeFrame(tree: tree, event: .removed(quiet))) }
        }
        return out + [TreeFrame(tree: tree, event: .end)]
    }()

    /// O exemplo do checkpoint `delete`: uma linha por folha, e a do 35 é a última da página do meio que sai.
    static let lending: [TreeFrame] = {
        var tree = ToyTree(pages: [
            2: .init(keys: [30, 40], children: [3, 4, 5]),
            3: .init(keys: [10, 20], children: [6, 7, 8]), 4: .init(keys: [35], children: [9, 10]), 5: .init(keys: [50], children: [11, 12]),
            6: .init(keys: [10]), 7: .init(keys: [20]), 8: .init(keys: [30]), 9: .init(keys: [35]), 10: .init(keys: [40]), 11: .init(keys: [50]), 12: .init(keys: [60]),
        ])
        return [TreeFrame(tree: tree, event: .fits([]))] + tree.remove(35)
    }()
}

private nonisolated extension ToyTree {
    /// A árvore com a última linha de volta na folha que ela esvaziou: o quadro de antes de ela sair.
    func restoring(_ row: Int) -> ToyTree {
        var tree = self
        let leaf = tree.leaves.first { tree.pages[$0]!.keys.isEmpty }!
        tree.pages[leaf]!.keys = [row]
        return tree
    }
}
