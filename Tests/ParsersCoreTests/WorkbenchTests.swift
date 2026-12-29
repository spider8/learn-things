import Foundation
import Testing
@testable import ParsersCore
import LearnCore

private let source = "2 * (3 + 4) - 10 / 5"

@Test(arguments: Workbench.Technique.allCases)
func everyTechniqueBuildsTheSameTree(_ technique: Workbench.Technique) throws {
    let run = Workbench.run(source, options: .init(technique: technique, language: .en))
    #expect(run.error == nil)
    #expect(run.value == 12)
    #expect(run.depth == 4)
    #expect(run.nodes.count == 9)
    let last = try #require(run.events.last)
    #expect(run.sExpression(at: last) == "(− (* 2 (+ 3 4)) (/ 10 5))")
}

@Test func topDownCreatesTheOperatorBeforeItsRightSide() throws {
    let pratt = Workbench.run("1 + 2", options: .init(technique: .pratt, language: .en))
    let consumedPlus = try #require(pratt.events.first { $0.advancesToken && $0.consumed == 2 })
    #expect(pratt.sExpression(at: consumedPlus) == "(+ 1 ?)")

    let lr = Workbench.run("1 + 2", options: .init(technique: .shiftReduce, language: .en))
    let shiftedPlus = try #require(lr.events.first { $0.advancesToken && $0.consumed == 2 })
    #expect(lr.sExpression(at: shiftedPlus) == "1")
    #expect(lr.roots(at: try #require(lr.events.last)).count == 1)
}

@Test(arguments: Workbench.Technique.allCases)
func powerAssociativityIsAChoice(_ technique: Workbench.Technique) throws {
    let right = Workbench.run("2 ^ 3 ^ 2", options: .init(technique: technique, powerAssociatesRight: true, language: .en))
    let left = Workbench.run("2 ^ 3 ^ 2", options: .init(technique: technique, powerAssociatesRight: false, language: .en))
    #expect(right.value == 512)
    #expect(left.value == 64)
    #expect(Workbench.run("-2 ^ 2", options: .init(technique: technique, language: .en)).value == -4)
    #expect(Workbench.run("-2 * 3 - -1", options: .init(technique: technique, language: .en)).value == -5)
}

@Test(arguments: AppLanguage.allCases)
func prattDecisionsMatchTheDesign(_ language: AppLanguage) throws {
    let run = Workbench.run("1 + 2 * 3", options: .init(technique: .pratt, language: language))
    let decisions = run.events.compactMap(\.decision)
    #expect(decisions.first?.text(for: language) == language.t("+ 10 ≥ 0 → descends with 11", "+ 10 ≥ 0 → desce com 11"))
    #expect(decisions.contains { $0.text(for: language) == language.t("* 20 ≥ 11 → descends with 21", "* 20 ≥ 11 → desce com 21") })
    let fourth = run.events[3]
    #expect(fourth.stack == ["expr(0)", "expr(11)"])
    #expect(run.sExpression(at: fourth) == "(+ 1 (* 2 ?))")
}

@Test(arguments: Workbench.Technique.allCases)
func errorsPointAtTheToken(_ technique: Workbench.Technique) throws {
    let run = Workbench.run("1 + * 2", options: .init(technique: technique, language: .en))
    #expect(run.error?.at == 4)
    #expect(run.root == nil)
    #expect(run.events.last?.isError == true)
    #expect(Workbench.run("(1 + 2", options: .init(technique: technique, language: .en)).error?.message.contains("“)”") == true)
    #expect(Workbench.run("1 2", options: .init(technique: technique, language: .en)).error != nil)
}

@Test(arguments: AppLanguage.allCases)
func leftRecursiveGrammarMakesTheDescentLoop(_ language: AppLanguage) {
    let run = Workbench.run(source, options: .init(technique: .descent, descentLoop: ["expr", "expr"], language: language))
    #expect(run.error?.message.contains(language.t("left recursion in expr", "recursão à esquerda em expr")) == true)
    #expect(run.events.dropLast().last?.stack.count == 6)
    #expect(Workbench.run(source, options: .init(technique: .pratt, descentLoop: ["expr", "expr"], language: language)).value == 12)
}

