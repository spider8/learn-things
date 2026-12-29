/// O bit all-visible de cada página de uma tabela, e quantas entradas do índice um index-only scan precisa conferir
/// no heap. `VisibilityMapTests` repete as mesmas atualizações no servidor.
public struct VisibilityMap: Equatable, Sendable {
    public private(set) var allVisible: [Bool]
    /// Entradas do índice que levam a cada página, sem contar as mortas que uma leitura já descartou.
    public private(set) var entries: [Int]
    /// Quantas versões ainda cabem em cada página, e as mortas que o próximo `VACUUM` tira.
    private var room: [Int]
    private var dead: [Int]
    /// Entradas mortas que a próxima leitura ainda encontra.
    private var fresh: [Int]

    /// - rows: quantas linhas cada página tem; a última pode não estar cheia.
    public init(rows: [Int], capacity: Int) {
        allVisible = rows.map { _ in true }
        entries = rows
        room = rows.map { capacity - $0 }
        dead = rows.map { _ in 0 }
        fresh = dead
    }

    /// `mapa`, do capítulo 19: 2.000 linhas de dois `int`, 226 por página.
    public static let mapa = VisibilityMap(rows: Array(repeating: 226, count: 8) + [192], capacity: 226)

    /// O `Heap Fetches` de uma leitura agora: só dispensa o heap quem aponta para uma página all-visible.
    public var heapFetches: Int { allVisible.indices.filter { !allVisible[$0] }.reduce(0) { $0 + entries[$1] + fresh[$1] } }

    /// A leitura marca as entradas mortas que encontrou, e a seguinte não passa mais por elas.
    public mutating func read() { fresh = fresh.map { _ in 0 } }

    /// Muda uma linha da página, numa coluna sem índice. A versão nova fica na mesma página se couber (HOT) e, se
    /// não, vai para a última, com uma entrada nova no índice. O bit cai mesmo se a transação for desfeita.
    /// Devolve a página onde a versão nova ficou.
    @discardableResult public mutating func update(page: Int, undone: Bool) -> Int {
        let target = room[page] > 0 ? page : room.count - 1
        allVisible[page] = false
        allVisible[target] = false
        room[target] -= 1
        dead[undone ? target : page] += 1
        guard target != page else { return target }
        fresh[undone ? target : page] += 1
        if !undone {
            entries[page] -= 1
            entries[target] += 1
        }
        return target
    }

    public mutating func vacuum() {
        for i in room.indices {
            room[i] += dead[i]
            dead[i] = 0
            fresh[i] = 0
            allVisible[i] = true
        }
    }
}
