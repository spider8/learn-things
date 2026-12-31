import Foundation
import LearnCore
import Testing
@testable import ParsersCore

// What the learner types into a figure: empty, too long, invalid and unusual. The GLR figure read
// the first seven tokens of `1+2+3+4+` and said "aceita". Here each figure reads everything the
// field kept, and its verdict matches that of another calculation.

/// A sequence of texts that is always the same, from the given letters, from empty to well past any cap.
private func typed(_ alphabet: String, _ count: Int = 400) -> [String] {
    var seed: UInt64 = 0x2545_F491
    func next(_ bound: Int) -> Int {
        seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
        return Int(seed % UInt64(bound))
    }
    let letters = Array(alphabet)
    let odd = ["", " ", "\n", "$", "1$", "1 $ 2", "n$", "é", "٣", "1+٣", "👩‍👩‍👧", "1 + 👩‍👩‍👧", "E", "S", "num", "•", "<b>1</b>", "&amp;", "0", "007", String(repeating: "9", count: 90), String(repeating: "(", count: 90)]
    return odd + (0..<count).map { _ in String((0..<next(26)).map { _ in letters[next(letters.count)] }) }
}

/// A sum and a product of numbers, in the grammar `E → E + E | E * E | num`: how many trees,
/// counted by the splits.
private func trees(_ tokens: [String], isNumber: (String) -> Bool, operators: Set<String>) -> Int {
    guard tokens.count % 2 == 1 else { return 0 }
    for (i, token) in tokens.enumerated() where i % 2 == 0 ? !isNumber(token) : !operators.contains(token) { return 0 }
    return ParseForest.treeCount(operands: (tokens.count + 1) / 2)
}

private func isDigits(_ text: String) -> Bool { !text.isEmpty && text.allSatisfy { ("0"..."9").contains($0) } }

@Test func theFieldKeepsWhatTheFigureReads() {
    #expect(EarleyTrace.limit.kept("n + n + n + n + n") == "n + n + n + n ")
    #expect(EarleyTrace.limit.kept("n + n") == "n + n")
    #expect(GLRTrace.limit.kept("1+2+3+4+") == "1+2+3+4" && GLRTrace.limit.kept("1+2+3+4 5") == "1+2+3+4 ")
    #expect(GLRTrace.tokens(in: "12+ 3 4") == ["12", "+", "3", "4"])
}

@MainActor @Test func theGraphStackAcceptsWhatTheGrammarGenerates() throws {
    let table = try GuideEngine(language: .en).automaton(GuideEngine.ambiguousSums)
    for source in typed("123+* ") {
        let kept = GLRTrace.limit.kept(source), tokens = GLRTrace.tokens(in: kept)
        let trace = GLRTrace(kept, table: table, language: .en), strict = GLRTrace(kept, table: table, precedence: true, language: .en)
        #expect(tokens.joined() == kept.filter { !$0.isWhitespace } && trace.tokens == tokens)
        let expected = trees(tokens, isNumber: isDigits, operators: ["+", "*"])
        #expect(trace.trees.count == expected && trace.steps.last?.kind == (expected > 0 ? .accept : .reject), "\(source) → \(kept)")
        #expect(strict.trees.count == min(expected, 1), "\(source) → \(kept)")
        // A text the field cut never goes by silently: it states the cap.
        #expect(kept == source.filter { !$0.isNewline } || GLRTrace.limit.isReached(kept), "\(source)")
    }
}

/// `E → E + T | T`, `T → T * F | F`, `F → ( E ) | num`, with no table at all.
private func isArithmetic(_ tokens: [GuideToken]) -> Bool {
    var rest = tokens[...]
    func factor() -> Bool {
        guard let token = rest.popFirst() else { return false }
        return token.type == .num || token.text == "(" && sum() && rest.popFirst()?.text == ")"
    }
    func list(of part: () -> Bool, _ op: String) -> Bool {
        guard part() else { return false }
        while rest.first?.text == op { rest.removeFirst(); guard part() else { return false } }
        return true
    }
    func sum() -> Bool { list(of: { list(of: factor, "*") }, "+") }
    return sum() && rest.isEmpty
}

