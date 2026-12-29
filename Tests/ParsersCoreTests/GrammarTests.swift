import Foundation
import Testing
@testable import ParsersCore
import LearnCore

@Test func ebnfParsesExerciseGrammar() throws {
    let rules = try EBNF.parse("(* sequência *)\nhora   = digito digito \":\" digito digito ;\ndigito = \"0\"..\"9\" ;", language: .pt)
    #expect(rules.map(\.name) == ["hora", "digito"])
    #expect(rules[0].expr == .sequence([.nonterminal("digito"), .nonterminal("digito"), .terminal(":"), .nonterminal("digito"), .nonterminal("digito")]))
    #expect(rules[1].expr == .range("0", "9"))
}

@Test func ebnfOperators() throws {
    let rules = try EBNF.parse("lista = \"[\" [ item { \",\" item } ] \"]\" | ? vazio ? ;", language: .pt)
    guard case .choice(let alts) = rules[0].expr else { Issue.record("esperava alternativa"); return }
    #expect(alts.count == 2)
    #expect(alts[1] == .special("vazio"))
    guard case .sequence(let seq) = alts[0], case .optional(.sequence(let inner)) = seq[1] else { Issue.record("forma errada"); return }
    #expect(inner[1] == .repetition(.sequence([.terminal(","), .nonterminal("item")])))
}

@Test func ebnfReportsErrors() {
    #expect(throws: EBNFError.self) { try EBNF.parse("a = b", language: .pt) }
    #expect(throws: EBNFError.self) { try EBNF.parse("a = \"x ;", language: .pt) }
}

@Test(arguments: AppLanguage.allCases)
func everyExerciseGrammarParses(_ language: AppLanguage) throws {
    let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
    for ex in book.exercises {
        let rules = try EBNF.parse(ex.grammar, language: language)
        #expect(!rules.isEmpty, "\(language):\(ex.id)")
        for rule in rules {
            let d = Railroad.diagram(for: rule.expr)
            #expect(d.size.width > 0 && d.size.height > 0)
            #expect(d.boxes.allSatisfy { $0.rect.minX >= 0 && $0.rect.maxX <= d.size.width && $0.rect.minY >= 0 && $0.rect.maxY <= d.size.height }, "\(language):\(ex.id).\(rule.name)")
        }
    }
}

@Test func longSequencesWrap() throws {
    let rules = try EBNF.parse("r = " + (1...30).map { "\"tok\($0)\"" }.joined(separator: " ") + " ;", language: .pt)
    let d = Railroad.diagram(for: rules[0].expr, maxWidth: 400)
    #expect(d.size.width <= 440)
    #expect(d.boxes.count == 30)
}

