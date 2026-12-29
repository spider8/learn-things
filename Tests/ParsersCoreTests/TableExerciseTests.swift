import Foundation
import Testing
@testable import ParsersCore
import LearnCore

/// Os exercícios de "Tabelas e autômatos" pedem ao aluno a mesma conta que as figuras fazem. O esperado
/// de cada teste sai aqui do motor da figura, e não da solução.
private func exercise(_ id: String, _ language: AppLanguage) throws -> Exercise {
    try #require(try ExerciseBook.load(from: ResourceLocator.directory(for: language)).exercise(id: id))
}

private func list(_ items: [String]) -> String { "[" + items.joined(separator: ", ") + "]" }
private func quoted(_ text: String) -> String { "\"\(text)\"" }

private func expect(_ test: ExerciseTest, value: String, _ id: String) {
    #expect(!test.reject && test.expectedShort == value, "\(id): \(test.input)")
}

private func expect(_ test: ExerciseTest, errorAt position: Int, _ id: String) {
    #expect(test.reject && test.pos == position, "\(id): \(test.input)")
}

/// Os símbolos de um texto e onde cada um começa; `num` é uma palavra só.
private func symbols(_ text: String) -> [(text: String, at: Int)] {
    text.matches(of: /num|\S/).map { (String($0.output), text.distance(from: text.startIndex, to: $0.range.lowerBound)) }
}

@Test(arguments: AppLanguage.allCases)
func maximalMunchExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    for test in try exercise("lexer-maximo", language).tests {
        let last = try #require(MunchLexer.trace(test.input).last ?? MunchLexer.trace(" ").last)
        let chars = Array(test.input)
        if last.kind == .error {
            expect(test, errorAt: last.from, "lexer-maximo")
        } else {
            expect(test, value: list(last.tokens.map { quoted("\($0.kind):\(String(chars[$0.range]))") }), "lexer-maximo")
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func firstFollowExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    let field = language.t("nullable", "anulavel")
    func words(_ set: Set<String>) -> JSONValue { .string(set.sorted().joined(separator: " ")) }
    for test in try exercise("first-follow", language).tests {
        let sets = FirstFollow(ContextFreeGrammar(test.input.replacing("\n", with: " ").replacing(";", with: "\n")))
        let names = sets.grammar.nonterminals
        func column(_ of: [String: Set<String>]) -> JSONValue { .object(Dictionary(uniqueKeysWithValues: names.map { ($0, words(of[$0] ?? [])) })) }
        #expect(test.output == .object(["first": column(sets.first), "follow": column(sets.follow), field: words(sets.nullable)]), "\(test.input)")
    }
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func ll1ExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    for test in try exercise("ll1-laco", language).tests {
        let trace = try engine.ll1Trace(test.input), last = try #require(trace.steps.last)
        if trace.ok {
            // O motor conta as produções do 0, e o enunciado, do 1.
            expect(test, value: list(last.out.map { String($0 + 1) }), "ll1-laco")
        } else {
            expect(test, errorAt: trace.tokens[last.pos].start, "ll1-laco")
        }
    }
}

@Test(arguments: AppLanguage.allCases)
func closureExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    let automaton = LRAutomaton(.expression)
    for test in try exercise("lr-fecho", language).tests {
        let read = symbols(test.input), walk = automaton.walk(read.map(\.text))
        if let stuck = walk.stuckAt {
            expect(test, errorAt: read[stuck].at, "lr-fecho")
        } else {
            let items = automaton.states[walk.states.last!].items.sorted { ($0.rule, $0.dot) < ($1.rule, $1.dot) }
            expect(test, value: list(items.map { quoted(automaton.text(of: $0)) }), "lr-fecho")
        }
    }
}

