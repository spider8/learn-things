import Foundation

// O que as figuras da parte 1 mostram: a conta do UTF-8, o que cada estrutura toca e copia, a busca nas
// linhas e as árvores. Os testes conferem cada uma nas peças de referência.

/// O número de um caractere cortado nos bytes do UTF-8.
public struct Utf8Sketch: Sendable {
    public struct Byte: Equatable, Sendable {
        /// Os bits fixos, que dizem o papel do byte, e os que vêm do número.
        public let prefix: String
        public let payload: String
        public var value: UInt8 { UInt8(prefix + payload, radix: 2)! }
    }

    public let scalar: Unicode.Scalar
    public let bytes: [Byte]

    public init(_ scalar: Unicode.Scalar) {
        self.scalar = scalar
        let number = scalar.value
        let prefix = number < 0x80 ? "0" : number < 0x800 ? "110" : number < 0x10000 ? "1110" : "11110"
        let count = max(prefix.count - 1, 1), first = 8 - prefix.count
        let bits = String(number, radix: 2)
        let places = Array(String(repeating: "0", count: first + 6 * (count - 1) - bits.count) + bits)
        bytes = [Byte(prefix: prefix, payload: String(places[..<first]))] + (1..<count).map { i in
            Byte(prefix: "10", payload: String(places[(first + 6 * (i - 1))..<(first + 6 * i)]))
        }
    }

    /// Os bits do número, com os zeros à esquerda que completam o primeiro byte.
    public var bits: String { bytes.map(\.payload).joined() }
    public var name: String { "U+" + String(repeating: "0", count: max(4 - String(scalar.value, radix: 16).count, 0)) + String(scalar.value, radix: 16, uppercase: true) }
}

/// Um caractere da tela contado em bytes, em unidades do UTF-16, em code points e em grafemas.
public struct CharacterCounts: Sendable {
    public let text: String
    public let points: [Unicode.Scalar]
    public let units: [UInt16]

    public init(_ text: String) {
        self.text = text
        points = Array(text.unicodeScalars)
        units = Array(text.utf16)
    }

    public var bytes: Int { text.utf8.count }
    public var graphemes: Int { text.count }

    /// De que code point é cada unidade do UTF-16.
    public var owners: [Int] { points.enumerated().flatMap { Array(repeating: $0.offset, count: UTF16.width($0.element)) } }

    /// O que sobra depois de um `x` com o cursor na unidade `column`: meio par aparece como `�`.
    public func afterDeleting(_ column: Int) -> String {
        var left = units
        left.remove(at: column)
        return String(decoding: left, as: UTF16.self)
    }
}

/// Um array que recebe uma letra por vez e cresce quando enche: em dobro, ou mais 16 casas.
public struct GrowthSketch: Equatable, Sendable {
    public static let start = 16
    public private(set) var capacity = Self.start
    public private(set) var grows = 0
    /// Quantos caracteres mudaram de array até aqui, somando todas as cópias.
    public private(set) var copied = 0

    public init(letters: Int, doubling: Bool) {
        while letters > capacity {
            copied += capacity
            grows += 1
            capacity += doubling ? capacity : Self.start
        }
    }
}

/// Quantas casas da memória cada estrutura lê para achar o lugar e quantas escreve para mudar o texto.
public struct CostSketch: Equatable, Sendable {
    public enum Structure: CaseIterable, Sendable { case string, lines, gap, pieces, index }
    public enum Action: CaseIterable, Sendable { case letter, enter, travel, everywhere }

    public static let lineLength = 40
    /// Um texto já editado: em quantos pedaços a piece table o tem.
    public static let pieces = 1000
    /// Em `everywhere`, uma letra nova a cada tantas, do começo ao fim, num arquivo recém-aberto.
    public static let spacing = 100

    public let find: Double
    public let change: Double

    public init(_ structure: Structure, _ action: Action, characters: Int) {
        let n = Double(characters), lines = n / Double(Self.lineLength), line = Double(Self.lineLength)
        let edits = n / Double(Self.spacing), halvings = log2(lines).rounded(.up)
        (find, change) = switch (structure, action) {
        case (.string, .everywhere): (0, n * edits)
        case (.string, _): (0, n)
        case (.lines, .letter): (lines / 2, line)
        case (.lines, .enter): (lines / 2, line + lines / 2)
        case (.lines, .travel): (lines, line)
        case (.lines, .everywhere): (edits * lines / 2, edits * line)
        case (.gap, .letter), (.gap, .enter): (0, 1)
        case (.gap, _): (0, n)
        case (.pieces, .letter), (.pieces, .enter): (Double(Self.pieces) / 2, 1)
        case (.pieces, .travel): (Double(Self.pieces), 1)
        case (.pieces, .everywhere): (edits * edits, 3 * edits)
        case (.index, .letter), (.index, .enter): (halvings, lines / 2)
        case (.index, .travel): (halvings, 0)
        case (.index, .everywhere): (edits * halvings, edits * lines / 2)
        }
    }
}

