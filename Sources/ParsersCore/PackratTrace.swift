import LearnCore

/// The grammar of the PEG chapter, `expr ← term "+" expr / term "-" expr / term` and `term ← "("
/// expr ")" / num`, running one question at a time, with or without memory. It is the same
/// algorithm as `Engine.pegCalls`, which only counts; here each step keeps who is waiting for whom,
/// and the test checks the counts of both.
public struct PackratTrace: Sendable {
    public enum Rule: String, CaseIterable, Sendable { case expr, term }

    /// A question: does this rule match from here?
    public struct Cell: Hashable, Sendable {
        public let rule: Rule
        public let position: Int

        public init(_ rule: Rule, _ position: Int) {
            self.rule = rule
            self.position = position
        }
    }

    /// A rule waiting for an answer, and in which of its alternatives.
    public struct Frame: Hashable, Sendable {
        public let cell: Cell
        public var alternative: Int
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case run, recall, store, done }
        public let kind: Kind
        public let cell: Cell
        /// Who asked; nil for the first question.
        public let caller: Cell?
        /// The open rules, the outer one first.
        public let frames: [Frame]
        public let bodies: Int
        public let recalls: Int
        /// Short HTML, with <code>.
        public let message: String
    }

    public let tokens: [String]
    public let usesMemory: Bool
    public private(set) var steps: [Step] = []
    /// How far each question matched; nil when the answer is that it doesn't match.
    public private(set) var answers: [Cell: Int?] = [:]
    public private(set) var accepted = false

    private let language: AppLanguage
    private var frames: [Frame] = []
    private var bodies = 0
    private var recalls = 0

    public init(_ source: String, usesMemory: Bool, language: AppLanguage) {
        tokens = source.filter { !$0.isWhitespace }.map(String.init)
        self.usesMemory = usesMemory
        self.language = language
        let end = ask(Cell(.expr, 0), because: language.t(
            "The parse begins with one question: does \(code("expr")) match from position 0?",
            "A análise começa com uma pergunta: \(code("expr")) casa a partir da posição 0?"
        ))
        accepted = end == tokens.count
        let read = accepted ? language.t("The input is recognized", "A entrada é reconhecida") : language.t("The input is rejected", "A entrada é recusada")
        let ran = language.many(bodies, "rule body", "rule bodies", "corpo de regra rodou", "corpos de regra rodaram")
        let answered = language.many(recalls, "time", "times", "vez", "vezes")
        record(.done, Cell(.expr, 0), caller: nil, usesMemory
            ? language.t("\(read): \(ran) ran, and memory answered \(answered).", "\(read): \(ran), e a memória respondeu \(answered).")
            : language.t("\(read): \(ran) ran.", "\(read): \(ran)."))
    }

    public var bodyCount: Int { bodies }
    public var recallCount: Int { recalls }

    /// How many times each cell's body ran up to a step.
    public func runs(through step: Int) -> [Cell: Int] {
        steps.prefix(step + 1).reduce(into: [:]) { counts, s in
            if s.kind == .run { counts[s.cell, default: 0] += 1 }
        }
    }

    /// The cells that already have an answer at a step. Without memory the answer exists, but
    /// nobody keeps it.
    public func answered(through step: Int) -> Set<Cell> {
        Set(steps.prefix(step + 1).filter { $0.kind == .store }.map(\.cell))
    }

    /// Who asked a cell's question, and how many times, in the order they appeared.
    public func callers(of cell: Cell, through step: Int) -> [(caller: Cell?, count: Int)] {
        var order: [Cell?] = []
        var counts: [Cell?: Int] = [:]
        for s in steps.prefix(step + 1) where (s.kind == .run || s.kind == .recall) && s.cell == cell {
            if counts[s.caller] == nil { order.append(s.caller) }
            counts[s.caller, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 0) }
    }

    // MARK: - The parse

    private mutating func ask(_ cell: Cell, because reason: String) -> Int? {
        let caller = frames.last?.cell
        if usesMemory, let known = answers[cell] {
            recalls += 1
            record(.recall, cell, caller: caller, reason + " " + language.t(
                "Memory already has the answer: \(outcome(known)).",
                "A memória já tem a resposta: \(outcome(known))."
            ))
            return known
        }
        bodies += 1
        let again = !usesMemory && steps.contains { $0.kind == .run && $0.cell == cell }
        frames.append(Frame(cell: cell, alternative: 0))
        record(.run, cell, caller: caller, again
            ? reason + " " + language.t("Nobody wrote the answer down, so the body runs again.", "Ninguém guardou a resposta, então o corpo roda de novo.")
            : reason)
        let end = cell.rule == .expr ? expr(from: cell.position) : term(from: cell.position)
        answers[cell] = .some(end)
        frames.removeLast()
        record(.store, cell, caller: caller, language.t(
            "\(name(cell)): \(outcome(end))." + (usesMemory ? " The answer goes into its cell." : ""),
            "\(name(cell)): \(outcome(end))." + (usesMemory ? " A resposta fica na célula." : "")
        ))
        return end
    }

    private mutating func expr(from position: Int) -> Int? {
        var reason = language.t(
            "The first alternative of \(name(Cell(.expr, position))) starts with \(code("term")).",
            "A primeira alternativa de \(name(Cell(.expr, position))) começa com \(code("term"))."
        )
        for (i, op) in ["+", "-"].enumerated() {
            frames[frames.count - 1].alternative = i
            let end = ask(Cell(.term, position), because: reason)
            let missing: String
            if let end, token(end) == op {
                if let rest = ask(Cell(.expr, end + 1), because: language.t(
                    "There is a \(code(op)) at \(end), so \(code("expr")) has to match from \(end + 1).",
                    "Há um \(code(op)) em \(end), então \(code("expr")) precisa casar a partir de \(end + 1)."
                )) { return rest }
                missing = language.t("What comes after the \(code(op)) doesn't match.", "O que vem depois do \(code(op)) não casa.")
            } else if let end {
                missing = language.t("There is no \(code(op)) at \(end).", "Não há \(code(op)) em \(end).")
            } else {
                missing = language.t("\(code("term")) failed.", "\(code("term")) falhou.")
            }
            reason = missing + " " + (i == 0
                ? language.t("The second alternative starts over from \(position).", "A segunda alternativa recomeça de \(position).")
                : language.t("The third alternative starts over from \(position).", "A terceira alternativa recomeça de \(position)."))
        }
        frames[frames.count - 1].alternative = 2
        return ask(Cell(.term, position), because: reason)
    }

    private mutating func term(from position: Int) -> Int? {
        if token(position) == "(" {
            let end = ask(Cell(.expr, position + 1), because: language.t(
                "\(code("(")) matched at \(position), and inside it goes an \(code("expr")).",
                "\(code("(")) casou em \(position), e dentro dele vai uma \(code("expr"))."
            ))
            return end.flatMap { token($0) == ")" ? $0 + 1 : nil }
        }
        frames[frames.count - 1].alternative = 1
        return token(position).flatMap { $0.allSatisfy(\.isNumber) ? position + 1 : nil }
    }

    private func token(_ position: Int) -> String? { tokens.indices.contains(position) ? tokens[position] : nil }

    private func code(_ text: String) -> String { TraceText.code(text) }

    private func name(_ cell: Cell) -> String { language.t("\(code(cell.rule.rawValue)) from \(cell.position)", "\(code(cell.rule.rawValue)) a partir de \(cell.position)") }

    private func outcome(_ end: Int?) -> String {
        end.map { language.t("it matches up to \($0)", "casa até \($0)") } ?? language.t("it doesn't match", "não casa")
    }

    private mutating func record(_ kind: Step.Kind, _ cell: Cell, caller: Cell?, _ message: String) {
        steps.append(Step(kind: kind, cell: cell, caller: caller, frames: frames, bodies: bodies, recalls: recalls, message: message))
    }
}
