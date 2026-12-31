import LearnCore

/// The LR automaton the learner builds, in any order they like. A state is new or repeated
/// according to what they have already drawn: the book's order (`Edge.creates`) only applies to
/// someone watching.
public struct AutomatonDraft: Sendable {
    /// Short HTML, with <code>, and what it says about the last click.
    public struct Reply: Sendable, Hashable {
        public enum Tone: Sendable { case ask, right, wrong }
        public let html: String
        public let tone: Tone
    }

    public enum Landing: Sendable, Hashable { case new, known, itself }

    public let automaton: LRAutomaton
    /// The arrows already placed, in the learner's order.
    public private(set) var edges: [LRAutomaton.Edge] = []
    public private(set) var state = 0
    public private(set) var symbol: String?
    public private(set) var picked: Set<LRAutomaton.Item> = []
    /// The item of the last click, when it wasn't expecting the symbol.
    public private(set) var wrong: LRAutomaton.Item?
    /// The arrow the last click completed, and where it landed.
    public private(set) var landed: Landing?

    public init(_ automaton: LRAutomaton) { self.automaton = automaton }

    /// The states already in the drawing.
    public var states: Set<Int> { Set(edges.map(\.to)).union([0]) }
    public var isDone: Bool { edges.count == automaton.edges.count }

    public mutating func open(_ next: Int) {
        state = next
        symbol = nil
        clear()
    }

    public mutating func begin(_ next: String) {
        symbol = next
        clear()
    }

    public mutating func pick(_ item: LRAutomaton.Item) {
        guard let symbol, let edge = automaton.edges.first(where: { $0.from == state && $0.symbol == symbol }) else { return }
        guard automaton.expected(by: item) == symbol else { wrong = item; return }
        wrong = nil
        picked.insert(item)
        guard picked.count == automaton.states[state].items.count(where: { automaton.expected(by: $0) == symbol }) else { return }
        landed = edge.to == state ? .itself : states.contains(edge.to) ? .known : .new
        edges.append(edge)
        self.symbol = nil
        picked = []
    }

    private mutating func clear() {
        picked = []
        wrong = nil
        landed = nil
    }

    // MARK: What the figure replies

    public func reply(_ language: AppLanguage) -> Reply {
        func code(_ text: String) -> String { TraceText.code(text) }
        if let wrong, let symbol {
            let item = code(automaton.text(of: wrong))
            return Reply(html: automaton.expected(by: wrong).map { language.t(
                "\(item) has the dot before \(code($0)), so \(code(symbol)) says nothing to it.",
                "\(item) tem o ponto antes de \(code($0)): \(code(symbol)) não diz nada a ele."
            ) } ?? language.t("\(item) has the dot at the end: it waits for nothing.", "\(item) tem o ponto no fim: não espera mais nada."), tone: .wrong)
        }
        if let symbol {
            return Reply(html: language.t(
                "The machine reads \(code(symbol)). Which items of state \(state) were waiting for it? Click each one.",
                "A máquina lê \(code(symbol)). Quais itens do estado \(state) o esperavam? Clique em cada um."
            ), tone: .ask)
        }
        if let landed, let edge = edges.last {
            let moved = language.t("Right. With the dot moved and the closure done, ", "Isso. Com o ponto andado e o fecho feito, ")
            let target = "<strong>\(language.t("state", "estado")) \(edge.to)</strong>"
            let landing = switch landed {
            case .new: language.t("the set is new: \(target).", "o conjunto é novo: \(target).")
            case .known: language.t("the set is one you already have: the arrow goes to \(target).", "o conjunto é um que você já tem: a seta vai para o \(target).")
            case .itself: language.t("the set is this very state, and the arrow goes back to \(target).", "o conjunto é o próprio estado, e a seta volta ao \(target).")
            }
            return Reply(html: moved + landing + (isDone ? " " + automaton.ending(language) : ""), tone: .right)
        }
        if isDone { return Reply(html: automaton.ending(language), tone: .right) }
        let isSpent = !automaton.edges.contains { $0.from == state && !edges.contains($0) }
        return Reply(html: isSpent
            ? language.t("State \(state) has no arrow left to draw. Click another state in the drawing.", "O estado \(state) não tem mais seta para pôr. Clique em outro estado no desenho.")
            : language.t("Pick a symbol of state \(state). To open another state, click it in the drawing.", "Escolha um símbolo do estado \(state). Para abrir outro estado, clique nele no desenho."), tone: .ask)
    }
}

extension LRAutomaton {
    /// The wrap-up of the construction. Every state except 0 is born from an arrow, in any order:
    /// the others land on ones that already exist.
    public func ending(_ language: AppLanguage) -> String {
        language.t(
            "No symbol left to try: \(states.count) states, \(edges.count) arrows, and \(edges.count - states.count + 1) of them landed on states that already existed. That’s why it ends.",
            "Não sobrou símbolo para tentar: \(states.count) estados, \(edges.count) setas, e \(edges.count - states.count + 1) delas caíram em estados que já existiam. É por isso que acaba."
        )
    }

    /// What a stack of symbols says, from the state where its path ends.
    public func reading(of symbols: [String], _ language: AppLanguage) -> AutomatonDraft.Reply {
        let walk = walk(symbols), state = walk.states.last!
        if let stuck = walk.stuckAt {
            return .init(html: language.t(
                "No arrow leaves state \(state) on \(TraceText.code(symbols[stuck])): this isn’t a viable prefix, and no right parser would ever have this stack.",
                "Do estado \(state) não sai seta com \(TraceText.code(symbols[stuck])): isto não é um prefixo viável, e nenhum parser correto chega a ter essa pilha."
            ), tone: .wrong)
        }
        let items = states[state].items, whole = items.first(where: isComplete)
        guard let whole else {
            return .init(html: language.t(
                "The path ends in state \(state): a viable prefix, still waiting for the rest of a production.",
                "O caminho termina no estado \(state): é um prefixo viável, que ainda espera o resto de uma produção."
            ), tone: .ask)
        }
        let item = TraceText.code(text(of: whole)), waits = items.compactMap(expected).first
        if whole.rule == 0 {
            return .init(html: language.t(
                "The path ends in state \(state), where \(item) is complete: if the text ends here, it is accepted.",
                "O caminho termina no estado \(state), em que \(item) está completo: se o texto acaba aqui, ele é aceito."
            ) + (waits.map { language.t(" If not, a \(TraceText.code($0)) has to come next.", " Se não acaba, o próximo token tem de ser um \(TraceText.code($0)).") } ?? ""), tone: .ask)
        }
        return .init(html: language.t(
            "The path ends in state \(state), where \(item) is complete: the top of the stack may be ready to reduce.",
            "O caminho termina no estado \(state), em que \(item) está completo: o topo da pilha pode estar pronto para reduzir."
        ), tone: .ask)
    }
}