/// A typed `$` isn't the end of input, nor are the letters `num` a number: both tables accepted `1
/// $ 2` and `num`.
@MainActor @Test(arguments: AppLanguage.allCases) func theTablesGiveTheVerdictOfTheGrammar(_ language: AppLanguage) throws {
    let engine = try GuideEngine(language: language)
    for source in typed("123+*() $", 200) {
        let ll = try engine.ll1Trace(source), lr = try engine.lrTrace(source)
        let expected = isArithmetic(ll.tokens.filter { $0.type != .eof })
        #expect(ll.ok == expected && lr.ok == expected, "\(source)")
    }
    for (source, text) in [("1 $ 2", "$"), ("1 + num", "num")] {
        #expect(try engine.lrTrace(source).steps.last?.msg.contains(language.t("no action for the text \"\(text)\"", "não há ação para o texto \"\(text)\"")) == true)
    }
}

@Test func earleyAndCYKGiveTheSameVerdict() {
    for source in typed("nn++ ") {
        let kept = EarleyTrace.limit.kept(source), words = EarleyTrace.words(in: kept)
        #expect(words.joined() == kept.filter { !$0.isWhitespace })
        let expected = trees(words, isNumber: { $0 == "n" }, operators: ["+"]), table = CYKTable(words: words)
        #expect((words.isEmpty ? 0 : table.derivations(of: "S", in: table.root)) == expected, "\(kept)")
        for grammar in [EarleyTrace.Grammar.ambiguous, .unambiguous] {
            let trace = EarleyTrace(grammar: grammar, source: kept, language: .en)
            #expect(trace.accepted == (expected > 0) && trace.sets.count == words.count + 1, "\(kept)")
        }
    }
    for source in typed("aabb ") {
        let kept = EarleyTrace.limit.kept(source), text = EarleyTrace.words(in: kept).joined()
        #expect(EarleyTrace(grammar: .nullable, source: kept, advancesNullable: true, language: .en).accepted == (text.wholeMatch(of: /a?b?a?/) != nil), "\(kept)")
    }
}

/// The chapter's `expr`, `termo` and `fator` written by hand: where the read stops, or nothing.
private struct ByHand {
    let text: [Character]

    func expr(_ at: Int) -> Int? { chain(at, "+", term) }
    private func term(_ at: Int) -> Int? { chain(at, "*", factor) }
    private func chain(_ at: Int, _ op: Character, _ item: (Int) -> Int?) -> Int? {
        guard var end = item(at) else { return nil }
        while end < text.count, text[end] == op, let next = item(end + 1) { end = next }
        return end
    }
    private func factor(_ at: Int) -> Int? {
        guard at < text.count else { return nil }
        if ("0"..."9").contains(text[at]) { return at + 1 }
        guard text[at] == "(", let end = expr(at + 1), end < text.count, text[end] == ")" else { return nil }
        return end + 1
    }
}

/// On the main thread, like the figure: nine open parentheses don't fit in the others' 512 KB stack.
@MainActor @Test func theCombinatorsReadWhatTheFieldKept() {
    for source in typed("123+*()") {
        let kept = CombinatorTrace.limit.kept(source)
        for order in [true, false] {
            let trace = CombinatorTrace(kept, numberFirst: order, language: .en)
            #expect(trace.input.joined() == kept && trace.result?.end == ByHand(text: Array(kept)).expr(0), "\(kept)")
        }
    }
}

@Test func theLexerAccountsForEveryLetter() {
    for source in typed("12.xa<=!- ") {
        let last = MunchLexer.trace(String(source.prefix(16))).last!, chars = Array(source.prefix(16))
        let read = last.tokens.map { String(chars[$0.range]) }.joined()
        #expect(last.kind == .end ? read == String(chars.filter { !$0.isWhitespace }) : last.kind == .error, "\(source)")
    }
}

@Test func panicModeLosesNoToken() {
    for source in typed("let print=;(1+a) ") {
        for sync in [Set(PanicModeTrace.candidates), [";"], []] {
            let trace = PanicModeTrace(source, sync: sync, language: .en)
            #expect(trace.tokens.map(\.text).joined() == source.filter { !$0.isWhitespace })
            #expect(trace.steps.last?.kind == .done && trace.steps.last?.fates.contains(.waiting) == false, "\(source)")
        }
    }
}

