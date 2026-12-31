import Foundation
import JavaScriptCore
import Testing
@testable import ParsersCore
import LearnCore

// The traces behind the step-by-step figures. Each one is compared with another implementation of
// the same algorithm: the JavaScript engine, the chapter's code or the system regex.

// MARK: - Packrat

@MainActor
@Test func packratTraceCountsWhatTheEngineCounts() throws {
    let points = try GuideEngine(language: .en).packratCalls(upTo: 5)
    for point in points {
        #expect(PackratTrace(point.src, usesMemory: true, language: .en).bodyCount == point.memo, "\(point.src)")
        #expect(PackratTrace(point.src, usesMemory: false, language: .en).bodyCount == point.naive, "\(point.src)")
        // The chapter's two formulas.
        let power = (0...point.depth).reduce(1) { n, _ in n * 3 }
        #expect(point.naive == 2 * power - 2 && point.memo == 2 * point.depth + 2)
    }
}

@Test func packratTraceAsksInTheOrderTheChapterTells() {
    typealias Cell = PackratTrace.Cell
    let trace = PackratTrace("(1)", usesMemory: true, language: .en)
    let (e0, t0, e1, t1) = (Cell(.expr, 0), Cell(.term, 0), Cell(.expr, 1), Cell(.term, 1))
    #expect(trace.steps.map(\.cell) == [e0, t0, e1, t1, t1, t1, t1, e1, t0, t0, t0, e0, e0])
    #expect(trace.steps.map(\.kind) == [.run, .run, .run, .run, .store, .recall, .recall, .store, .store, .recall, .recall, .store, .done])
    #expect(trace.answers == [e0: 3, t0: 3, e1: 2, t1: 2])
    #expect(trace.accepted && trace.bodyCount == 4 && trace.recallCount == 4)
}

@Test func withoutMemoryEachLevelAsksThreeTimesAsMuch() {
    let trace = PackratTrace("((1))", usesMemory: false, language: .pt)
    let runs = trace.runs(through: trace.steps.count - 1)
    #expect((0...2).map { runs[.init(.expr, $0)] } == [1, 3, 9])
    #expect((0...2).map { runs[.init(.term, $0)] } == [3, 9, 27])
    #expect(trace.bodyCount == 52)
    let callers = trace.callers(of: .init(.term, 1), through: trace.steps.count - 1)
    #expect(callers.map(\.count) == [9] && callers.first?.caller == .init(.expr, 1))
}

@Test func packratTraceHandlesOperatorsAndFailures() {
    #expect(PackratTrace("1+2", usesMemory: true, language: .en).bodyCount == 4)
    #expect(PackratTrace("1+(2-3)", usesMemory: true, language: .en).bodyCount == 8)
    #expect(!PackratTrace("(1", usesMemory: true, language: .en).accepted)
    #expect(!PackratTrace("1+", usesMemory: false, language: .en).accepted)
}

// MARK: - Greedy repetition

/// A PEG repetition is the possessive quantifier of regexes: the system's checks both readings.
@Test(arguments: GreedyStar.all)
func greedyStarReadsLikeTheSystemRegex(_ star: GreedyStar) throws {
    let backtracking = try NSRegularExpression(pattern: "\\A" + star.regex)
    let possessive = try NSRegularExpression(pattern: "\\A" + star.regex.replacingOccurrences(of: "*", with: "*+"))
    let alphabet = ["a", "b", "s"]
    var texts = [""]
    for _ in 0..<5 { texts += texts.flatMap { t in alphabet.map { t + $0 } } }
    for text in Set(texts) {
        func length(_ regex: NSRegularExpression) -> Int? {
            regex.firstMatch(in: text, range: NSRange(location: 0, length: text.count))?.range.length
        }
        #expect(star.matchLength(text, by: .regex) == length(backtracking), "\(star.regex) em \(text)")
        #expect(star.matchLength(text, by: .peg) == length(possessive), "\(star.peg) em \(text)")
    }
    #expect(star.matchLength("gatos", by: .peg) == nil)
}

@Test func bareStarNeverMatchesInAPEG() {
    for n in 0...6 {
        let text = String(repeating: "a", count: n)
        #expect(GreedyStar.bareStar.matchLength(text, by: .peg) == nil)
        #expect(GreedyStar.bareStar.matchLength(text, by: .regex) == (n == 0 ? nil : n))
    }
    #expect(GreedyStar.guarded.matchLength("aab", by: .peg) == 3)
}

