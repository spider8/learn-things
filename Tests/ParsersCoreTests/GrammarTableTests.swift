import Foundation
import Testing
@testable import ParsersCore
import LearnCore

// What the grammar and table figures show, checked against the guide's engine, against the outputs
// of this Mac's Bison 2.3 and against the numbers the chapters cite.

private func set(_ text: String) -> Set<String> { Set(text.split(separator: " ").map(String.init)) }

// MARK: FIRST, FOLLOW and LL(1)

@MainActor
@Test func firstAndFollowAgreeWithTheGuideEngine() throws {
    let ll = try #require(try GuideEngine(language: .en).ll1Grammar())
    let analysis = LL1Analysis(.rightRecursiveExpression)
    #expect(analysis.grammar.rules.map(\.text) == ll.rules.map(\.text))
    for name in ll.nonterminals {
        #expect(analysis.sets.first[name] == Set(ll.first[name]!), "\(name)")
        #expect(analysis.sets.follow[name] == Set(ll.follow[name]!), "\(name)")
        #expect(analysis.sets.nullable.contains(name) == ll.nullable[name], "\(name)")
        #expect(analysis.cells[name]!.mapValues { [$0[0]] } == ll.table[name]!.mapValues { [$0] }, "\(name)")
    }
    #expect(analysis.conflicts.isEmpty)
}

/// The chapter's step-by-step: four passes for FIRST and three for FOLLOW, in the order told in the text.
@Test func theFixpointRunsInThePassesTheChapterTells() {
    let sets = FirstFollow(.rightRecursiveExpression)
    func shown(_ events: [FirstFollow.Event]) -> [String] {
        events.map { event in
            switch event.fact {
            case .nullable(let name): "\(event.pass) \(name) ε"
            case .first(let name, let token), .follow(let name, let token): "\(event.pass) \(name) \(token)"
            }
        }
    }
    #expect(shown(sets.firstEvents) == ["1 E' +", "1 E' ε", "1 T' *", "1 T' ε", "1 F (", "1 F num", "2 T (", "2 T num", "3 E (", "3 E num"])
    #expect(sets.firstPasses == 4)
    // E → T E' and T → F T' come up before there is a FIRST(T) and a FIRST(F).
    #expect(sets.idleFirstRules == [0, 3])
    #expect(shown(sets.followEvents) == [
        "0 E $", "1 T +", "1 T $", "1 E' $", "1 F *", "1 F +", "1 F $", "1 T' +", "1 T' $", "1 E )",
        "2 T )", "2 E' )", "2 F )", "2 T' )",
    ])
    #expect(sets.followPasses == 3)
    #expect(sets.follow == ["E": set(") $"), "E'": set(") $"), "T": set("+ ) $"), "T'": set("+ ) $"), "F": set("* + ) $")])

    // The `)` in FOLLOW(F) was born in F → ( E ) and passed through E and T.
    let path = sets.path(to: .follow("F", ")"))
    #expect(path.map(\.fact) == [.follow("F", ")"), .follow("T", ")"), .follow("E", ")")])
    #expect(path.last?.reason == .terminal(rule: 6, at: 2))
}

@Test func ll1ConflictsAreTheOnesTheChapterNames() {
    func cells(_ grammar: ContextFreeGrammar) -> [String] { LL1Analysis(grammar).conflicts.map { "\($0.row) \($0.column) \($0.rules.count) \($0.kind)" } }
    #expect(cells(.expression) == ["E ( 2 firstFirst", "E num 2 firstFirst", "T ( 2 firstFirst", "T num 2 firstFirst"])
    #expect(cells(.rightRecursiveExpression).isEmpty)
    #expect(cells(.danglingElse) == ["R else 2 firstFollow"])
    #expect(cells(.commonPrefix) == ["C id 3 firstFirst"])
    #expect(cells(.commonPrefix.leftFactored()).isEmpty)
    #expect(cells(.list).isEmpty)
    #expect(FirstFollow(.danglingElse).follow["R"] == set("else $"))
}

@Test func transformationsGiveTheGrammarsOfTheChapter() {
    #expect(ContextFreeGrammar.rightRecursiveExpression.rules.map(\.text) == [
        "E → T E'", "E' → + T E'", "E' → ε", "T → F T'", "T' → * F T'", "T' → ε", "F → ( E )", "F → num",
    ])
    #expect(ContextFreeGrammar.commonPrefix.leftFactored().rules.map(\.text) == ["C → id R", "R → = n", "R → ( )", "R → ε"])
    // The indirect one: A → B x, B → A y | z.
    let indirect = ContextFreeGrammar("A : B x\nB : A y | z").removingLeftRecursion()
    #expect(indirect.rules.map(\.text) == ["A → B x", "B → z B'", "B' → x y B'", "B' → ε"])
    let two = ContextFreeGrammar("E : E + T | E - T | T\nT : num").removingLeftRecursion()
    #expect(two.rules.map(\.text) == ["E → T E'", "E' → + T E'", "E' → - T E'", "E' → ε", "T → num"])
}