/// A busca do `rowOf` num índice de 16 linhas, comparação por comparação.
public struct RowSearchSketch: Sendable {
    public struct Turn: Equatable, Sendable {
        public let lo: Int
        public let mid: Int
        public let hi: Int
        /// Se a linha do meio começa na posição ou antes dela.
        public let fits: Bool
    }

    public static let starts = [0, 12, 20, 21, 35, 48, 60, 61, 80, 95, 110, 128, 140, 155, 170, 190]

    public let position: Int
    public let turns: [Turn]
    /// A linha achada, ou nulo quando a busca não sai mais do lugar.
    public let row: Int?

    /// - roundsUp: o meio de duas linhas vizinhas é a de baixo. Sem isso, `lo` pode ficar parado para sempre.
    public init(_ position: Int, roundsUp: Bool = true) {
        self.position = position
        var lo = 0, hi = Self.starts.count - 1, turns: [Turn] = []
        while lo < hi {
            let mid = (lo + hi + (roundsUp ? 1 : 0)) / 2
            let turn = Turn(lo: lo, mid: mid, hi: hi, fits: Self.starts[mid] <= position)
            if turns.last == turn { break }
            turns.append(turn)
            if turn.fits { lo = mid } else { hi = mid - 1 }
        }
        self.turns = turns
        row = lo == hi ? lo : nil
    }
}

/// Pedaços de texto guardados numa árvore em que cada nó sabe o que há à esquerda dele.
public struct PieceTreeSketch: Sendable {
    public struct Piece: Equatable, Sendable {
        public let name: String
        public var letters: Int
        /// Onde estão as quebras de linha dentro do pedaço.
        public let breaks: [Int]
        public let left: Int?
        public let right: Int?
        public let depth: Int
    }

    public enum Step: Equatable, Sendable { case left, inside, right }

    /// Um nó visitado: quanto se procura ao chegar nele, e para onde ele manda.
    public struct Visit: Equatable, Sendable {
        public let piece: Int
        public let looking: Int
        public let step: Step
    }

    public struct Sum: Equatable, Sendable {
        public var letters = 0
        public var breaks = 0
    }

    /// Na ordem do texto.
    public private(set) var pieces = [
        Piece(name: "A", letters: 12, breaks: [7], left: nil, right: nil, depth: 2),
        Piece(name: "B", letters: 5, breaks: [], left: 0, right: 2, depth: 1),
        Piece(name: "C", letters: 20, breaks: [4, 15], left: nil, right: nil, depth: 2),
        Piece(name: "D", letters: 3, breaks: [1], left: 1, right: 5, depth: 0),
        Piece(name: "E", letters: 9, breaks: [], left: nil, right: nil, depth: 2),
        Piece(name: "F", letters: 8, breaks: [5], left: 4, right: 6, depth: 1),
        Piece(name: "G", letters: 14, breaks: [9], left: nil, right: nil, depth: 2),
    ]
    public static let root = 3

    public init() {}

    public var total: Sum { sum(Self.root) }

    private func sum(_ node: Int?) -> Sum {
        guard let node else { return Sum() }
        let a = sum(pieces[node].left), b = sum(pieces[node].right)
        return Sum(letters: a.letters + pieces[node].letters + b.letters, breaks: a.breaks + pieces[node].breaks.count + b.breaks)
    }

    /// O número que cada nó guarda: letras e quebras de toda a subárvore da esquerda.
    public func leftOf(_ node: Int) -> Sum { sum(pieces[node].left) }

    /// Onde o pedaço começa no texto.
    public func start(_ node: Int) -> Int { pieces[..<node].reduce(0) { $0 + $1.letters } }

    /// A descida até o pedaço que tem a posição.
    public func path(toPosition position: Int) -> [Visit] {
        descend(position) { leftOf($0).letters } own: { pieces[$0].letters } goesLeft: { $0 < $1 } fits: { $0 < $1 }
    }

    /// A descida até o pedaço que tem a quebra de número `line`, a que começa a linha `line`.
    public func path(toLine line: Int) -> [Visit] {
        descend(line) { leftOf($0).breaks } own: { pieces[$0].breaks.count } goesLeft: { $0 <= $1 } fits: { $0 <= $1 }
    }

    private func descend(_ target: Int, left: (Int) -> Int, own: (Int) -> Int, goesLeft: (Int, Int) -> Bool, fits: (Int, Int) -> Bool) -> [Visit] {
        var visits: [Visit] = [], node: Int? = Self.root, looking = target
        while let here = node {
            let before = left(here), upTo = before + own(here)
            let step: Step = goesLeft(looking, before) ? .left : fits(looking, upTo) ? .inside : .right
            visits.append(Visit(piece: here, looking: looking, step: step))
            switch step {
            case .left: node = pieces[here].left
            case .inside: node = nil
            case .right:
                looking -= upTo
                node = pieces[here].right
            }
        }
        return visits
    }