// MARK: - Earley

@MainActor
@Test(arguments: ["n", "n + n", "n + n + n", "n + n + n + n", "n + + n", "n +", "+ n"])
func earleyTraceBuildsTheSetsOfTheEngine(_ source: String) throws {
    let run = try EngineEarley.run(source)
    let trace = EarleyTrace(grammar: .ambiguous, source: source, language: .en)
    #expect(trace.accepted == run.accepted)
    #expect(trace.sets.count == run.sets.count)
    for (mine, theirs) in zip(trace.sets, run.sets) {
        #expect(mine.map { "\($0.item) \($0.item.origin)" } == theirs.map { item in
            var parts = item.rhs
            parts.insert("•", at: item.dot)
            return "\(item.lhs) → \(parts.joined(separator: " ")) \(item.origin)"
        })
        for (a, b) in zip(mine, theirs) where a.item.isComplete { #expect(a.ways.count == b.ways, "\(a.item)") }
    }
}

/// The chapter says the number next to the final item counts splits, not trees.
@Test func theFinalItemCountsCutsNotTrees() {
    let ways = (1...5).map { n in
        let source = Array(repeating: "n", count: n).joined(separator: " + ")
        // Five operands go over the drawing's limit: the missing sets don't enter the count.
        let trace = EarleyTrace(grammar: .ambiguous, source: source, language: .en)
        return trace.sets.last?.first { trace.isFinal($0) && $0.item.rule.rhs.count == 3 }?.ways.count ?? 1
    }
    #expect(Array(ways.prefix(4)) == [1, 1, 2, 3])
    #expect((1...5).map(ParseForest.treeCount) == [1, 1, 2, 5, 14])
}

@Test func setsStaySmallWithoutAmbiguity() {
    func sizes(_ grammar: EarleyTrace.Grammar) -> [Int] {
        EarleyTrace(grammar: grammar, source: "n + n + n", language: .en).sets.map(\.count)
    }
    #expect(sizes(.ambiguous) == [2, 2, 3, 4, 4, 6])
    #expect(sizes(.unambiguous) == [2, 2, 1, 2, 1, 2])
}

/// Advancing because it is nullable and completing the empty one are the same derivation.
@Test func skippingAnEmptyCountsOnce() {
    for source in ["", "a", "b", "aa"] {
        let fixed = EarleyTrace(grammar: .nullable, source: source, advancesNullable: true, language: .en)
        let trees = source == "" ? 1 : source == "a" ? 2 : 1
        let final = fixed.sets.last!.first(where: fixed.isFinal)!
        #expect(final.ways.count == trees, "\(source)")
        #expect(source != "" || fixed.sets[0].allSatisfy { $0.ways.count == 1 })
    }
}

