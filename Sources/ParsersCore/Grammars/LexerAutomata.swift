import Foundation
import LearnCore

/// A small nondeterministic automaton: more than one edge for the same letter can leave a state,
/// and the machine follows all of them at once.
public struct NondeterministicAutomaton: Sendable, Hashable {
    public struct Edge: Sendable, Hashable {
        public let from: Int
        public let label: String
        public let to: Int
        /// The letter classes on which the edge moves.
        public let on: Set<String>
    }

    public let edges: [Edge]
    /// The final state and the rule it recognizes, in the order the rules were written.
    public let accepting: [Int: String]
    /// The letter classes the automaton distinguishes; within one, all behave the same.
    public let alphabet: [String]
    public let rules: [String]

    public func step(_ states: Set<Int>, on letter: String) -> Set<Int> {
        Set(edges.filter { states.contains($0.from) && $0.on.contains(letter) }.map(\.to))
    }

    /// Two rules ending together: the one written first wins.
    public func rule(of states: Set<Int>) -> String? {
        rules.first { rule in states.contains { accepting[$0] == rule } }
    }
}

/// The subset construction: each set of states that can be active at the same time becomes a single
/// state of the deterministic machine.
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

    /// The states the word goes through, starting at 0; stops where there is no edge.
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
    /// `if|[a-z]+`: the keyword and the name, both starting from the same state.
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

    /// The class of a lowercase letter in `keywordOrName`; `*` is all the others.
    public static func letterClass(_ letter: Character) -> String { letter == "i" || letter == "f" ? String(letter) : "*" }

    /// "The letter `k` places from the end is `a`": k + 1 states here, 2ᵏ in the deterministic
    /// machine, which has to remember the last k letters.
    public static func letterFromTheEnd(_ k: Int) -> NondeterministicAutomaton {
        let any: Set<String> = ["a", "b"]
        return NondeterministicAutomaton(
            edges: [Edge(from: 0, label: "a, b", to: 0, on: any), Edge(from: 0, label: "a", to: 1, on: ["a"])]
                + (1..<max(k, 1)).map { Edge(from: $0, label: "a, b", to: $0 + 1, on: any) },
            accepting: [k: "fim"], alphabet: ["a", "b"], rules: ["fim"]
        )
    }
}

/// The eleven-state automaton of the lexer for numbers, names and comparisons, with the maximal munch trace.
public enum MunchLexer {
    public enum State: Int, CaseIterable, Sendable {
        case start, integer, point, fraction, name, less, lessEqual, assign, equal, bang, notEqual

        /// The token the state recognizes; `nil` if stopping here is an error.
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
        /// How many characters have been read.
        public let head: Int
        /// Where the current token starts.
        public let from: Int
        /// The end of the longest match seen so far, if there is one.
        public let safe: Int?
        /// The state where that match ended.
        public let safeState: State?
        public let tokens: [Token]
        /// The edge just traversed.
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
