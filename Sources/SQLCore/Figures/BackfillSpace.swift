/// O arquivo de uma tabela de 1 milhão de linhas enquanto uma coluna nova é preenchida. Os tamanhos de partida e o da
/// versão nova foram medidos; o resto é conta, e o teste a compara com o servidor.
package struct BackfillSpace: Sendable {
    package enum Way: CaseIterable, Sendable { case once, batches, vacuumed }

    package struct Moment: Sendable, Equatable {
        /// Páginas com a versão antiga ainda válida, com linhas mortas, livres e com a versão nova.
        package var old: Double, dead = 0.0, free = 0.0, new = 0.0
        package var batch = 0
        package var vacuum = false
        /// A transação ainda não terminou, e as versões antigas não podem sair.
        package var open = false
        package var pages: Double { old + dead + free + new }
    }

    package static let before = 8_333.0, written = 10_299.0, batches = 20, rows = 1_000_000

    package let way: Way
    package let moments: [Moment]

    package init(_ way: Way, before: Double = before, written: Double = written, batches: Int = batches) {
        self.way = way
        var now = Moment(old: before), all = [now]
        func write(_ share: Double) {
            let need = written * share
            now.free = max(0, now.free - need)
            now.new += need
            now.old -= before * share
            now.dead += before * share
            now.vacuum = false
        }
        func clean() {
            now.free += now.dead
            now.dead = 0
            now.vacuum = true
            all.append(now)
        }
        if way == .once {
            write(1)
            now.open = true
            all.append(now)
            now.open = false
            all.append(now)
            clean()
        } else {
            for batch in 1...batches {
                write(1 / Double(batches))
                now.batch = batch
                all.append(now)
                if way == .vacuumed { clean() }
            }
            if way == .batches { clean() }
        }
        moments = all
    }

    /// Os momentos que a figura mostra: os primeiros lotes de perto, e o fim.
    package var shown: [Int] {
        switch way {
        case .once: Array(moments.indices)
        case .batches: [0, 1, 2, 10, 20, 21]
        case .vacuumed: [0, 1, 2, 3, 4, 20, 40]
        }
    }
    /// As linhas que ficam travadas de uma vez.
    package var locked: Int { way == .once ? Self.rows : Self.rows / Self.batches }
}
