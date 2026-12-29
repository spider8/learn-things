/// O heap de um programa pequeno e a marcação do coletor em três cores, um objeto por passo.
package struct HeapSketch: Equatable, Sendable {
    package enum Color: Equatable, Sendable {
        /// Ainda não alcançado.
        case white
        /// Alcançado, com as setas por seguir.
        case gray
        /// Alcançado, e as setas dele também.
        case black
        case freed
    }

    /// As duas raízes: uma variável na pilha da `main` e uma variável do pacote.
    package enum Root: Int, CaseIterable, Sendable { case stack, global }

    /// Uma seta que o programa pode apagar antes da coleta.
    package enum Cut: CaseIterable, Sendable {
        /// A variável do pacote passa a valer `nil`.
        case global
        /// `A` deixa de apontar para `B`.
        case field
    }

    package struct Step: Equatable, Sendable {
        package let colors: [Color]
        /// O objeto cujas setas o coletor segue neste passo.
        package let scanning: Int?
        package let sweeping: Bool
    }

    package static let names = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"]
    /// `E`, `F` e `G` formam um círculo; `H` e `I`, outro, sem raiz. `J` aponta para um objeto vivo e nem
    /// por isso está vivo.
    static let edges = [(0, 1), (0, 3), (1, 2), (3, 2), (4, 5), (5, 6), (6, 4), (7, 8), (8, 7), (9, 2)]

    package let cuts: Set<Cut>

    package init(cuts: Set<Cut>) { self.cuts = cuts }

    package var roots: [(root: Root, target: Int)] {
        [(.stack, 0)] + (cuts.contains(.global) ? [] : [(.global, 4)])
    }

    package var edges: [(from: Int, to: Int)] {
        Self.edges.filter { !(cuts.contains(.field) && $0.0 == 0 && $0.1 == 1) }.map { (from: $0.0, to: $0.1) }
    }

    package var steps: [Step] {
        var colors = Array(repeating: Color.white, count: Self.names.count)
        var steps = [Step(colors: colors, scanning: nil, sweeping: false)]
        var queue = roots.map(\.target)
        for target in queue { colors[target] = .gray }
        steps.append(Step(colors: colors, scanning: nil, sweeping: false))
        while !queue.isEmpty {
            let object = queue.removeFirst()
            for edge in edges where edge.from == object && colors[edge.to] == .white {
                colors[edge.to] = .gray
                queue.append(edge.to)
            }
            colors[object] = .black
            steps.append(Step(colors: colors, scanning: object, sweeping: false))
        }
        steps.append(Step(colors: colors.map { $0 == .white ? .freed : $0 }, scanning: nil, sweeping: true))
        return steps
    }

    package var garbage: [Int] { steps.last!.colors.indices.filter { steps.last!.colors[$0] == .freed } }
}

/// O ritmo do coletor, pela conta do guia oficial: o heap cresce até um alvo, e ali começa outra coleta.
package struct PaceSketch: Equatable, Sendable {
    /// Em MB. As pilhas e as globais entram na conta, e não no heap.
    package static let roots = 2
    /// Quanto o programa da figura aloca do começo ao fim.
    package static let allocated = 240

    package let live: Int
    package let gogc: Int
    /// O `GOMEMLIMIT`; nulo sem limite.
    package let limit: Int?

    package init(live: Int, gogc: Int, limit: Int? = nil) {
        self.live = live
        self.gogc = gogc
        self.limit = limit
    }

    /// O alvo só do `GOGC`.
    package var plain: Double { Double(live) + Double(live + Self.roots) * Double(gogc) / 100 }

    /// Com um limite, o alvo desce até caber nele, mas nunca abaixo do que está vivo.
    package var target: Double {
        guard let limit else { return plain }
        return min(plain, max(Double(limit - Self.roots), Double(live) * 1.05))
    }

    /// Quanto se aloca entre uma coleta e a seguinte.
    package var room: Double { target - Double(live) }
    package var collections: Int { Int(Double(Self.allocated) / room) }
    /// O que o coletor tem de marcar no total: o vivo e as raízes, uma vez por coleta.
    package var marked: Int { collections * (live + Self.roots) }
}
