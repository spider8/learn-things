import Foundation
import Testing
@testable import ParsersCore
import LearnCore

@MainActor
@Test func engineLexesLikeTheGuide() throws {
    let engine = try GuideEngine(language: .en)
    let tokens = engine.lex("1 + (x2 * 3.5)")
    #expect(tokens.map(\.display) == ["1", "+", "(", "x2", "*", "3.5", ")", "$"])
    #expect(tokens.map(\.type) == [.num, .op, .lparen, .id, .op, .num, .rparen, .eof])
    #expect(tokens[3].start == 5)
}

@MainActor
@Test func prattFollowsTheOperatorTable() throws {
    let engine = try GuideEngine(language: .en)
    let standard = engine.pratt("1 + 2 * 3 ^ 2 ^ 2 - 4")
    #expect(standard.parenthesized == "(1 + (2 * (3 ^ (2 ^ 2)))) - 4")
    #expect(standard.value == "159")
    #expect(standard.log.first?.text == "parseExpr(0)")

    var table = OperatorTable.standard
    table.entries["+"]!.lvl = 3
    #expect(engine.pratt("1 + 2 * 3", operators: table).parenthesized == "(1 + 2) * 3")
    #expect(table.bindingPower("+")! == (30, 31))
    #expect(OperatorTable.standard.bindingPower("^")! == (31, 30))
}

/// A number in parentheses is read only once: the outer call doesn't read it again.
@MainActor
@Test func prattTraceReadsEachOperandOnce() throws {
    let log = try GuideEngine(language: .en).pratt("((1)) + 2").log
    #expect(log.filter { $0.text.hasPrefix("nud: operand") }.map(\.text) == ["nud: operand 1", "nud: operand 2"])
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func prattReportsWhereTheErrorIs(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let run = engine.pratt("1 + * 2")
    #expect(run.tree == nil)
    #expect(run.error?.at == 4)
    #expect(run.error?.message.contains(language.t("expected", "esperava")) == true)
}

@MainActor
@Test func recursiveDescentTraceKeepsNodeIdentity() throws {
    let engine = try GuideEngine(language: .en)
    let trace = try engine.recursiveDescent("1 + 2")
    #expect(trace.ok)
    #expect(trace.steps.first?.type == .start)
    #expect(trace.steps.last?.type == .accept)
    // The "1" leaf is born at one step and keeps the same id in the following ones.
    let born = try #require(trace.steps.first { $0.fresh?.label == "1" })
    let last = try #require(trace.steps.last?.roots.first)
    #expect(last.children.first?.id == born.fresh?.id)
    #expect(trace.steps.contains { $0.stack == ["expr", "term", "factor"] })
}

@MainActor
@Test func treeLayoutCentersParentsOverChildren() throws {
    let engine = try GuideEngine(language: .en)
    let tree = try #require(engine.pratt("1 + 2 * 3").tree)
    let layout = TreeLayout(roots: [tree])
    #expect(layout.nodes.count == 5)
    let root = try #require(layout.nodes.first { $0.tree.id == tree.id })
    let kids = layout.nodes.filter { n in tree.children.contains { $0.id == n.tree.id } }
    #expect(abs(root.x - (kids[0].x + kids[1].x) / 2) < 0.01)
    #expect(layout.edges.count == 4)
    #expect(abs(layout.size.height - 128) < 0.001)
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func anOverflowIsNotAnInfiniteResult(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    let runs = ["2 ^ 3 ^ 4 ^ 5", "1 / 0", "1 / (2 - 2) - 1", "8 / 4"].map { engine.pratt($0) }
    let big = language.t("too big to show", "grande demais para mostrar"), zero = language.t("division by zero", "divisão por zero")
    #expect(runs.map(\.valueNote) == [big, zero, zero, nil])
    #expect(runs.map(\.value) == [nil, nil, nil, "2"])
}

/// The precedence lab and the bench write the same number: with a point, which both know how to read back.
@MainActor
@Test(arguments: AppLanguage.allCases)
func theLabWritesNumbersLikeTheBench(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    for source in ["2 ^ (0 - 1)", "10 / 3", "1000 * 1000", "2 ^ 60", "2 ^ (0 - 40)", "0 / 5", "0 - 7 / 2"] {
        let bench = try #require(Workbench.run(source, options: .init(technique: .pratt, language: language)).value)
        #expect(engine.pratt(source).value == Workbench.format(bench, language: language), "\(source)")
    }
    #expect(engine.pratt("2 ^ (0 - 1)").value == "0.5")
}
