import Foundation
import Testing
@testable import ParsersCore
import LearnCore

// The data of the lexer, grammar and tree figures: what each one claims, checked against the
// guide's engine, against real regular expressions or against a separate calculation.

// MARK: Lexer

@Test func subsetsOfTheKeywordAutomaton() {
    let built = SubsetConstruction(.keywordOrName(keywordFirst: true))
    #expect(built.states == [[0], [1, 3], [3], [2, 3]])
    #expect(built.steps.count == 12)
    #expect(built.steps.filter(\.creates).count == 3)
    #expect(built.states.map { built.source.rule(of: $0) } == [nil, "ID", "ID", "IF"])
    #expect(NondeterministicAutomaton.keywordOrName(keywordFirst: false).rule(of: [2, 3]) == "ID")
    for (word, rule) in [("if", "IF"), ("iffy", "ID"), ("in", "ID"), ("x", "ID"), ("f", "ID"), ("fi", "ID")] {
        let path = built.run(word.map(NondeterministicAutomaton.letterClass))
        #expect(path.count == word.count + 1)
        #expect(built.source.rule(of: built.states[path.last!]) == rule, "\(word)")
    }
}

@Test func rememberingTheLastLettersDoublesTheStates() {
    for k in 1...6 {
        let source = NondeterministicAutomaton.letterFromTheEnd(k)
        let built = SubsetConstruction(source)
        #expect(built.states.count == 1 << k)
        #expect(Set(source.edges.flatMap { [$0.from, $0.to] }).count == k + 1)
        for text in ["a", "ba", "abba", "bbbbbb", "aabbab", "babababa"] {
            let last = built.states[built.run(text.map(String.init)).last!]
            let expected = text.count >= k && Array(text)[text.count - k] == "a"
            #expect((source.rule(of: last) != nil) == expected, "\(k) \(text)")
        }
    }
}

@Test func maximalMunchStopsWhereTheChapterSays() {
    #expect(MunchLexer.State.allCases.count == 11)
    func tokens(_ text: String) -> [String] {
        let steps = MunchLexer.trace(text), chars = Array(text)
        let last = steps.last!
        return last.tokens.map { "\($0.kind):\(String(chars[$0.range]))" } + (last.kind == .error ? ["erro@\(last.from)"] : [])
    }
    #expect(tokens("x1<=12.5") == ["ID:x1", "LE:<=", "NUM:12.5"])
    #expect(tokens("a===b") == ["ID:a", "EQ:==", "SET:=", "ID:b"])
    #expect(tokens("12.x") == ["NUM:12", "erro@2"])
    #expect(tokens("1.2.3") == ["NUM:1.2", "erro@3"])
    #expect(tokens("a!b") == ["ID:a", "erro@1"])
    #expect(tokens("<= =") == ["LE:<=", "SET:="])

    // In `12.x` the reader goes past the dot and backs up one slot.
    let steps = MunchLexer.trace("12.x")
    let stuck = steps.first { $0.kind == .stuck }!
    #expect(stuck.head == 3 && stuck.safe == 2)
}

