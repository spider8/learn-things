import LearnCore

/// A repetition followed by a literal, `x* y`, read the way a backtracking regex does, which gives
/// back what it took until the rest matches, and the way PEG does, which gives back nothing.
public struct GreedyStar: Sendable, Hashable, Identifiable {
    public enum Reader: Sendable, CaseIterable { case regex, peg }

    public let id: String
    /// How PEG writes the expression.
    public let peg: String
    /// The same expression as a regex.
    public let regex: String
    /// What the repetition accepts, in characters.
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
        /// How many characters the repetition holds.
        public let held: Int
        /// The character the final literal looked at; nil while it hasn't tried.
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

    /// How many characters the expression matched from the start, or nil.
    public func matchLength(_ text: String, by reader: Reader) -> Int? {
        steps(text, by: reader).last.flatMap { $0.kind == .match ? $0.held + 1 : nil }
    }
}