@MainActor
@Test(arguments: AppLanguage.allCases)
func shiftReduceExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    func expression(_ tree: GuideTree) -> String {
        let children = tree.children
        guard children.count == 3 else { return children.first.map(expression) ?? tree.label }
        if children[0].label == "(" { return expression(children[1]) }
        return "(\(children[1].label) \(expression(children[0])) \(expression(children[2])))"
    }
    let engine = try GuideEngine(language: language)
    for test in try exercise("lr-laco", language).tests {
        let trace = try engine.lrTrace(test.input), last = try #require(trace.steps.last)
        if trace.ok {
            expect(test, value: quoted(expression(try #require(last.roots.first))), "lr-laco")
        } else {
            expect(test, errorAt: trace.tokens[last.pos].start, "lr-laco")
        }
    }
}

/// O rastro da figura lê um caractere por token: cada número entra como um algarismo só, e a posição
/// final volta a contar todos.
@Test(arguments: AppLanguage.allCases)
func packratExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    let field = language.t("bodies", "corpos")
    for test in try exercise("packrat", language).tests {
        let words = test.input.matches(of: /[0-9]+|./).map { String($0.output) }
        let trace = PackratTrace(words.map { $0.prefix(1) }.joined(), usesMemory: true, language: language)
        func end(_ rule: PackratTrace.Rule) -> String {
            guard case .some(.some(let end)) = trace.answers[PackratTrace.Cell(rule, 0)] else { return "null" }
            return String(words.prefix(end).joined().count)
        }
        expect(test, value: "{ expr: \(end(.expr)), term: \(end(.term)), \(field): \(trace.bodyCount) }", "packrat")
    }
}

/// `EngineEarley`, e não `EarleyTrace`, que corta a entrada na sétima palavra. `FigureTraceTests` garante que
/// os dois concordam.
@MainActor
@Test(arguments: AppLanguage.allCases)
func earleyExerciseAgreesWithTheFigure(_ language: AppLanguage) throws {
    for test in try exercise("earley", language).tests {
        let words = symbols(test.input), run = try EngineEarley.run(words.map(\.text).joined(separator: " "))
        if run.accepted {
            expect(test, value: list(run.sets.map { String($0.count) }), "earley")
        } else if let empty = run.sets.firstIndex(where: \.isEmpty) {
            expect(test, errorAt: words[empty - 1].at, "earley")
        } else {
            expect(test, errorAt: test.input.count, "earley")
        }
    }
}

/// A tabela que o aluno recebe pronta é a da figura, célula por célula.
@MainActor
@Test(arguments: AppLanguage.allCases)
func preludesCarryTheTablesOfTheFigures(_ language: AppLanguage) throws {
    let tables = try #require(try GuideEngine(language: language).slrTables())
    let prelude = try #require(try exercise("lr-laco", language).prelude)
    let rows = prelude.matches(of: /'(\d+ +[^'\n]*[^ '\n])'/).map { $0.output.1.split(separator: " ").map(String.init) }
    #expect(rows.count == 12)
    for (state, row) in rows.enumerated() {
        let actions = ["num", "+", "*", "(", ")", "$"].map { tables.action[state][$0]?.label ?? "." }
        let gotos = ["E", "T", "F"].map { tables.goto[state][$0].map(String.init) ?? "." }
        #expect(row == [String(state)] + actions + gotos)
    }

    let grammar = try #require(try GuideEngine(language: language).ll1Grammar())
    let source = try #require(try exercise("ll1-laco", language).prelude)
    let lines = source.matches(of: /"(\w'?)": +\{([^}]+)\}/)
    #expect(lines.map { String($0.output.1) } == ["E", "E'", "T", "T'", "F"])
    for row in lines {
        let cells = row.output.2.matches(of: /"([^"]+)": (\d)/)
        #expect(cells.count == ["num", "+", "*", "(", ")", "$"].count { grammar.rule(at: String(row.output.1), $0) != nil })
        for cell in cells {
            let number = Int(cell.output.2)! - 1
            #expect(grammar.rule(at: String(row.output.1), String(cell.output.1)) == grammar.rules[number])
        }
    }
}
