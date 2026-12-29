/// Uma ordenação de 24 valores com pouca memória, e as medidas da mesma escolha nas 200 mil linhas de `ped`.
package struct SortRuns: Sendable {
    package enum Memory: CaseIterable, Sendable { case all, some, little, topN }

    /// O que o servidor fez com `ORDER BY valor` neste tamanho de memória, lido do plano e do `trace_sort`.
    package struct Measure: Sendable {
        package let workMem: String
        /// Quantos trechos havia antes de cada passada de junção.
        package let runs: [Int]
        /// Páginas de arquivo temporário gravadas.
        package let written: Int
    }

    package static let values = [14, 5, 21, 9, 2, 18, 24, 11, 7, 16, 1, 20, 12, 23, 4, 8, 19, 13, 3, 22, 10, 6, 17, 15]

    package let memory: Memory
    /// Quantos valores cabem. Na junção, cada trecho aberto ocupa um lugar.
    package let room: Int
    /// O que está em cada trecho, etapa por etapa. A primeira é a tabela na ordem do arquivo.
    package let stages: [[[Int]]]

    package init(_ memory: Memory) {
        self.memory = memory
        room = switch memory { case .all: 24; case .some: 8; case .little, .topN: 3 }
        var stages = [[Self.values]]
        if memory == .topN {
            // Um lugar por linha pedida: a cada trecho lido, ficam as três maiores até ali.
            for read in stride(from: 8, through: Self.values.count, by: 8) { stages.append([Array(Self.values.prefix(read).sorted(by: >).prefix(room))]) }
        } else {
            var runs = Self.pieces(Self.values, room).map { $0.sorted() }
            stages.append(runs)
            while runs.count > 1 {
                runs = Self.pieces(runs, room).map { $0.flatMap { $0 }.sorted() }
                stages.append(runs)
            }
        }
        self.stages = stages
    }

    /// Quantas vezes cada valor foi gravado em disco até a etapa: a última junção já entrega, sem gravar.
    package func writes(through stage: Int) -> Int { memory == .topN || memory == .all ? 0 : min(stage, stages.count - 2) }

    package var measure: Measure {
        switch memory {
        case .all: Measure(workMem: "16MB", runs: [1], written: 0)
        case .some: Measure(workMem: "4MB", runs: [4], written: 836)
        case .little: Measure(workMem: "64kB", runs: [196, 33, 6], written: 2_699)
        case .topN: Measure(workMem: "64kB", runs: [], written: 0)
        }
    }

    private static func pieces<T>(_ list: [T], _ size: Int) -> [[T]] { stride(from: 0, to: list.count, by: size).map { Array(list[$0..<min($0 + size, list.count)]) } }
}
