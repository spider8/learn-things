/// The heap of a small program and the collector's tri-color marking, one object per step.
package struct HeapSketch: Equatable, Sendable {
    package enum Color: Equatable, Sendable {
        /// Not reached yet.
        case white
        /// Reached, with its arrows still to follow.
        case gray
        /// Reached, and its arrows too.
        case black
        case freed
    }

    /// The two roots: a variable on `main`'s stack and a package variable.
    package enum Root: Int, CaseIterable, Sendable { case stack, global }

    /// An arrow the program can erase before the collection.
    package enum Cut: CaseIterable, Sendable {
        /// The package variable becomes `nil`.
        case global
        /// `A` stops pointing to `B`.
        case field
    }

    package struct Step: Equatable, Sendable {
        package let colors: [Color]
        /// The object whose arrows the collector follows in this step.
        package let scanning: Int?
        package let sweeping: Bool
    }

    package static let names = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"]
    /// `E`, `F` and `G` form a circle; `H` and `I`, another, with no root. `J` points to a live
    /// object and isn't alive for that.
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

/// The collector's pace, by the math of the official guide: the heap grows up to a target, and
/// there another collection starts.
package struct PaceSketch: Equatable, Sendable {
    /// In MB. Stacks and globals count toward the math, not toward the heap.
    package static let roots = 2
    /// How much the figure's program allocates from start to finish.
    package static let allocated = 240

    package let live: Int
    package let gogc: Int
    /// The `GOMEMLIMIT`; nil with no limit.
    package let limit: Int?

    package init(live: Int, gogc: Int, limit: Int? = nil) {
        self.live = live
        self.gogc = gogc
        self.limit = limit
    }

    /// The target from `GOGC` alone.
    package var plain: Double { Double(live) + Double(live + Self.roots) * Double(gogc) / 100 }

    /// With a limit, the target comes down until it fits in it, but never below what is live.
    package var target: Double {
        guard let limit else { return plain }
        return min(plain, max(Double(limit - Self.roots), Double(live) * 1.05))
    }

    /// How much is allocated between one collection and the next.
    package var room: Double { target - Double(live) }
    package var collections: Int { Int(Double(Self.allocated) / room) }
    /// What the collector has to mark in total: the live data and the roots, once per collection.
    package var marked: Int { collections * (live + Self.roots) }
}