/// O painel do exercício tem uns 280 pt, e o desenho ainda se lê reduzido a 5/6.
@Test(arguments: AppLanguage.allCases)
func exerciseDiagramsFitTheInspector(_ language: AppLanguage) throws {
    let book = try ExerciseBook.load(from: ResourceLocator.directory(for: language))
    for ex in book.exercises {
        for rule in try EBNF.parse(ex.grammar, language: language) {
            let d = Railroad.diagram(for: rule.expr, maxWidth: 300)
            #expect(d.size.width <= 336, "\(language):\(ex.id).\(rule.name)")
            #expect(d.boxes.count == Railroad.diagram(for: rule.expr, maxWidth: 5000).boxes.count)
            #expect(d.boxes.allSatisfy { $0.rect.minX >= 0 && $0.rect.maxX <= d.size.width && $0.rect.minY >= 0 && $0.rect.maxY <= d.size.height }, "\(language):\(ex.id).\(rule.name)")
            for (k, a) in d.boxes.enumerated() {
                #expect(d.boxes.dropFirst(k + 1).allSatisfy { !$0.rect.intersects(a.rect) }, "\(language):\(ex.id).\(rule.name)")
            }
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func calcGrammarIsLeftRecursiveInExprAndTerm(_ language: AppLanguage) throws {
    let analysis = try GrammarAnalysis(source: CalcGrammar.source(for: language), language: language)
    #expect(analysis.rules.count == 6)
    #expect(analysis.leftRecursive == ["expr", language.t("term", "termo")])
    #expect(analysis.descentLoop == ["expr", "expr"])
    #expect(analysis.undefined.isEmpty)
    #expect(analysis.unreachable.isEmpty)
}

@Test func leftRecursionThroughNullablePrefixAndIndirection() throws {
    let indirect = try GrammarAnalysis(source: "a = b \"x\" ; b = [ \"y\" ] a | \"z\" ;", language: .pt)
    #expect(indirect.leftRecursive == ["a", "b"])
    let loop = try GrammarAnalysis(source: "lista = item { \",\" item } ; item = \"n\" ; solta = \"s\" ; ", language: .pt)
    #expect(loop.leftRecursive.isEmpty)
    #expect(loop.unreachable == ["solta"])
    #expect(try GrammarAnalysis(source: "a = b ;", language: .pt).undefined == ["b"])
}

@Test func grammarErrorsPointAtWhatIsMissing() throws {
    func failure(_ source: String) throws -> (message: String, line: Int) {
        do {
            _ = try EBNF.parse(source, language: .pt)
        } catch let error as EBNFError {
            return (error.message, source.prefix(error.offset).count(where: \.isNewline) + 1)
        }
        throw CancellationError()
    }
    // O `;` que falta é do fim da regra de cima, e não do nome que começa a de baixo.
    #expect(try failure("a = \"x\"\nb = \"y\" ;") == ("faltou ;", 1))
    #expect(try failure("a = b\n\n(* fim *)\nb = \"y\" ;") == ("faltou ;", 1))
    #expect(try failure("a = \"x\"\n\n") == ("faltou ;", 1))
    #expect(try failure("a = ( \"x\"\nb = \"y\" ;") == ("faltou )", 1))
    // A aspa aberta fica na linha dela, mesmo com outra aspa mais adiante.
    #expect(try failure("a = \"x ;\n") == ("texto sem fim", 1))
    #expect(try failure("a = \"x ;\nb = \"y\" ;") == ("texto sem fim", 1))
    #expect(try failure("a = ? algo ;\n") == ("? texto ? sem fim", 1))
    #expect(try failure("a = \"x\" ;\n(* sem fim") == ("comentário sem fim", 2))
    #expect(try failure("a = b (* sem fim ;\nb = \"y\" ;") == ("comentário sem fim", 1))
}

@Test func analysisWarnsWhatDescentCannotRun() throws {
    func analysis(_ source: String) throws -> GrammarAnalysis { try GrammarAnalysis(source: source, language: .pt) }
    #expect(try analysis("").problemCount == 1)
    #expect(try analysis("(* nada *)").problemCount == 1)

    let twice = try analysis("expr = \"a\" ; expr = \"b\" ;")
    #expect(twice.duplicated == ["expr"])
    #expect(twice.problemCount == 1)

    #expect(try analysis("a = { [ \"a\" ] } ;").emptyLoops == ["a"])
    #expect(try analysis("a = \"x\" { b } ; b = [ \"y\" ] ;").emptyLoops == ["a"])
    #expect(try analysis("a = { \"x\" [ \"y\" ] } ;").problemCount == 0)
}

@Test func analysisFindsTheRuleThatGroupsBothWays() throws {
    func ambiguous(_ source: String) throws -> [String] { try GrammarAnalysis(source: source, language: .pt).ambiguous }
    #expect(try ambiguous("expr = expr \"+\" expr | numero ; numero = \"0\"..\"9\" ;") == ["expr"])
    #expect(try ambiguous("expr = expr ( \"+\" | \"*\" ) expr | \"(\" expr \")\" | \"n\" ;") == ["expr"])
    #expect(try ambiguous("e = \"-\" e | e \"!\" | \"n\" ;") == ["e"])
    // Recursão de um lado só agrupa de um jeito só.
    #expect(try ambiguous("e = e \"+\" t | t ; t = \"n\" \"^\" t | \"n\" ;") == [])
    // Sem um caso que termine não há árvore, quanto mais duas.
    #expect(try ambiguous("e = e \"+\" e ;") == [])
}

@Test func analysisFindsRulesNoTextSatisfies() throws {
    func analysis(_ source: String) throws -> GrammarAnalysis { try GrammarAnalysis(source: source, language: .pt) }
    #expect(try analysis("a = \"(\" a \")\" ;").endless == ["a"])
    #expect(try analysis("a = \"(\" b \")\" ; b = \"[\" a \"]\" ;").endless == ["a", "b"])
    #expect(try analysis("a = \"(\" [ a ] \")\" ;").endless == [])
    #expect(try analysis("a = \"(\" a \")\" | \"x\" ;").problemCount == 0)

    #expect(try analysis("a = \"9\"..\"0\" ;").badRanges == ["a"])
    #expect(try analysis("a = \"x\" { \"ab\"..\"z\" } ;").badRanges == ["a"])
    #expect(try analysis("a = \"\"..\"z\" ;").badRanges == ["a"])
    #expect(try analysis("a = \"0\"..\"0\" | \"A\"..\"z\" | \"à\"..\"ÿ\" ;").problemCount == 0)
}

@Test func analysisFindsTheAlternativeAnotherOneCovers() throws {
    func covered(_ source: String) throws -> [String] { try GrammarAnalysis(source: source, language: .pt).coveredAlternatives }
    #expect(try covered("a = \"x\" | \"y\" | \"x\" ;") == ["a"])
    #expect(try covered("a = \"n\" { \"0\"..\"9\" | \"5\" } ;") == ["a"])
    #expect(try covered("a = \"3\"..\"5\" | \"0\"..\"9\" ;") == ["a"])
    // Numa gramática a ordem não conta: aqui cada alternativa lê um texto que a outra não lê.
    #expect(try covered("a = \"<\" | \"<\" \"=\" ;") == [])
    #expect(try covered("a = \"0\"..\"5\" | \"3\"..\"9\" ;") == [])
}

/// As gramáticas do curso não podem ganhar um aviso falso.
@Test(arguments: AppLanguage.allCases)
func courseGrammarsRaiseNoFalseWarning(_ language: AppLanguage) throws {
    #expect(try GrammarAnalysis(source: CalcGrammar.source(for: language), language: language).problemCount == 1)
    for ex in try ExerciseBook.load(from: ResourceLocator.directory(for: language)).exercises {
        let analysis = try GrammarAnalysis(source: ex.grammar, language: language)
        #expect(analysis.duplicated == [] && analysis.emptyLoops == [] && analysis.ambiguous == [], "\(language):\(ex.id)")
        #expect(analysis.endless == [] && analysis.badRanges == [] && analysis.coveredAlternatives == [], "\(language):\(ex.id)")
        #expect(analysis.undefined == [], "\(language):\(ex.id)")
    }
}

/// O conserto que a tela mostra usa as regras do aluno, e a gramática dele passa a não ter aviso.
@Test(arguments: AppLanguage.allCases)
func leftRecursionIsRewrittenFromTheRulesOnScreen(_ language: AppLanguage) throws {
    let analysis = try GrammarAnalysis(source: CalcGrammar.source(for: language), language: language)
    let term = language.t("term", "termo"), unary = language.t("unary", "unario")
    #expect(analysis.withRepetition.map(\.name) == ["expr", term])
    #expect(analysis.withRepetition.map(\.expr.ebnf) == [
        "\(term) { ( \"+\" | \"-\" ) \(term) }", "\(unary) { ( \"*\" | \"/\" ) \(unary) }",
    ])
    let fixed = analysis.rules.map { rule in analysis.withRepetition.first { $0.name == rule.name } ?? rule }
    #expect(GrammarAnalysis(rules: fixed).problemCount == 0)
}

@Test func onlyADirectLeftRecursionIsRewritten() throws {
    func rewritten(_ source: String) throws -> [String] {
        try GrammarAnalysis(source: source, language: .pt).withRepetition.map { "\($0.name) = \($0.expr.ebnf)" }
    }
    #expect(try rewritten("e = e \"+\" t | e \"-\" t | t | \"x\" ; t = \"n\" ;") == ["e = ( t | \"x\" ) { \"+\" t | \"-\" t }"])
    #expect(try rewritten("a = b \"x\" | \"y\" ; b = a \"z\" ;") == [])
    #expect(try rewritten("a = a [ \"x\" ] | \"y\" ;") == [])
    #expect(try rewritten("a = a \"x\" ;") == [])
    #expect(try rewritten("e = e \"+\" e | \"n\" ;") == [])
}

@Test(arguments: AppLanguage.allCases)
func aRuleWrittenBackInEBNFIsTheSameRule(_ language: AppLanguage) throws {
    for ex in try ExerciseBook.load(from: ResourceLocator.directory(for: language)).exercises {
        for rule in try EBNF.parse(ex.grammar, language: language) {
            let again = try EBNF.parse("\(rule.name) = \(rule.expr.ebnf) ;", language: language)
            #expect(again.first?.expr == rule.expr, "\(language):\(ex.id).\(rule.name)")
        }
    }
}