@Test func theRewrittenTreeLeansRightWithFourEmptyLeaves() throws {
    let tree = try #require(LL1Analysis(.rightRecursiveExpression).parse(arithmeticTokens("1 + 2 + 3")))
    func leaves(_ tree: GuideTree) -> [String] { tree.children.isEmpty ? [tree.label] : tree.children.flatMap(leaves) }
    #expect(leaves(tree) == ["1", "ε", "+", "2", "ε", "+", "3", "ε", "ε"])
    #expect(LL1Analysis(.rightRecursiveExpression).parse(arithmeticTokens("1 +")) == nil)
}

// MARK: LR automata

@MainActor
@Test func theAutomatonIsTheOneTheGuideEngineBuilds() throws {
    let engine = try #require(try GuideEngine(language: .en).slrTables())
    let table = LRTable(.expression, method: .slr)
    let automaton = table.automaton
    #expect(automaton.states.map { $0.items.map { [$0.rule, $0.dot] } } == engine.states.map { $0.map { [$0.rule, $0.dot] } })
    #expect(automaton.edges.count == 22)
    #expect(automaton.edges.filter(\.creates).count == 11)
    for s in engine.states.indices {
        #expect(table.actions[s].mapValues { $0.map(\.label) } == engine.action[s].mapValues { [$0.label] }, "\(s)")
        for (name, to) in engine.goto[s] { #expect(automaton.target(of: s, on: name) == to) }
    }
    #expect(automaton.closureRounds(of: 0).map(\.count) == [1, 2, 2, 2])
    #expect(automaton.edges.map { "\($0.from)\($0.symbol)\($0.to)" }.joined(separator: " ") ==
        "0E1 0T2 0F3 0(4 0num5 1+6 2*7 4E8 4T2 4F3 4(4 4num5 6T9 6F3 6(4 6num5 7F10 7(4 7num5 8)11 8+6 9*7")
}

@Test func theAutomatonReadsViablePrefixes() {
    let automaton = LRAutomaton(.expression)
    #expect(automaton.walk(["E", "+", "T", "*"]).states == [0, 1, 6, 9, 7])
    #expect(automaton.walk(["(", "(", "E", ")"]).states == [0, 4, 4, 8, 11])
    #expect(automaton.walk(["E", "T"]).stuckAt == 1)
}

/// The sizes and conflicts the chapter cites; the LALR ones are what Bison 2.3 reports.
@Test func theFourMethodsSeparateTheGrammarsOfTheChapter() {
    func measure(_ grammar: ContextFreeGrammar) -> [String] {
        LRMethod.allCases.map { method in
            let table = LRTable(grammar, method: method)
            return "\(table.automaton.states.count)/\(table.conflicts.count)"
        }
    }
    #expect(measure(.expression) == ["12/2", "12/0", "12/0", "22/0"])
    #expect(measure(.pointerAssignment) == ["10/1", "10/1", "10/0", "14/0"])
    let merge = measure(.mergeSensitive)
    #expect(merge[2] == "13/2")
    #expect(merge[3] == "14/0")
    #expect(LRTable(.mergeSensitive, method: .lalr).conflicts.allSatisfy { !$0.isShiftReduce })
    #expect(measure(.decidedAtTheEnd).last?.hasSuffix("/0") == true)
    #expect(LRTable(.decidedAtTheEnd, method: .lalr).conflicts.isEmpty)
}

@Test func theLookaheadsOfTheTwoSplittingStates() throws {
    let pointer = LRAutomaton(.pointerAssignment)
    let state = try #require(pointer.walk(["L"]).states.last)
    let reduce = LRAutomaton.Item(rule: 5, dot: 1)
    #expect(pointer.states[state].items == [LRAutomaton.Item(rule: 1, dot: 1), reduce])
    #expect(LRTable(.pointerAssignment, method: .slr).columns(of: reduce, in: state) == ["=", "$"])
    let canonical = LRTable(.pointerAssignment, method: .lr1), lalr = LRTable(.pointerAssignment, method: .lalr)
    #expect(canonical.columns(of: reduce, in: canonical.automaton.walk(["L"]).states.last!) == ["$"])
    #expect(lalr.columns(of: reduce, in: lalr.automaton.walk(["L"]).states.last!) == ["$"])

    let split = LRTable(.mergeSensitive, method: .lr1), joined = LRTable(.mergeSensitive, method: .lalr)
    let a = LRAutomaton.Item(rule: 5, dot: 1), b = LRAutomaton.Item(rule: 6, dot: 1)
    let afterA = split.automaton.walk(["a", "c"]).states.last!, afterB = split.automaton.walk(["b", "c"]).states.last!
    #expect(afterA != afterB)
    #expect(split.columns(of: a, in: afterA) == ["d"] && split.columns(of: b, in: afterA) == ["e"])
    #expect(split.columns(of: a, in: afterB) == ["e"] && split.columns(of: b, in: afterB) == ["d"])
    let merged = joined.automaton.walk(["a", "c"]).states.last!
    #expect(merged == joined.automaton.walk(["b", "c"]).states.last!)
    #expect(joined.columns(of: a, in: merged) == ["d", "e"] && joined.columns(of: b, in: merged) == ["d", "e"])
}