/// English articles follow the sound of the letter: "an S", "a B".
@Test func theStepsOfEarleySayTheRightArticle() {
    for grammar in [EarleyTrace.Grammar.ambiguous, .unambiguous, .nullable] {
        for source in ["a", "ab", "aba", "n + n + n", "b"] {
            for fixed in [true, false] {
                for step in EarleyTrace(grammar: grammar, source: source, advancesNullable: fixed, language: .en).steps {
                    #expect(step.message.firstMatch(of: /\ban <code>[^AEFHILMNORSX]/) == nil && step.message.firstMatch(of: /\ba <code>[AEFHILMNORSX]/) == nil, "\(step.message)")
                }
            }
        }
    }
}

/// The splits that work are the ones the list shows in green, and the trees are the sum of each one's.
@Test func theCellSaysHowManyCutsWorkAndHowManyTrees() {
    let table = CYKTable(words: ["n", "+", "n", "+", "n", "+", "n"])
    #expect(table.message(for: table.root, .en) == "Tokens 0 to 6: 6 cuts, and 3 of them work: <code>S</code> fits, with 5 trees in all.")
    #expect(table.message(for: table.root, .pt) == "Tokens 0 a 6: 6 cortes, e 3 servem: dá <code>S</code>, com 5 árvores ao todo.")
    #expect(table.message(for: .init(start: 0, length: 3), .en) == "Tokens 0 to 2: 2 cuts. <code>S</code> fits.")
    for cell in table.order where cell.length > 1 {
        let cuts = table.cuts(of: cell)
        for symbol in table.symbols(in: cell) { #expect(cuts.map(table.trees).reduce(0, +) == table.derivations(of: symbol, in: cell)) }
    }
}

// MARK: - The automaton the learner builds

/// In any order, a state is new only on the first arrow that reaches it, and the last arrow closes the count.
@Test func theDraftJudgesByWhatIsAlreadyDrawn() {
    let automaton = LRAutomaton(.expression)
    var orders = SystemRandomNumberGenerator()
    for _ in 0..<60 {
        var draft = AutomatonDraft(automaton), seen: Set<Int> = [0]
        while !draft.isDone {
            let edge = automaton.edges.filter { seen.contains($0.from) && !draft.edges.contains($0) }.randomElement(using: &orders)!
            draft.open(edge.from)
            draft.begin(edge.symbol)
            #expect(draft.reply(.en).tone == .ask && draft.landed == nil)
            for item in automaton.states[edge.from].items.shuffled(using: &orders) {
                let waits = automaton.expected(by: item) == edge.symbol
                guard draft.symbol != nil else { #expect(!waits); continue }
                draft.pick(item)
                #expect((draft.wrong == item) == !waits && (draft.reply(.pt).tone == .wrong) == !waits)
            }
            let said = draft.reply(.en).html
            #expect(draft.edges.last == edge)
            #expect(draft.landed == (edge.to == edge.from ? .itself : seen.contains(edge.to) ? .known : .new))
            #expect(said.contains("the set is new") == !seen.contains(edge.to) && said.contains("<strong>state \(edge.to)</strong>"))
            #expect(said.contains("No symbol left to try: 12 states, 22 arrows, and 11 of them") == draft.isDone)
            seen.insert(edge.to)
            #expect(draft.states == seen)
        }
        draft.open(5)
        #expect(draft.reply(.pt).html.hasPrefix("Não sobrou símbolo para tentar: 12 estados, 22 setas, e 11 delas"))
    }
}

/// What the stack says: it accepts only on the item `S' → E •`, reduces on the other complete ones,
/// and a stack that isn't a prefix doesn't exist.
@Test func aStackSaysWhatItsStateSays() {
    let automaton = LRAutomaton(.expression)
    #expect(automaton.reading(of: ["E"], .en).html == "The path ends in state 1, where <code>S' → E •</code> is complete: if the text ends here, it is accepted. If not, a <code>+</code> has to come next.")
    #expect(automaton.reading(of: ["E"], .pt).html.hasSuffix("ele é aceito. Se não acaba, o próximo token tem de ser um <code>+</code>."))
    #expect(automaton.reading(of: ["T"], .en).html.contains("may be ready to reduce") && automaton.reading(of: ["E", "+"], .en).html.contains("still waiting"))
    #expect(automaton.reading(of: ["E", "T"], .en).tone == .wrong && automaton.reading(of: [], .en).html.contains("state 0"))
}
