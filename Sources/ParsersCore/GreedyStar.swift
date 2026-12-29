import LearnCore

/// Uma repetição seguida de um literal, `x* y`, lida do jeito da regex com retrocesso, que
/// devolve o que levou até o resto casar, e do jeito da PEG, que não devolve nada.
public struct GreedyStar: Sendable, Hashable, Identifiable {
    public enum Reader: Sendable, CaseIterable { case regex, peg }

    public let id: String
    /// Como a PEG escreve a expressão.
    public let peg: String
    /// A mesma expressão numa regex.
    public let regex: String
    /// O que a repetição aceita, em caracteres.
    let repeated: ClosedRange<Character>
    let excluded: Character?
    let tail: Character

    public static let bareStar = GreedyStar(id: "star", peg: #""a"* "a""#, regex: "a*a", repeated: "a"..."a", excluded: nil, tail: "a")
    public static let guarded = GreedyStar(id: "guard", peg: #"(!"b" .)* "b""#, regex: "[^b]*b", repeated: " "..."z", excluded: "b", tail: "b")
    public static let plural = GreedyStar(id: "plural", peg: #"[a-z]* "s""#, regex: "[a-z]*s", repeated: "a"..."z", excluded: nil, tail: "s")
    public static let all = [bareStar, guarded, plural]

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case take, miss, giveBack, match, fail }
        public let kind: Kind
        /// Quantos caracteres a repetição segura.
        public let held: Int
        /// O caractere que o literal final olhou; nil enquanto ele não tentou.
        public let tried: Int?
    }

    public func steps(_ text: String, by reader: Reader) -> [Step] {
        let chars = Array(text)
        var held = 0
        while held < chars.count, repeated.contains(chars[held]), chars[held] != excluded { held += 1 }
        var steps = [Step(kind: .take, held: held, tried: nil)]
        while true {
            if held < chars.count, chars[held] == tail {
                steps.append(Step(kind: .match, held: held, tried: held))
                return steps
            }
            steps.append(Step(kind: .miss, held: held, tried: held))
            guard reader == .regex, held > 0 else {
                steps.append(Step(kind: .fail, held: held, tried: nil))
                return steps
            }
            held -= 1
            steps.append(Step(kind: .giveBack, held: held, tried: nil))
        }
    }

    /// Quantos caracteres a expressão casou desde o começo, ou nil.
    public func matchLength(_ text: String, by reader: Reader) -> Int? {
        steps(text, by: reader).last.flatMap { $0.kind == .match ? $0.held + 1 : nil }
    }
}
