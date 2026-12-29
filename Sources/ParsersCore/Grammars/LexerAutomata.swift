import Foundation
import LearnCore

/// Um autômato não determinístico pequeno: de um estado pode sair mais de uma aresta pela mesma letra, e a
/// máquina segue todas ao mesmo tempo.
public struct NondeterministicAutomaton: Sendable, Hashable {
    public struct Edge: Sendable, Hashable {
        public let from: Int
        public let label: String
        public let to: Int
        /// As classes de letra em que a aresta anda.
        public let on: Set<String>
    }

    public let edges: [Edge]
    /// O estado final e a regra que ele reconhece, na ordem em que as regras foram escritas.
    public let accepting: [Int: String]
    /// As classes de letra que o autômato distingue; dentro de uma, todas fazem o mesmo.
    public let alphabet: [String]
    public let rules: [String]

    public func step(_ states: Set<Int>, on letter: String) -> Set<Int> {
        Set(edges.filter { states.contains($0.from) && $0.on.contains(letter) }.map(\.to))
    }

    /// Duas regras terminando juntas: vence a que foi escrita antes.
    public func rule(of states: Set<Int>) -> String? {
        rules.first { rule in states.contains { accepting[$0] == rule } }
    }
}

/// A construção por subconjuntos: cada conjunto de estados que podem estar acesos ao mesmo tempo vira um
/// estado só da máquina determinística.
public struct SubsetConstruction: Sendable {
    public struct Step: Sendable, Hashable {
        public let from: Int
        public let letter: String
        public let to: Int
        public let creates: Bool
    }

    public let source: NondeterministicAutomaton
    public let states: [Set<Int>]
    public let steps: [Step]

    public init(_ source: NondeterministicAutomaton) {
        self.source = source
        var states: [Set<Int>] = [[0]], steps: [Step] = []
        var next = 0
        while next < states.count {
            for letter in source.alphabet {
                let target = source.step(states[next], on: letter)
                guard !target.isEmpty else { continue }
                let known = states.firstIndex(of: target)
                steps.append(Step(from: next, letter: letter, to: known ?? states.count, creates: known == nil))
                if known == nil { states.append(target) }
            }
            next += 1
        }
        self.states = states
        self.steps = steps
    }

    public func target(of state: Int, on letter: String) -> Int? { steps.first { $0.from == state && $0.letter == letter }?.to }

    /// Os estados por que a palavra passa, começando no 0; para onde não há aresta.
    public func run(_ letters: [String]) -> [Int] {
        var path = [0]
        for letter in letters {
            guard let next = target(of: path.last!, on: letter) else { break }
            path.append(next)
        }
        return path
    }
}

extension NondeterministicAutomaton {
    /// `if|[a-z]+`: a palavra reservada e o nome, as duas partindo do mesmo estado.
    public static func keywordOrName(keywordFirst: Bool) -> NondeterministicAutomaton {
        NondeterministicAutomaton(
            edges: [
                Edge(from: 0, label: "i", to: 1, on: ["i"]),
                Edge(from: 1, label: "f", to: 2, on: ["f"]),
                Edge(from: 0, label: "a-z", to: 3, on: ["i", "f", "*"]),
                Edge(from: 3, label: "a-z", to: 3, on: ["i", "f", "*"]),
            ],
            accepting: [2: "IF", 3: "ID"], alphabet: ["i", "f", "*"], rules: keywordFirst ? ["IF", "ID"] : ["ID", "IF"]
        )
    }

    /// A classe de uma letra minúscula em `keywordOrName`; `*` são todas as outras.
    public static func letterClass(_ letter: Character) -> String { letter == "i" || letter == "f" ? String(letter) : "*" }

    /// "A letra a `k` casas do fim é `a`": k + 1 estados aqui, 2ᵏ na máquina determinística, que precisa
    /// lembrar as últimas k letras.
    public static func letterFromTheEnd(_ k: Int) -> NondeterministicAutomaton {
        let any: Set<String> = ["a", "b"]
        return NondeterministicAutomaton(
            edges: [Edge(from: 0, label: "a, b", to: 0, on: any), Edge(from: 0, label: "a", to: 1, on: ["a"])]
                + (1..<max(k, 1)).map { Edge(from: $0, label: "a, b", to: $0 + 1, on: any) },
            accepting: [k: "fim"], alphabet: ["a", "b"], rules: ["fim"]
        )
    }
}