    /// Do pedaço até a raiz.
    public func ancestors(_ piece: Int) -> [Int] {
        var path = [piece]
        while let parent = pieces.firstIndex(where: { $0.left == path.last || $0.right == path.last }) { path.append(parent) }
        return path
    }

    public mutating func add(_ letters: Int, to piece: Int) { pieces[piece].letters += letters }
}

/// Uma árvore de pedaços que só cresce no fim, com ou sem os giros que a deixam baixa.
public struct TreeGrowthSketch: Sendable {
    public struct Node: Equatable, Sendable {
        public var left: Int?
        public var right: Int?
        /// Letras na subárvore da esquerda.
        public var before = 0
    }

    public enum Event: Equatable, Sendable {
        case start
        case added(Int)
        /// `up` toma o lugar de `down`, que desce para a esquerda dele.
        case turned(up: Int, down: Int)
    }

    public struct Frame: Sendable {
        public let nodes: [Node]
        public let root: Int
        public let event: Event

        public func depths() -> [Int] {
            var out = Array(repeating: 0, count: nodes.count)
            func walk(_ node: Int?, _ depth: Int) {
                guard let node else { return }
                out[node] = depth
                walk(nodes[node].left, depth + 1)
                walk(nodes[node].right, depth + 1)
            }
            walk(root, 0)
            return out
        }

        public var height: Int { (depths().max() ?? 0) + 1 }
    }

    /// Todos os pedaços da figura têm o mesmo tamanho.
    public static let letters = 10
    public static let count = 7

    public let frames: [Frame]

    /// - turning: gira quando um lado fica dois níveis mais fundo que o outro.
    public init(turning: Bool) {
        var nodes = [Node()], root = 0, frames = [Frame(nodes: nodes, root: 0, event: .start)]
        func height(_ node: Int?) -> Int { node.map { 1 + max(height(nodes[$0].left), height(nodes[$0].right)) } ?? 0 }
        for new in 1..<Self.count {
            var spine = [root]
            while let next = nodes[spine.last!].right { spine.append(next) }
            nodes.append(Node())
            nodes[spine.last!].right = new
            frames.append(Frame(nodes: nodes, root: root, event: .added(new)))
            guard turning, let at = spine.lastIndex(where: { height(nodes[$0].right) - height(nodes[$0].left) > 1 }) else { continue }
            let down = spine[at], up = nodes[down].right!
            nodes[down].right = nodes[up].left
            nodes[up].left = down
            // O giro só muda uma soma: `up` ganha à esquerda o `down` e tudo o que ele já tinha.
            nodes[up].before += nodes[down].before + Self.letters
            if at == 0 { root = up } else { nodes[spine[at - 1]].right = up }
            frames.append(Frame(nodes: nodes, root: root, event: .turned(up: up, down: down)))
        }
        self.frames = frames
    }
}

/// Uma rope de quatro folhas e a versão que nasce de trocar uma delas, com o resto dividido entre as duas.
public struct RopeSketch: Sendable {
    public enum Part: Equatable, Sendable {
        case leaf(String)
        /// `weight` é quanto texto há à esquerda.
        case branch(left: Int, right: Int, weight: Int)
    }

    public static let words = ["um ", "dois ", "tres ", "quatro"]
    public static let inserted = "e meio "

    /// 0 a 3 são as folhas, 4 e 5 os nós do meio, 6 a raiz; 7, 8 e 9, a folha, o nó e a raiz que nascem.
    public let parts: [Part]
    public let changed: Int
    public static let before = 6, after = 9

    public init(changing leaf: Int) {
        let words = Self.words, old = words[leaf]
        let new = old + (old.hasSuffix(" ") ? Self.inserted : " " + Self.inserted.dropLast())
        changed = leaf
        let isLeft = leaf < 2, other = leaf ^ 1
        let pair = leaf < other ? (7, other) : (other, 7)
        let first = pair.0 == 7 ? new : words[pair.0]
        let half = isLeft ? new.count + words[other].count : words[0].count + words[1].count
        parts = words.map(Part.leaf) + [
            .branch(left: 0, right: 1, weight: words[0].count),
            .branch(left: 2, right: 3, weight: words[2].count),
            .branch(left: 4, right: 5, weight: words[0].count + words[1].count),
            .leaf(new),
            .branch(left: pair.0, right: pair.1, weight: first.count),
            .branch(left: isLeft ? 8 : 4, right: isLeft ? 5 : 8, weight: half),
        ]
    }

    public func text(from part: Int) -> String {
        switch parts[part] {
        case .leaf(let text): text
        case .branch(let left, let right, _): text(from: left) + text(from: right)
        }
    }

    /// Tudo o que se alcança a partir de uma raiz.
    public func reached(from part: Int) -> Set<Int> {
        guard case .branch(let left, let right, _) = parts[part] else { return [part] }
        return reached(from: left).union(reached(from: right)).union([part])
    }
}