/// The same lexer written as a system regular expression, which also tries the longest of each class.
@Test func maximalMunchAgreesWithARegularExpression() throws {
    let regex = try NSRegularExpression(pattern: #"\G\s*(?:([0-9]+(?:\.[0-9]+)?)|([A-Za-z][A-Za-z0-9]*)|(<=|<|==|=|!=))"#)
    for text in ["x1<=12.5", "a===b", "iff<if", "<==", "12.x", "1.2.3", "a!=b", "a!b", "3 = 4", "x == 10.25", ""] {
        var expected: [Range<Int>] = [], at = 0
        while let match = regex.firstMatch(in: text, range: NSRange(location: at, length: text.count - at)) {
            let group = (1...3).map { match.range(at: $0) }.first { $0.location != NSNotFound }!
            expected.append(group.location..<NSMaxRange(group))
            at = NSMaxRange(group)
        }
        #expect(MunchLexer.trace(text).last!.tokens.map(\.range) == expected, "\(text)")
    }
}

// MARK: The Chomsky ladder

@Test func eachSampleNeedsExactlyItsBand() {
    for sample in LanguageLadder.Sample.allCases {
        for band in LanguageLadder.Band.allCases {
            let ending = LanguageLadder.run(sample, in: band, n: 5).last!.ending
            if band.rawValue > sample.band.rawValue { #expect(ending == .lost, "\(sample) \(band)") }
            else { #expect(ending == .accepted, "\(sample) \(band)") }
        }
    }
    // The program only halts with odd n.
    #expect(LanguageLadder.run(.halting, in: .unrestricted, n: 4).last!.ending == .endless)
    // With three counting states, n = 3 passes and n = 4 gets lost on the fourth `a`.
    #expect(LanguageLadder.run(.matched, in: .regular, n: 3).last!.ending == .accepted)
    let overflow = LanguageLadder.run(.matched, in: .regular, n: 4)
    #expect(overflow.map(\.state) == [0, 1, 2, 3, 3])
    #expect(LanguageLadder.run(.matched, in: .contextFree, n: 3).map(\.stack.count) == [0, 1, 2, 3, 2, 1, 0])
}

@Test(arguments: 1...6) func everyLadderRunIsWellFormed(_ n: Int) {
    for sample in LanguageLadder.Sample.allCases {
        for band in LanguageLadder.Band.allCases {
            let steps = LanguageLadder.run(sample, in: band, n: n)
            #expect(steps.last!.ending != nil && steps.dropLast().allSatisfy { $0.ending == nil }, "\(sample) \(band) \(n)")
            #expect(steps.allSatisfy { !$0.message.en.isEmpty && !$0.message.pt.isEmpty })
            // The drawing's double ring and the "aceito" of the last step are the same fact.
            if band == .regular { #expect(steps.last!.ending != .accepted || steps.last!.state == sample.accepting, "\(sample) \(n)") }
        }
    }
}

// MARK: Derivations

@Test func bothFixedOrdersPassThroughTheirNineForms() {
    let expected: [(Derivation.Order, [String])] = [
        (.leftmost, ["E", "E + T", "T + T", "F + T", "1 + T", "1 + T * F", "1 + F * F", "1 + 2 * F", "1 + 2 * 3"]),
        (.rightmost, ["E", "E + T", "E + T * F", "E + T * 3", "E + F * 3", "E + 2 * 3", "T + 2 * 3", "F + 2 * 3", "1 + 2 * 3"]),
    ]
    for (order, forms) in expected {
        let full = Derivation(.expression, target: arithmeticTokens("1 + 2 * 3")).completed(order)
        #expect((0...full.moves.count).map { full.rewound(to: $0).form.map(\.text).joined(separator: " ") } == forms, "\(order)")
        #expect(full.moves.count == 8 && full.matchesTarget)
    }
}

@Test func aWrongChoiceIsNoticedRightAway() {
    var derivation = Derivation(.expression, target: arithmeticTokens("1 + 2 * 3"))
    #expect(derivation.reachesTarget)
    derivation.apply(1, to: 0) // E → T: there is no room left for the +
    #expect(!derivation.reachesTarget)
    #expect(derivation.rewound(to: 0).reachesTarget)
}

@Test func anyOrderEndsInTheSameTree() {
    let start = Derivation(.expression, target: arithmeticTokens("1 + 2 * 3"))
    func shape(_ tree: GuideTree) -> String { tree.children.isEmpty ? tree.label : "\(tree.label)(\(tree.children.map(shape).joined(separator: " ")))" }
    let left = shape(start.completed(.leftmost).tree)
    #expect(left == shape(start.completed(.rightmost).tree))
    var mixed = start
    mixed.apply(0, to: 0)
    mixed.apply(2, to: mixed.frontier[2])
    #expect(shape(mixed.completed(.leftmost).tree) == left)
}

// MARK: Ambiguity

@Test func readingsGrowAsTheCatalanNumbers() {
    let operands = [8, 3, 2, 1, 4, 5]
    #expect((1...5).map { Readings.all(Array(operands.prefix($0 + 1)), "-").count } == [1, 2, 5, 14, 42])
    #expect(Readings.all([8, 3, 2], "-").map(\.arithmeticValue) == [7, 3])
    #expect(Readings.all([8, 3, 2, 1], "-").compactMap(\.arithmeticValue).sorted() == [2, 4, 6, 6, 8])
    #expect(Set(Readings.all(operands, "+").compactMap(\.arithmeticValue)) == [23])
    #expect(Readings.layered([8, 3, 2, 1], "-").arithmeticText() == "((8 - 3) - 2) - 1")
    // C(10) = 16,796 and the text cites 132 for six operators.
    var catalan = [1]
    for n in 1...10 { catalan.append((0..<n).reduce(0) { $0 + catalan[$1] * catalan[n - 1 - $1] }) }
    #expect(catalan[6] == 132 && catalan[10] == 16_796)
}

/// The four rows of the table, against a real `if` of each shape.
@Test func theDanglingElseRunsWhatTheNestedIfsRun() {
    for (a, b) in DanglingElse.cases {
        var inner: String?, outer: String?
        if a { if b { inner = "x" } else { inner = "y" } }
        if a { if b { outer = "x" } } else { outer = "y" }
        #expect(DanglingElse.runs(.inner, a: a, b: b) == inner)
        #expect(DanglingElse.runs(.outer, a: a, b: b) == outer)
    }
    #expect(DanglingElse.cases.filter { DanglingElse.runs(.inner, a: $0, b: $1) != DanglingElse.runs(.outer, a: $0, b: $1) }.count == 3)
}

// MARK: The same text in five forms

@MainActor
@Test func theFiveStagesAreOneProgram() throws {
    #expect(SourceStages.source.count == 19)
    #expect(SourceStages.tokens.map(\.text) == ["total", "=", "2", "*", "(", "3", "+", "4", ")"])
    #expect(SourceStages.tokens.map(\.range) == [0..<5, 6..<7, 8..<9, 10..<11, 12..<13, 13..<14, 15..<16, 17..<18, 18..<19])
    // The expression part is the tree the guide's parser builds.
    func shape(_ tree: GuideTree) -> String { tree.children.isEmpty ? tree.label : "\(tree.label)(\(tree.children.map(shape).joined(separator: " ")))" }
    let engine = try GuideEngine(language: .en).pratt("2 * (3 + 4)").tree!
    #expect(shape(SourceStages.tree(typed: false).children[1]) == shape(engine))
    // The instructions run on a stack machine and give 14.
    #expect(SourceStages.instructions.map(\.text) == ["push 2", "push 3", "push 4", "add", "mul", "store total"])
    var stack: [Int] = [], stored: Int?
    for instruction in SourceStages.instructions {
        let words = instruction.text.split(separator: " ")
        switch words[0] {
        case "push": stack.append(Int(words[1])!)
        case "add": stack.append(stack.removeLast() + stack.removeLast())
        case "mul": stack.append(stack.removeLast() * stack.removeLast())
        default: stored = stack.removeLast()
        }
    }
    #expect(stored == 14 && stack.isEmpty)
}

@MainActor
@Test(arguments: ["(1 + 2) * 3", "1 + 2 * 3", "((7))", "8 - 3 - 2", "1 + 2 + 3 * (4 - 5)"])
func theCollapseEndsInTheTreeTheParserBuilds(_ source: String) throws {
    let trees = try GuideEngine(language: .en).syntaxTrees(source)
    let collapse = TreeCollapse(trees.cst)
    func shape(_ tree: GuideTree) -> String { tree.children.isEmpty ? tree.label : "\(tree.label)(\(tree.children.map(shape).joined(separator: " ")))" }
    let last = collapse.steps.last!.tree
    #expect(shape(last) == shape(trees.ast))
    // Every CST node became some AST node, and only one.
    func ids(_ tree: GuideTree) -> [Int] { [tree.id] + tree.children.flatMap(ids) }
    #expect(ids(last).flatMap { collapse.origins[$0]! }.sorted() == ids(trees.cst).sorted())
}

@Test func theLeftRecursiveFunctionNeverMovesTheCursor() {
    let sum = ["1", "+", "2", "+", "3"], difference = ["8", "-", "3", "-", "2"]
    let literal = LeftRecursion.trace(.literal, sum)
    #expect(literal.allSatisfy { $0.position == 0 } && literal.last?.kind == .overflow && literal.count == LeftRecursion.limit + 1)
    #expect(LeftRecursion.trace(.loop, sum).last?.result == "((1 + 2) + 3)")
    #expect(LeftRecursion.trace(.flipped, sum).last?.result == "(1 + (2 + 3))")
    #expect(LeftRecursion.value(.loop, difference) == 3 && LeftRecursion.value(.flipped, difference) == 7)
}
