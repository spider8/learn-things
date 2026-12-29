/// Duas goroutines com um `total++` cada, aberto nos três passos dele. O aluno escolhe quem anda.
package struct IncrementSketch: Equatable, Sendable {
    package enum Stage: Int, CaseIterable, Sendable { case read, add, write, done }

    package static let start = 41
    package let locked: Bool
    package private(set) var total = start
    package private(set) var stages = [Stage.read, .read]
    /// O valor que cada uma leva na mão; nulo antes de ler e depois de gravar.
    package private(set) var hands: [Int?] = [nil, nil]
    package private(set) var order: [Int] = []

    package init(locked: Bool) { self.locked = locked }

    package var isOver: Bool { stages.allSatisfy { $0 == .done } }

    /// Com a trava, quem ainda não leu espera a outra gravar.
    package func waits(_ side: Int) -> Bool {
        locked && stages[side] == .read && [.add, .write].contains(stages[1 - side])
    }

    package func canMove(_ side: Int) -> Bool { stages[side] != .done && !waits(side) }

    /// A outra gravou depois da leitura desta: o valor na mão não é mais o da memória.
    package func isStale(_ side: Int) -> Bool {
        guard hands[side] != nil else { return false }
        return stages[1 - side] == .done && order.lastIndex(of: 1 - side)! > order.firstIndex(of: side)!
    }

    package mutating func move(_ side: Int) {
        guard canMove(side) else { return }
        switch stages[side] {
        case .read: hands[side] = total; stages[side] = .add
        case .add: hands[side]! += 1; stages[side] = .write
        case .write: total = hands[side]!; hands[side] = nil; stages[side] = .done
        case .done: break
        }
        order.append(side)
    }

    /// Todas as ordens possíveis, e o total em que cada uma dá.
    package static func outcomes(locked: Bool) -> [[Int]: Int] {
        var all: [[Int]: Int] = [:]
        func walk(_ sketch: IncrementSketch) {
            if sketch.isOver { all[sketch.order] = sketch.total; return }
            for side in 0...1 where sketch.canMove(side) {
                var next = sketch
                next.move(side)
                walk(next)
            }
        }
        walk(IncrementSketch(locked: locked))
        return all
    }
}

/// Um trecho na linha do tempo de uma goroutine: esperando ou dentro.
package struct TimeSpan: Equatable, Sendable {
    package let start: Int
    package let end: Int
    package let waiting: Bool
}

/// Cinco goroutines que chegam a uma trava, uma a cada unidade de tempo, e o que cada uma espera.
package struct LockQueueSketch: Equatable, Sendable {
    package enum Lock: CaseIterable, Sendable { case mutex, readWrite }

    /// As que só leem; a terceira escreve.
    package static let writer = 2
    package static let count = 5

    /// O que a legenda conta: ninguém se encontrou, uma por vez, ou leitoras juntas até a escritora chegar.
    package enum Story: Sendable { case nobodyMeets, oneAtATime, readersTogether }

    package let rows: [[TimeSpan]]
    package let end: Int
    package let waited: Int
    package let story: Story

    /// - inside: quanto cada uma fica com a trava.
    package init(_ lock: Lock, inside: Int) {
        var rows: [[TimeSpan]] = []
        // Quando a última leva de leitores sai, e quando o último escritor sai.
        var readersEnd = 0, writerEnd = 0
        for arrival in 0..<Self.count {
            let writes = lock == .mutex || arrival == Self.writer
            // O escritor espera todos; o leitor, só o escritor que chegou antes dele, mesmo que ele ainda
            // esteja na fila.
            let start = writes ? max(arrival, readersEnd, writerEnd) : max(arrival, writerEnd)
            let end = start + inside
            if writes { writerEnd = end } else { readersEnd = max(readersEnd, end) }
            rows.append((start > arrival ? [TimeSpan(start: arrival, end: start, waiting: true)] : []) + [TimeSpan(start: start, end: end, waiting: false)])
        }
        self.rows = rows
        end = max(readersEnd, writerEnd)
        waited = rows.joined().filter(\.waiting).reduce(0) { $0 + $1.end - $1.start }
        story = waited == 0 ? .nobodyMeets : lock == .mutex ? .oneAtATime : .readersTogether
    }
}

/// Tarefas numa fila e trabalhadores que pegam a próxima assim que acabam a de antes.
package struct WorkerSketch: Equatable, Sendable {
    package struct Job: Equatable, Sendable {
        package let task: Int
        package let start: Int
        package let end: Int
    }

    /// Seis tarefas parecidas, em dezenas de milissegundos.
    package static let similar = [4, 2, 3, 1, 2, 4]
    /// As mesmas 160 ms de trabalho, quase todas numa tarefa só.
    package static let lopsided = [1, 1, 1, 1, 1, 11]

    /// Uma linha por trabalhador.
    package let rows: [[Job]]
    package var end: Int { rows.compactMap { $0.last?.end }.max() ?? 0 }

    package init(workers: Int, durations: [Int] = similar) {
        var rows = Array(repeating: [Job](), count: workers)
        for (task, duration) in durations.enumerated() {
            let free = rows.indices.min { (rows[$0].last?.end ?? 0, $0) < (rows[$1].last?.end ?? 0, $1) }!
            let start = rows[free].last?.end ?? 0
            rows[free].append(Job(task: task, start: start, end: start + duration))
        }
        self.rows = rows
    }
}