// MARK: Conflicts and precedence

/// The same numbers Bison 2.3 gives for `e: e '+' e | e '*' e | N`.
@Test func declarationsDecideTheConflictsBisonReports() {
    let table = LRTable(.ambiguousExpression, method: .lalr)
    let grammar = table.automaton.grammar
    #expect(table.conflicts.count == 4)
    #expect(table.conflicts.map { "\($0.state) \($0.token)" } == ["5 +", "5 *", "6 +", "6 *"])
    func left(_ levels: Precedence.Level...) -> Int {
        let declared = Precedence(levels)
        return table.conflicts.filter { conflict in
            guard case .reduce(let rule)? = conflict.actions.first(where: { !$0.isShift }) else { return true }
            return declared.decide(reduce: grammar.rules[rule], orShift: conflict.token, in: grammar) == .undecided
        }.count
    }
    #expect(left() == 4)
    #expect(left(.init(.left, ["+"])) == 3)
    #expect(left(.init(.left, ["*"])) == 3)
    #expect(left(.init(.left, ["+"]), .init(.left, ["*"])) == 0)
    #expect(left(.init(.left, ["+", "*"])) == 0)
}

@Test func theFourCasesOfTheYaccComparison() {
    let grammar = ContextFreeGrammar("E : E < E | E + E | E * E | E ^ E | num")
    let declared = Precedence([.init(.nonassoc, ["<"]), .init(.left, ["+"]), .init(.left, ["*"]), .init(.right, ["^"])])
    func verdict(_ rule: Int, _ token: String) -> Precedence.Verdict { declared.decide(reduce: grammar.rules[rule], orShift: token, in: grammar) }
    #expect(verdict(1, "*") == .shift)
    #expect(verdict(1, "+") == .reduce)
    #expect(verdict(3, "^") == .shift)
    #expect(verdict(0, "<") == .error)
    #expect(verdict(1, "num") == .undecided)
}

@Test func theConflictRunFollowsTheStudentsChoices() throws {
    let table = LRTable(.ambiguousExpression, method: .slr)
    let tokens = arithmeticTokens("1 + 2 * 3")
    let waiting = ConflictRun(table, tokens: tokens, choices: [])
    #expect(waiting.question?.state == 5 && waiting.question?.token == "*")
    #expect(waiting.stack.compactMap(\.symbol) == ["E", "+", "E"])
    #expect(ConflictRun(table, tokens: tokens, choices: [.shift]).tree?.arithmeticText() == "1 + (2 * 3)")
    let reduced = ConflictRun(table, tokens: tokens, choices: [.reduce])
    #expect(reduced.tree?.arithmeticText() == "(1 + 2) * 3")
    #expect(reduced.tree?.arithmeticValue == 9)
}

// MARK: LL(k) versus LR(1)

@Test func anotherLetterAlwaysOutgrowsTheWindow() {
    for k in 1...4 {
        for count in 1...6 {
            let race = ParserDirections(run: count, last: "c", lookahead: k)
            #expect((race.blockedAt == nil) == (k > count), "k \(k), \(count) a")
            #expect(race.candidates.count == (k > count ? 1 : 2))
        }
    }
    let race = ParserDirections(run: 3, last: "c", lookahead: 2)
    #expect(race.bottom(2).stack.map(\.symbol) == ["a", "a"])
    #expect(race.bottom(3).stack.map(\.symbol) == ["A"])
    #expect(race.bottom(4).stack.map(\.symbol) == ["S"])
}

@MainActor
@Test func theTopDecidesBeforeAndTheBottomAfter() throws {
    let concrete = try GuideEngine(language: .en).syntaxTrees("1 + 2 * 3").cst
    let both = ParserDirections(expression: "1 + 2 * 3", concrete: concrete)
    #expect(both.top(0).stack.map(\.symbol) == ["expr", "term", "factor"])
    #expect(both.bottom(0).trees.isEmpty)
    #expect(both.bottom(1).stack.map(\.symbol) == ["expr"])
    #expect(both.bottom(3).stack.map(\.symbol) == ["expr", "+", "term"])
    #expect(both.top(5).stack.isEmpty)
    #expect(both.bottom(5).stack.map(\.symbol) == ["expr"])
}