@Test func onlyTheFixedPredictionReadsTheEmptyInput() {
    func accepts(_ source: String, fixed: Bool) -> Bool {
        EarleyTrace(grammar: .nullable, source: source, advancesNullable: fixed, language: .en).accepted
    }
    #expect(!accepts("", fixed: false) && accepts("", fixed: true))
    for source in ["a", "b", "ab", "ba", "aa", "aba"] { #expect(accepts(source, fixed: true), "\(source)") }
    for source in ["bb", "aab", "abab"] { #expect(!accepts(source, fixed: true), "\(source)") }
}

/// Whoever is waiting, at the step that goes back to the origin, is exactly who advances in the next steps.
@Test func lookingBackNamesTheItemsThatAdvance() {
    let trace = EarleyTrace(grammar: .ambiguous, source: "n + n + n", language: .pt)
    for (i, step) in trace.steps.enumerated() where step.kind == .lookBack {
        let advanced = trace.steps.dropFirst(i + 1).prefix { $0.kind == .complete }
        #expect(advanced.count == step.waiting.count)
        #expect(advanced.flatMap(\.waiting) == step.waiting)
        #expect(step.waiting.allSatisfy { $0.set == step.origin })
    }
}

// MARK: - Forest

@MainActor
@Test(arguments: 1...6)
func forestPacksEveryTree(_ operands: Int) throws {
    let forest = ParseForest(operands: operands)
    let trees = forest.trees
    #expect(trees.count == ParseForest.treeCount(operands: operands))
    #expect(Set(trees.map(forest.text)).count == trees.count)
    #expect(forest.levels.flatMap { $0 }.count == forest.nodeCount)
    #expect(Set(trees.flatMap(\.keys)).count == forest.nodeCount)
    #expect(trees.allSatisfy { $0.count == 2 * operands - 1 })

    // One node per complete S in Earley, and one alternative per way of completing it.
    let source = Array(repeating: "n", count: operands).joined(separator: " + ")
    let run = try EngineEarley.run(source)
    for (end, set) in run.sets.enumerated() {
        for item in set where item.isComplete {
            #expect(item.ways == max(forest.cuts(of: .init(item.origin, end)).count, 1))
        }
    }
    #expect(run.sets.joined().filter(\.isComplete).count == forest.nodeCount)
}

@Test func forestNumbersInTheChapter() {
    let four = ParseForest(operands: 4)
    #expect(four.trees.count == 5 && four.nodeCount == 10)
    #expect(four.trees.reduce(0) { $0 + $1.count } == 35)
    #expect(four.levels.joined().filter { four.cuts(of: $0).count > 1 }.count == 3)
    #expect(ParseForest.treeCount(operands: 11) == 16_796 && ParseForest(operands: 11).nodeCount == 66)
    #expect((2...6).map { ParseForest(operands: $0).nodeCount } == [3, 6, 10, 15, 21])
}

@Test func choosingOneAlternativePerNodePicksATree() {
    let forest = ParseForest(operands: 4)
    #expect(forest.text(of: forest.tree(choosing: [:])) == "((n + n) + n) + n")
    #expect(forest.text(of: forest.tree(choosing: [forest.root: 0, .init(2, 7): 0])) == "n + (n + (n + n))")
    #expect(forest.text(of: forest.tree(choosing: [forest.root: 1])) == "(n + n) + (n + n)")
}

// MARK: - CYK

@Test func cykFillsTheTableOfTheChapter() {
    let table = CYKTable(words: ["n", "+", "n", "+", "n"])
    func row(_ length: Int) -> [[String]] { (0...(5 - length)).map { table.symbols(in: .init(start: $0, length: length)) } }
    #expect(row(1) == [["S"], ["O"], ["S"], ["O"], ["S"]])
    #expect(row(2) == [[], ["P"], [], ["P"]])
    #expect(row(3) == [["S"], [], ["S"]])
    #expect(row(4) == [[], ["P"]])
    #expect(row(5) == [["S"]])
    #expect(table.derivations(of: "S", in: table.root) == 2)
    let good = table.cuts(of: table.root).filter { !$0.rules.isEmpty }.map(\.left.length)
    #expect(table.cuts(of: table.root).count == 4 && good == [1, 3])
    #expect(table.cutCount == 20)
}

@Test func cykCountsTheSameTreesAsTheForest() {
    for n in 1...5 {
        let words = Array(repeating: ["n"], count: n).joined(separator: ["+"])
        let table = CYKTable(words: Array(words))
        #expect(table.derivations(of: "S", in: table.root) == ParseForest.treeCount(operands: n))
    }
    #expect(!CYKTable(words: ["n", "+"]).accepted)
}

// MARK: - GLR

@MainActor
private func glr(_ source: String, precedence: Bool = false) throws -> GLRTrace {
    let table = try GuideEngine(language: .en).automaton(GuideEngine.ambiguousSums)
    return GLRTrace(source, table: table, precedence: precedence, language: .en)
}

@MainActor
@Test func glrFollowsTheWalkOfTheChapter() throws {
    let trace = try glr("1 + 2 * 3")
    #expect(trace.table.stateCount == 7 && trace.table.conflicts.count == 4)
    #expect(trace.steps.map(\.kind) == [.start, .shift, .reduce, .shift, .shift, .reduce, .split, .reduce, .shift, .shift, .reduce, .reduce, .reduce, .pack, .accept])
    let split = try #require(trace.steps.first { $0.kind == .split })
    #expect(split.cells == [.init(state: 5, term: "*")])
    // After the `*`, a single node with two parents.
    let joined = trace.steps[8]
    let top = GLRTrace.Node(state: 4, position: 4)
    #expect(joined.tops == [top])
    #expect(Set(joined.edges.filter { $0.from == top }.map(\.to)) == [.init(state: 5, position: 3), .init(state: 1, position: 3)])
    #expect(joined.stacks.map { $0.map(\.state) } == [[0, 1, 3, 5, 4], [0, 1, 4]])
    #expect(Set(trace.trees) == ["(+ 1 (* 2 3))", "(* (+ 1 2) 3)"])
}

@MainActor
@Test func glrNeverSplitsWithoutAConflict() throws {
    #expect(try glr("1 + 2").steps.allSatisfy { $0.tops.count <= 1 && $0.kind != .split })
    let broken = try glr("1 + + 2")
    #expect(broken.trees.isEmpty && broken.steps.last?.kind == .reject)
}

/// With precedence only one tree is left, the same one the guide's Pratt builds; without it, one
/// per grouping.
@MainActor
@Test(arguments: ["1 + 2 * 3", "1 * 2 + 3", "1 + 2 + 3", "1 * 2 * 3", "1 + 2 * 3 + 4", "1 + 2 + 3 + 4"])
func precedenceLeavesTheTreePrattBuilds(_ source: String) throws {
    let engine = try GuideEngine(language: .en)
    let resolved = try glr(source, precedence: true)
    #expect(resolved.steps.allSatisfy { $0.kind != .split && $0.kind != .pack })
    func text(_ tree: GuideTree) -> String {
        tree.children.isEmpty ? tree.label : "(\(tree.label) \(tree.children.map(text).joined(separator: " ")))"
    }
    let pratt = try #require(engine.pratt(source).tree)
    #expect(resolved.trees == [text(pratt)])
    let all = try glr(source).trees
    #expect(Set(all).count == all.count)
    #expect(all.count == ParseForest.treeCount(operands: (GLRTrace.tokens(in: source).count + 1) / 2))
}

// MARK: - Incremental reparsing

@MainActor
private func reparse(_ old: String, _ new: String) throws -> IncrementalReparse {
    let table = try GuideEngine(language: .en).automaton(IncrementalReparse.grammar)
    #expect(table.conflicts.isEmpty)
    return try IncrementalReparse(old: old, new: new, table: table, language: .en)
}

private let calls = "f(1, 2); g(3); h(4 + 5);"

@MainActor
@Test func changingANumberRebuildsOnlyItsAncestors() throws {
    let run = try reparse(calls, "f(1, 2); g(30); h(4 + 5);")
    #expect(run.before.subtreeCount == 16 && run.after.subtreeCount == 16)
    #expect(run.rebuiltCount == 4 && run.reusedCount == 12)
    let whole = run.steps.filter { $0.kind == .reuse }.compactMap(\.candidate)
    #expect(whole.count == 3)
}

@MainActor
@Test func addingATermRedoesTheSumNobodyTouched() throws {
    let run = try reparse(calls, "f(1, 2); g(3); h(4 + 5 + 6);")
    #expect(run.after.subtreeCount == 18 && run.rebuiltCount == 6 && run.reusedCount == 12)
    let sum = try #require(run.before.children[2].children[0].children.last)
    let asked = try #require(run.steps.first { $0.candidate == sum.id })
    #expect(asked.kind == .open && asked.sameText == .yes && asked.sameNext == .no)
}

@MainActor
@Test func anOpenCommentLeavesNothingToReuse() throws {
    let run = try reparse(calls, "/*" + calls)
    #expect(run.reusedCount == 0 && run.newTokens.isEmpty && run.after.children.isEmpty)
    #expect(run.steps.last?.message.contains("never closes") == true)
    for blank in ["", "  ", "/* " + calls + " */"] {
        #expect(try reparse(calls, blank).steps.last?.message.contains("no token at all") == true)
    }
}

/// What makes reparsing correct: the tree it builds is the same as that of a parse from scratch.
@MainActor
@Test(arguments: [
    "f(1, 2); g(30); h(4 + 5);", "f(1, 2); h(4 + 5);", "f(1, 2); g(3); k(7); h(4 + 5);", "g(3); h(4 + 5);", "f(1, 2);",
    "f(1 + 9, 2); g(3); h(4 + 5);", "f(1, 2, 8); g(3); h(5);", "f(0, 1, 2); g(3); h(4 + 5);", "x(1); f(1, 2); g(3); h(4 + 5);", calls,
])
func incrementalAgreesWithAParseFromScratch(_ new: String) throws {
    let run = try reparse(calls, new)
    let scratch = try reparse(new, new)
    #expect(run.after.outline == scratch.before.outline)
    #expect(run.reusedCount + run.rebuiltCount == run.after.subtreeCount)
    #expect(Set(run.after.ids).count == run.after.subtreeCount)
    #expect(run.steps.last?.reused == Set(run.after.ids).intersection(run.before.ids))
    #expect(scratch.rebuiltCount == 0 || new != calls)
}

@MainActor
@Test func incrementalRejectsBrokenText() {
    #expect(throws: IncrementalReparse.Failure.self) { try reparse(calls, "f(1, 2; g(3);") }
    #expect(throws: IncrementalReparse.Failure.self) { try reparse(calls, "f(1, 2)") }
    #expect(throws: IncrementalReparse.Failure.self) { try reparse(calls, "f(1, 2) @") }
}

// MARK: - Panic mode

@Test func theSyncSetDecidesWhatOneMissingSemicolonCosts() {
    let source = "let a = 1 + let b = 2; print a b; print b;"
    func run(_ sync: Set<String>) -> PanicModeTrace { PanicModeTrace(source, sync: sync, language: .pt) }
    let full = run([";", "let", "print"])
    #expect(full.errors == [12, 31] && full.statements.count == 2 && full.undeclared.isEmpty)
    let semicolon = run([";"])
    #expect(semicolon.errors == [12, 31] && semicolon.statements.count == 1 && semicolon.undeclared == ["b"])
    let empty = run([])
    #expect(empty.errors == [12] && empty.statements.isEmpty)
    #expect(run(["let", "print"]).statements.count == 2)
}

@Test(arguments: [
    "let a = 1 + let b = 2; print a b; print b;", "let a = 1;\nlet b = ;\nprint a + b\nprint (a;\nlet c = a + 2;",
    "let x = 1 let y = 2; print y;", "", ";;", "x = 1; print 2;", "print (1 + 2) - x;", "let let let", "print",
])
func panicModeAgreesWithTheExercise(_ source: String) async throws {
    let exercise = try #require(try ExerciseBook.load(from: ResourceLocator.directory(for: .pt)).exercises.first { $0.id == "panico" })
    let trace = PanicModeTrace(source, sync: Set(PanicModeTrace.candidates), language: .pt)
    let runner = ExerciseRunner(sources: try RuntimeSources.load(for: .pt), language: .pt)
    let result = await runner.trace(code: exercise.solution, exercise: exercise, input: source)
    #expect(result.marks == trace.errors)
    #expect(result.got?.contains("ok: \(trace.statements.count)") == true, "\(result.got ?? "")")
}

// MARK: - Red and green trees, indentation

@Test func theGreenTreeSurvivesASpaceBeforeIt() {
    let before = RedGreen.file(leadingSpaces: 0)
    let after = RedGreen.file(leadingSpaces: 3)
    #expect(before.children.last === after.children.last)
    #expect(RedGreen.sum.width == 5)
    #expect(RedGreen.sum.children[0] === RedGreen.sum.children[4])
    func names(_ file: GreenNode) -> [Int] { RedGreen.red(file).filter { $0.green.kind != .file && $0.green.kind != .sum }.map(\.start) }
    #expect(names(before) == [0, 1, 2, 3, 4])
    #expect(names(after) == [0, 3, 4, 5, 6, 7])
}

/// The outputs are those of Python 3's `tokenize` module for the same lines.
@Test func indentStackMatchesPython() {
    func read(_ indents: [Int]) -> IndentStack {
        IndentStack(zip(IndentStack.sample, indents).map { .init(id: $0.id, text: $0.text, indent: $1) })
    }
    let sample = read([0, 4, 4, 8, 0])
    #expect(sample.readings.map(\.marks) == [[], [.indent], [], [.indent], [.dedent, .dedent]])
    #expect(sample.readings.map(\.stack) == [[0], [0, 4], [0, 4], [0, 4, 8], [0]])
    #expect(sample.atEnd == 0)
    let broken = read([0, 4, 4, 8, 2])
    #expect(broken.readings.last?.isError == true && broken.readings.count == 5)
    #expect(read([0, 4, 4, 8, 4]).atEnd == 1)
}

// MARK: - Combinators

/// Runs the code blocks of the combinators chapter in JavaScriptCore.
private func runCombinators(_ language: AppLanguage, _ script: String, editing: (String) -> String = { $0 }) throws -> (value: String?, failure: String?) {
    let guide = try Guide.load(from: ResourceLocator.directory(for: language))
    let blocks = try #require(guide.chapter(id: "combinadores")).blocks.compactMap { if case .code(let snippet) = $0 { editing(snippet.text) } else { nil } }
    let context = try #require(JSContext())
    var failure: String?
    context.exceptionHandler = { _, error in failure = error?.toString() }
    context.setObject(blocks, forKeyedSubscript: "blocks" as NSString)
    let value = context.evaluateScript(script)
    return (value?.toString(), failure)
}

/// A block's `const` doesn't reach the next one when each runs separately; `var` does.
private func global(_ code: String) -> String {
    code.replacingOccurrences(of: "(?m)^const ", with: "var ", options: .regularExpression)
}

/// The figure redraws the program in Swift; here the chapter's JavaScript, with each piece wrapped
/// to record the calls, has to make the same ones, in the same order.
@MainActor
@Test(arguments: AppLanguage.allCases, ["1+2*3", "(1+2)*3", "1+", "7", "2*(3", ")", "", "1 + 2", "1+ 2", " 1"])
func combinatorTraceMakesTheCallsOfTheChapter(_ language: AppLanguage, _ source: String) throws {
    let run = try runCombinators(language, """
    const evaluate = eval, log = [];
    const watched = (label, p) => (inp, pos) => {
      const at = log.push(null) - 1;
      const r = p(inp, pos);
      log[at] = [label, pos, r ? r.pos : "null", r ? JSON.stringify(r.value) : ""].join(" ");
      return r;
    };
    evaluate(blocks[0]);
    evaluate(blocks[1]);
    number = watched("number", number);
    for (const name of ["seq", "choice", "many", "map", "lazy"]) {
      const make = globalThis[name];
      globalThis[name] = (...args) => watched(name, make(...args));
    }
    const makeToken = token;
    token = (t) => watched(JSON.stringify(t), makeToken(t));
    evaluate(blocks[2]);
    expr(\(GuideEngine.literal(source)), 0);
    log.join("\\n");
    """, editing: global)
    #expect(run.failure == nil)
    let trace = CombinatorTrace(source, language: language)
    #expect(trace.calls.map { call in
        let value = call.result?.value.description.replacingOccurrences(of: ", ", with: ",") ?? ""
        return "\(call.label) \(call.position) \(call.result.map { "\($0.end)" } ?? "null") \(value)"
    }.joined(separator: "\n") == run.value)
}