/// Corrigir só `expr` não basta: a descida entra no laço de `termo`, que o aviso da bancada aponta.
@Test func theDescentLoopsInTheRuleTheNoticeNames() throws {
    let analysis = try GrammarAnalysis(source: """
    expr = termo { "+" termo } ;
    termo = termo "*" numero | numero ;
    numero = "0".."9" ;
    """, language: .pt)
    #expect(analysis.descentLoop == ["expr", "termo", "termo"])
    let run = Workbench.run(source, options: .init(technique: .descent, descentLoop: analysis.descentLoop, language: .pt))
    #expect(run.error?.message.contains("recursão à esquerda em termo") == true)
    #expect(run.events.first?.message == "expr() começa chamando termo(), como manda a regra")
    #expect(run.events.dropLast().last?.stack == ["expr()"] + Array(repeating: "termo()", count: 6))
}

@Test func theDescentLoopFollowsIndirectRecursion() throws {
    func loop(_ source: String) throws -> [String] { try GrammarAnalysis(source: source, language: .pt).descentLoop }
    #expect(try loop("a = b \"x\" ; b = a | \"z\" ;") == ["a", "b", "a"])
    // A recursão só começa depois de um "(" lido: a descida entra na regra, e não em laço no início.
    #expect(try loop("a = \"(\" b \")\" ; b = b \"x\" | \"z\" ;") == [])
    #expect(try loop("a = \"n\" { \",\" \"n\" } ;") == [])
    let run = Workbench.run("1", options: .init(technique: .descent, descentLoop: ["a", "b", "a"], language: .en))
    #expect(run.events.dropLast().last?.stack == ["a()", "b()", "a()", "b()", "a()", "b()"])
}

