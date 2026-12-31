import Foundation
import Testing
@testable import ParsersCore
import LearnCore

@MainActor
@Test func cstKeepsEveryRuleAndAstOnlyOperators() throws {
    let engine = try GuideEngine(language: .en)
    let paren = try engine.syntaxTrees("(1 + 2) * 3")
    #expect(paren.cst.label == "expr")
    #expect(paren.cst.nodeCount == 16)
    #expect(paren.ast.nodeCount == 5)
    #expect(paren.ast.label == "*")

    // The guide's legend: in ((7)) it is 14 nodes against 1.
    let seven = try engine.syntaxTrees("((7))")
    #expect(seven.cst.nodeCount == 14)
    #expect(seven.ast.nodeCount == 1)
    #expect(seven.ast.kind == "num")

    #expect(throws: GuideEngineError.self) { try engine.syntaxTrees("1 +") }
}

@MainActor
@Test func ambiguousReadingsGroupBothWays() throws {
    let engine = try GuideEngine(language: .en)
    let minus = try engine.readings(8, "-", 3, "-", 2)
    #expect(minus.map(\.text) == ["(8 - 3) - 2", "8 - (3 - 2)"])
    #expect(minus.map(\.value) == ["3", "7"])
    #expect(minus[0].tree.label == "-")
    #expect(minus[0].tree.children.first?.label == "-")
    #expect(minus[1].tree.children.last?.label == "-")

    let power = try engine.readings(2, "^", 3, "^", 2)
    #expect(power.map(\.value) == ["64", "512"])
}

@MainActor
@Test func journeyTreeIsTheSimplifiedEstree() throws {
    let engine = try GuideEngine(language: .en)
    let tree = try engine.journeyTree()
    #expect(tree.tag == "VariableDeclaration")
    #expect(tree.nodeCount == 7)
    #expect(tree.children.map(\.label) == ["total", "*"])
    #expect(tree.children[1].children[1].children.map(\.tag) == ["Literal", "Identifier"])
}

@Test func grammarSnippetHighlightsLikeTheGuide() {
    let snippet = CodeSnippet(guideGrammar: "S → \"a\" A | ε\nA → id")
    #expect(snippet.text == "S → \"a\" A | ε\nA → id")
    let kinds = snippet.segments.filter { $0.kind != nil }.map { "\($0.text):\($0.kind!)" }
    #expect(kinds == [
        "S:nonterminal", "→:punctuation", "\"a\":terminal", "A:nonterminal", "|:punctuation", "ε:punctuation",
        "A:nonterminal", "→:punctuation", "id:number",
    ])
}