/// O autômato de onze estados do lexer de números, nomes e comparações, com o rastro do maior casamento.
public enum MunchLexer {
    public enum State: Int, CaseIterable, Sendable {
        case start, integer, point, fraction, name, less, lessEqual, assign, equal, bang, notEqual

        /// O token que o estado reconhece; `nil` se parar aqui é erro.
        public var token: String? {
            switch self {
            case .start, .point, .bang: nil
            case .integer, .fraction: "NUM"
            case .name: "ID"
            case .less: "LT"
            case .lessEqual: "LE"
            case .assign: "SET"
            case .equal: "EQ"
            case .notEqual: "NE"
            }
        }
    }

    public struct Edge: Sendable, Hashable {
        public let from: State
        public let label: String
        public let to: State
    }

    public static let edges: [Edge] = [
        Edge(from: .start, label: "0-9", to: .integer), Edge(from: .integer, label: "0-9", to: .integer),
        Edge(from: .integer, label: ".", to: .point), Edge(from: .point, label: "0-9", to: .fraction),
        Edge(from: .fraction, label: "0-9", to: .fraction),
        Edge(from: .start, label: "a-z", to: .name), Edge(from: .name, label: "a-z 0-9", to: .name),
        Edge(from: .start, label: "<", to: .less), Edge(from: .less, label: "=", to: .lessEqual),
        Edge(from: .start, label: "=", to: .assign), Edge(from: .assign, label: "=", to: .equal),
        Edge(from: .start, label: "!", to: .bang), Edge(from: .bang, label: "=", to: .notEqual),
    ]

    public static func target(of state: State, on char: Character) -> State? {
        edges.first { edge in edge.from == state && edge.label.split(separator: " ").contains { covers(String($0), char) } }?.to
    }

    private static func covers(_ label: String, _ char: Character) -> Bool {
        switch label {
        case "0-9": char.isASCII && char.isNumber
        case "a-z": char.isASCII && char.isLetter
        default: label == String(char)
        }
    }

    public struct Token: Sendable, Hashable {
        public let kind: String
        public let range: Range<Int>
    }

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case begin, advance, stuck, emit, space, error, end }

        public let kind: Kind
        public let state: State
        /// Quantos caracteres já foram lidos.
        public let head: Int
        /// Onde o token de agora começa.
        public let from: Int
        /// O fim do maior casamento visto até aqui, se há um.
        public let safe: Int?
        /// O estado em que esse casamento terminou.
        public let safeState: State?
        public let tokens: [Token]
        /// A aresta que acabou de ser percorrida.
        public let edge: Edge?
    }

    public static func trace(_ text: String) -> [Step] {
        let chars = Array(text)
        var steps: [Step] = [], tokens: [Token] = []
        var at = 0
        func add(_ kind: Step.Kind, _ state: State, head: Int, from: Int, safe: (Int, State)?, edge: Edge? = nil) {
            steps.append(Step(kind: kind, state: state, head: head, from: from, safe: safe?.0, safeState: safe?.1, tokens: tokens, edge: edge))
        }
        while at < chars.count {
            if chars[at].isWhitespace {
                at += 1
                add(.space, .start, head: at, from: at, safe: nil)
                continue
            }
            var state = State.start, head = at
            var safe: (Int, State)?
            add(.begin, state, head: head, from: at, safe: nil)
            while head < chars.count, let next = target(of: state, on: chars[head]) {
                let edge = edges.first { $0.from == state && $0.to == next }
                state = next
                head += 1
                if state.token != nil { safe = (head, state) }
                add(.advance, state, head: head, from: at, safe: safe, edge: edge)
            }
            add(.stuck, state, head: head, from: at, safe: safe)
            guard let (end, last) = safe else {
                add(.error, state, head: head, from: at, safe: nil)
                return steps
            }
            tokens.append(Token(kind: last.token!, range: at..<end))
            add(.emit, last, head: end, from: at, safe: safe)
            at = end
        }
        add(.end, .start, head: at, from: at, safe: nil)
        return steps
    }
}