/// O `calc.gram` põe o menos acima da potência, e a descida chama as funções dele.
@Test(arguments: AppLanguage.allCases)
func theDescentFollowsCalcGram(_ language: AppLanguage) throws {
    let unary = language.t("unary", "unario"), power = language.t("power", "potencia")
    let run = Workbench.run("-2 ^ 2", options: .init(technique: .descent, language: language))
    let last = try #require(run.events.last)
    #expect(run.sExpression(at: last) == "(- (^ 2 2))")
    #expect(run.events.first?.stack == ["expr()", language.t("term()", "termo()"), "\(unary)()"])
    let names = try EBNF.parse(CalcGrammar.source(for: language), language: language).map(\.name)
    for event in run.events { #expect(event.stack.allSatisfy { names.contains(String($0.dropLast(2))) }) }
    let rules = try EBNF.parse(CalcGrammar.source(for: language), language: language)
    #expect(rules.first { $0.name == unary }?.expr.references == [unary, power])
}

@Test func everyTechniqueAgreesOnTheUnaryMinus() throws {
    for source in ["2 ^ -3 ^ 2", "- -2 ^ 2", "2 * -3 ^ 2 * 4", "-2 ^ -1", "2 ^ 3 ^ -1 ^ 2", "-(2 ^ 2) ^ 2"] {
        for right in [true, false] {
            let trees = try Workbench.Technique.allCases.map { technique in
                let run = Workbench.run(source, options: .init(technique: technique, powerAssociatesRight: right, language: .en))
                return run.sExpression(at: try #require(run.events.last))
            }
            #expect(Set(trees).count == 1, "\(source): \(trees)")
        }
    }
}

@Test func stepsByTokenAndByReduction() {
    let run = Workbench.run("1 + 2 * 3", options: .init(technique: .shiftReduce, language: .en))
    let byToken = run.steps(byToken: true)
    let byReduction = run.steps(byToken: false)
    #expect(byToken.dropLast().count == 5)
    #expect(byReduction.count == 6)
    #expect(byToken.last == run.events.last)
}

/// `1.2.3` virava um número só, sem valor, com a árvore dada como pronta.
@Test(arguments: Workbench.Technique.allCases)
func malformedNumberIsAnError(_ technique: Workbench.Technique) {
    func run(_ source: String) -> Workbench.Run { Workbench.run(source, options: .init(technique: technique, language: .pt)) }
    for (source, message, at) in [
        ("1.2.3", "número malformado em “.3”", 3), ("2 * 1.2.3 + 4", "número malformado em “.3”", 7),
        ("1.", "número malformado em “.”", 1), ("2 + .5", "número malformado em “.5”", 4),
    ] {
        let run = run(source)
        #expect(run.root == nil && run.error?.message == message && run.error?.at == at, "\(source): \(String(describing: run.error))")
    }
    #expect(run("1.25 * 2").value == 2.5)
    // Só os dígitos de 0 a 9 viram número: `²` passava e a árvore também ficava sem valor.
    #expect(run("2²").error != nil)
}

/// Numa soma comprida a raiz fica na ponta direita: a rolagem começa nela.
@Test func theLongTreeOpensAtItsRoot() throws {
    func tree(_ depth: Int) -> GuideTree {
        depth == 0 ? GuideTree(id: 0, label: "1", kind: "num")
            : GuideTree(id: 2 * depth, label: "+", kind: "op", children: [tree(depth - 1), GuideTree(id: 2 * depth - 1, label: "1", kind: "num")])
    }
    let layout = TreeLayout(roots: [tree(30)])
    let root = try #require(layout.rootX), viewport: CGFloat = 600
    #expect(layout.size.width > 2 * viewport)
    let start = TreeLayout.scrollAnchor(centering: root, content: layout.size.width, viewport: viewport) * (layout.size.width - viewport)
    #expect((start...(start + viewport)).contains(root))
    #expect(TreeLayout.scrollAnchor(centering: 40, content: 500, viewport: viewport) == 0.5)
}

/// Num erro não há raiz, mas a tela mostra as árvores que ficaram, e a profundidade é a delas.
@Test(arguments: Workbench.Technique.allCases)
func aFailedRunStillHasDepth(_ technique: Workbench.Technique) throws {
    let run = Workbench.run("1 + 2 * 3 )", options: .init(technique: technique, language: .en))
    #expect(run.root == nil)
    #expect(run.depth == 3)
}

@Test func hugeAndTinyValuesFitTheScreen() {
    #expect(Workbench.format(1234.5, language: .en) == "1234.5")
    #expect(Workbench.format(0, language: .en) == "0")
    #expect(Workbench.format(1e300, language: .en) == "1E300")
    #expect(Workbench.format(-2.5e-9, language: .en) == "-2.5E-9")
    #expect(Workbench.nodeValue(1.0 / 3, language: .en) == "≈0.33")
    #expect(Workbench.nodeValue(12, language: .en) == "= 12")
    #expect(Workbench.nodeValue(2e6, language: .en) == "= 2E6")
    #expect(Workbench.nodeValue(387420489, language: .pt) == "≈3.87E8")
    #expect(Workbench.format(1.5, language: .pt) == "1.5")
}

@Test func theNumbersUnderTheStepsAreSteps() {
    #expect(Workbench.ticks(1) == [1])
    #expect(Workbench.ticks(6) == [1, 2, 3, 4, 5, 6])
    #expect(Workbench.ticks(12) == [1, 3, 5, 7, 9, 12])
    for total in 2...400 {
        let ticks = Workbench.ticks(total)
        #expect(ticks.first == 1 && ticks.last == total && ticks.count <= 8, "\(total)")
        #expect(zip(ticks, ticks.dropFirst()).allSatisfy { $0 < $1 }, "\(total)")
    }
}

/// A leitura da árvore para na conta que não dá número, com as palavras do laboratório de precedência.
@Test func theReadingNamesWhatStoppedTheSum() {
    func reading(_ source: String) -> (text: String, result: String?) {
        let run = Workbench.run(source, options: .init(technique: .pratt, language: .pt))
        return (run.reading(.pt), run.result(.pt))
    }
    #expect(reading("2 * (3 + 4)").text == "Avaliar é subir das folhas para a raiz: 3 + 4 dá 7, 2 * 7 dá 14. O resultado é 14.")
    #expect(reading("7") == ("A árvore é uma folha só: o valor é 7.", "7"))
    #expect(reading("2 ^ 3 ^ 4 ^ 5") == ("Avaliar é subir das folhas para a raiz: 4 ^ 5 dá 1024, 3 ^ 1024 interrompe a conta: grande demais para mostrar.", "grande demais para mostrar"))
    #expect(reading("1 / 0 - 1") == ("Avaliar é subir das folhas para a raiz: 1 / 0 interrompe a conta: divisão por zero.", "divisão por zero"))
    #expect(!reading("1 / (1 / 0)").text.contains("∞"))
}