@Test(arguments: AppLanguage.allCases)
func theOtherCombinatorsReturnWhatTheChapterSays(_ language: AppLanguage) throws {
    let run = try runCombinators(language, """
    blocks.forEach((b) => (0, eval)(b));
    const show = (r) => (r ? JSON.stringify(r.value) + "@" + r.pos : "null");
    const list = sepBy(number, token(","));
    [expr("1+2*3", 0), expr("1+", 0), list("1,2,3", 0), list("", 0), chainl1(factor, token("*"))("2*3*4", 0), text("3:abc", 0), text("3:ab", 0)].map(show).join(" ");
    """, editing: global)
    #expect(run.failure == nil)
    #expect(run.value == #"["+",1,["*",2,3]]@5 1@1 [1,2,3]@5 []@0 ["*",["*",2,3],4]@5 "abc"@5 null"#)
}

/// Without `lazy`, `factor` reads `expr` before it exists.
@Test(arguments: AppLanguage.allCases)
func theGrammarCannotBeBuiltWithoutLazy(_ language: AppLanguage) throws {
    let script = "new Function(blocks.slice(0, 3).join('\\n') + '\\nreturn String(expr(\"1\", 0) !== null);')()"
    #expect(try runCombinators(language, script).value == "true")
    let broken = try runCombinators(language, script) { $0.replacingOccurrences(of: "lazy(() => expr)", with: "expr") }
    #expect(broken.failure?.hasPrefix("ReferenceError") == true)
}
