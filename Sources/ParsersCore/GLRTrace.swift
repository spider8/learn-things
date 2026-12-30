import LearnCore

/// O GLR do capítulo sobre `E → E "+" E | E "*" E | num`, um passo por ação. A pilha é um grafo:
/// cada nó é um estado depois de certo número de tokens, e cada aresta guarda o pedaço de árvore
/// que foi empilhado entre dois estados. As tabelas vêm de `Engine.buildSLR`, conflitos inclusive.
public struct GLRTrace: Sendable {
    public struct Node: Hashable, Sendable {
        public let state: Int
        /// Quantos tokens já tinham sido lidos.
        public let position: Int
    }

    public struct PlacedNode: Hashable, Sendable, Identifiable {
        public let node: Node
        /// A faixa em que o desenho põe o nó, de cima para baixo.
        public let lane: Int
        public var id: Node { node }
    }

    public struct PlacedEdge: Hashable, Sendable, Identifiable {
        public struct ID: Hashable, Sendable { public let from: Node; public let to: Node }
        /// De quem está em cima na pilha para quem está embaixo.
        public let from: Node
        public let to: Node
        /// A faixa por onde a aresta corre quando pula colunas.
        public let lane: Int
        /// As árvores que o pedaço pode ter; mais de uma é ambiguidade.
        public let trees: [String]
        public var id: ID { ID(from: from, to: to) }
    }

    public struct Cell: Hashable, Sendable {
        public let state: Int
        public let term: String
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case start, split, reduce, pack, shift, die, accept, reject }
        public let kind: Kind
        /// Tokens já empilhados.
        public let consumed: Int
        public let nodes: [PlacedNode]
        public let edges: [PlacedEdge]
        /// Os nós que ainda têm o que fazer: o topo de cada ramo.
        public let tops: [Node]
        /// As células da tabela ACTION consultadas neste passo.
        public let cells: [Cell]
        /// O caminho que a redução percorreu, do topo até a base.
        public let path: [Node]
        /// O nó que o passo criou ou ligou.
        public let fresh: Node?
        /// HTML curto, com <code>.
        public let message: String

        /// As pilhas comuns que o grafo representa, cada uma do fundo ao topo.
        public var stacks: [[Node]] {
            func down(_ node: Node) -> [[Node]] {
                let below = edges.filter { $0.from == node }.map(\.to)
                return below.isEmpty ? [[node]] : below.flatMap { down($0).map { $0 + [node] } }
            }
            return tops.flatMap(down)
        }
    }

    public let tokens: [String]
    public let table: ParserTables
    public private(set) var steps: [Step] = []
    /// As árvores da entrada inteira, em S-expressão; vazio quando ela é recusada.
    public private(set) var trees: [String] = []

    /// O que cabe no desenho, uma coluna por token.
    public static let limit = TypingLimit.tokens(7, characters: 17) { tokens(in: $0).count }

    /// Um número é um token só, com quantos algarismos tiver; o resto, um caractere cada um.
    public static func tokens(in source: String) -> [String] {
        var tokens: [String] = []
        var isInNumber = false
        for character in source {
            let isDigit = character.isASCII && character.isNumber
            if isDigit, isInNumber { tokens[tokens.count - 1].append(character) } else if !character.isWhitespace { tokens.append(String(character)) }
            isInNumber = isDigit
        }
        return tokens
    }

    /// O símbolo da gramática de um token. Um `$` digitado não é o fim da entrada, que a tabela escreve do mesmo jeito.
    static func term(_ token: String) -> String { token.allSatisfy { $0.isASCII && $0.isNumber } ? "num" : token == "$" ? "“$”" : token }

    private struct Label: Hashable { let symbol: String; let start: Int; let end: Int }

    private let language: AppLanguage
    private let precedence: Bool
    /// As alternativas de cada pedaço de árvore, cada uma com os pedaços de dentro.
    private var forest: [Label: [[Label]]] = [:]
    private var nodes: [PlacedNode] = []
    private var links: [Link] = []
    private var pending: [Node] = []
    private var ready: [Node] = []
    private var position = 0

    private struct Link { let from: Node; let to: Node; let lane: Int; let label: Label }

    /// - precedence: resolve cada conflito como o Bison com `%left '+'` e `%left '*'` declarados.
    public init(_ source: String, table: ParserTables, precedence: Bool = false, language: AppLanguage) {
        tokens = Self.tokens(in: source)
        self.table = table
        self.precedence = precedence
        self.language = language
        run()
    }

    // MARK: - O laço

    private mutating func run() {
        let start = Node(state: 0, position: 0)
        nodes = [PlacedNode(node: start, lane: 0)]
        pending = [start]
        record(.start, t("The stack begins with state 0 alone.", "A pilha começa só com o estado 0."))
        while true {
            let term = position < tokens.count ? Self.term(tokens[position]) : "$"
            let shown = position < tokens.count ? code(tokens[position]) : t("the end of the input", "o fim da entrada")
            ready = []
            var shiftNote: String?
            var accepted: Node?
            var done: [Node] = []
            while let node = pending.first {
                let (actions, note) = resolve(table.actions(in: node.state, on: term), state: node.state, term: term)
                let cell = Cell(state: node.state, term: term)
                if actions.isEmpty {
                    pending.removeFirst()
                    record(.die, cells: [cell], t(
                        "State \(node.state) has no action for \(shown): this branch ends here.",
                        "O estado \(node.state) não tem ação para \(shown): este ramo acaba aqui."
                    ))
                    continue
                }
                if actions.count > 1 {
                    record(.split, cells: [cell], t(
                        "State \(node.state) with \(shown) has two actions, \(labels(actions)). An LR parser would have to pick one. GLR follows both.",
                        "O estado \(node.state) com \(shown) tem duas ações, \(labels(actions)). Um LR teria de escolher uma. O GLR segue as duas."
                    ))
                }
                if actions.contains(where: { $0.type == .shift }) {
                    ready.append(node)
                    shiftNote = note ?? shiftNote
                }
                if actions.contains(where: { $0.type == .accept }) { accepted = node }
                for action in actions where action.type == .reduce {
                    let rule = table.rules[action.rule ?? 0]
                    var walked: [[Node]] = []
                    // Reduzir pode dar mais um pai ao próprio nó: os caminhos são relidos a cada volta.
                    while case let open = paths(from: node, length: rule.rhs.count).filter({ !walked.contains($0) }), let path = open.first {
                        walked.append(path)
                        let isLast = open.count == 1 && path.last.flatMap { table.goto[$0.state][rule.lhs] } != node.state
                        if isLast { pending.removeAll { $0 == node } }
                        reduce(rule, along: path, on: cell, note: note, done: done, isLast: isLast)
                    }
                }
                pending.removeAll { $0 == node }
                done.append(node)
            }
            if let accepted {
                trees = texts(of: Label(symbol: "E", start: 0, end: position))
                ready = [accepted]
                record(.accept, cells: [Cell(state: accepted.state, term: "$")], trees.count > 1
                    ? t("The input ends in state \(accepted.state): accepted, with \(trees.count) trees on the edge that covers all of it.", "A entrada termina no estado \(accepted.state): aceita, com \(trees.count) árvores na aresta que cobre tudo.")
                    : t("The input ends in state \(accepted.state): accepted, with one tree.", "A entrada termina no estado \(accepted.state): aceita, com uma árvore."))
                return
            }
            guard !ready.isEmpty else {
                let place = position < tokens.count ? t("at \(shown)", "em \(shown)") : t("at its end", "no fim")
                record(.reject, t("No branch is left: the input is rejected \(place).", "Não sobrou nenhum ramo: a entrada é recusada \(place)."))
                return
            }
            shift(term, shown, note: shiftNote)
        }
    }

    private mutating func shift(_ term: String, _ shown: String, note: String?) {
        let from = ready
        let targets = from.map { Node(state: table.action[$0.state][term]?.to ?? 0, position: position + 1) }
        let label = Label(symbol: tokens[position], start: position, end: position + 1)
        forest[label] = [[]]
        ready = []
        let cells = from.map { Cell(state: $0.state, term: term) }
        for (source, target) in zip(from, targets) { link(target, to: source, label: label) }
        position += 1
        pending = targets.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        let states = pending.map { "\($0.state)" }
        record(.shift, cells: cells, fresh: pending.first, from.count > 1 && pending.count == 1
            ? t("Both branches push \(shown) and reach the same state \(states[0]) at the same position: one node with two parents.", "Os dois ramos empilham \(shown) e chegam ao mesmo estado \(states[0]) na mesma posição: um nó só, com dois pais.")
            : from.count > 1
            ? t("Every branch pushes \(shown) at the same time, and the tops are now \(states.joined(separator: ", ")).", "Todos os ramos empilham \(shown) ao mesmo tempo, e os topos agora são \(states.joined(separator: ", ")).")
            : (note.map { $0 + " " } ?? "") + t("State \(from[0].state) pushes \(shown) and goes to state \(states[0]).", "O estado \(from[0].state) empilha \(shown) e vai para o estado \(states[0])."))
    }

    private mutating func reduce(_ rule: ProductionRule, along path: [Node], on cell: Cell, note: String?, done: [Node], isLast: Bool) {
        guard let base = path.last, let state = table.goto[base.state][rule.lhs] else { return }
        let target = Node(state: state, position: position)
        let label = Label(symbol: rule.lhs, start: base.position, end: position)
        let parts = zip(path, path.dropFirst()).reversed().compactMap { pair in links.first { $0.from == pair.0 && $0.to == pair.1 }?.label }
        if forest[label]?.contains(parts) != true { forest[label, default: []].append(parts) }
        let built = texts(of: label, only: parts)
        let what = built.count == 1 ? code(built[0]) : t("\(built.count) trees, one per reading of what is inside", "\(built.count) árvores, uma por leitura do que está dentro")
        let how = note.map { $0 + " " } ?? ""
        let back = how + (path.count == 2
            ? t("State \(path[0].state) reduces by \(code(rule.text)) and goes back to state \(base.state).", "O estado \(path[0].state) reduz por \(code(rule.text)) e volta ao estado \(base.state).")
            : t("Reducing by \(code(rule.text)) goes back three nodes, to state \(base.state), and builds \(what).", "Reduzir por \(code(rule.text)) volta três nós, até o estado \(base.state), e monta \(what)."))

        // O nó que terminou sai do grafo antes de o novo entrar, e a faixa dele fica livre.
        if isLast { prune(keeping: [base]) }
        if links.contains(where: { $0.from == target && $0.to == base }) {
            record(.pack, cells: [cell], path: path, fresh: target, back + " " + t(
                "State \(state) is already there with the same parent. Two ways to the same place is ambiguity, and the edge keeps both trees.",
                "O estado \(state) já está lá, com o mesmo pai. Duas formas de chegar ao mesmo lugar é ambiguidade, e a aresta guarda as duas árvores."
            ))
            return
        }
        let known = nodes.contains { $0.node == target }
        link(target, to: base, label: label)
        if !known { pending.append(target) }
        record(.reduce, cells: [cell], path: path, fresh: target, back + " " + (known
            ? t("State \(state) already exists at this position and gets another parent.", "O estado \(state) já existe nesta posição e ganha mais um pai.")
            : t("From there, \(code(rule.lhs)) leads to state \(state).", "De lá, \(code(rule.lhs)) leva ao estado \(state).")))
        // Uma aresta nova num nó já tratado abre caminhos que as reduções dele ainda não viram.
        guard known else { return }
        for node in done {
            for action in resolve(table.actions(in: node.state, on: cell.term), state: node.state, term: cell.term).actions where action.type == .reduce {
                let rule = table.rules[action.rule ?? 0]
                for path in paths(from: node, length: rule.rhs.count) where zip(path, path.dropFirst()).contains(where: { $0 == target && $1 == base }) {
                    reduce(rule, along: path, on: Cell(state: node.state, term: cell.term), note: nil, done: done, isLast: false)
                }
            }
        }
    }

    // MARK: - O grafo

    private func paths(from node: Node, length: Int) -> [[Node]] {
        guard length > 0 else { return [[node]] }
        return links.filter { $0.from == node }.flatMap { link in paths(from: link.to, length: length - 1).map { [node] + $0 } }
    }

    private mutating func link(_ node: Node, to base: Node, label: Label) {
        let between = (base.position + 1)..<max(node.position, base.position + 1)
        if nodes.contains(where: { $0.node == node }) {
            links.append(Link(from: node, to: base, lane: freeLane(over: Array(between)), label: label))
        } else {
            let lane = freeLane(over: Array(between) + [node.position])
            nodes.append(PlacedNode(node: node, lane: lane))
            links.append(Link(from: node, to: base, lane: lane, label: label))
        }
    }

    /// A primeira faixa sem nó nem aresta nas colunas dadas.
    private func freeLane(over columns: [Int]) -> Int {
        var taken = Set(nodes.filter { columns.contains($0.node.position) }.map(\.lane))
        for link in links where columns.contains(where: { $0 > link.to.position && $0 < link.from.position }) { taken.insert(link.lane) }
        return (0...).first { !taken.contains($0) } ?? 0
    }

    private mutating func prune(keeping extra: [Node] = []) {
        var alive: Set<Node> = []
        func visit(_ node: Node) {
            guard alive.insert(node).inserted else { return }
            for link in links where link.from == node { visit(link.to) }
        }
        (pending + ready + extra).forEach(visit)
        nodes.removeAll { !alive.contains($0.node) }
        links.removeAll { !alive.contains($0.from) || !alive.contains($0.to) }
    }

    // MARK: - Precedência

    /// As ações que o parser segue numa célula: todas, ou a que a precedência deixou.
    public func followed(in state: Int, on term: String) -> [LRAction] {
        resolve(table.actions(in: state, on: term), state: state, term: term).actions
    }

    /// Com precedência, um conflito fica com uma ação só, e a nota diz por quê.
    private func resolve(_ actions: [LRAction], state: Int, term: String) -> (actions: [LRAction], note: String?) {
        guard precedence, actions.count > 1,
              let shift = actions.first(where: { $0.type == .shift }),
              let reduce = actions.first(where: { $0.type == .reduce }),
              let op = table.rules[reduce.rule ?? 0].rhs.first(where: { Self.level($0) != nil }),
              let rule = Self.level(op), let token = Self.level(term) else { return (actions, nil) }
        if token > rule {
            return ([shift], t("\(code(term)) is stronger than \(code(op)), so push.", "\(code(term)) é mais forte que \(code(op)), então empilha."))
        }
        return ([reduce], token == rule
            ? t("\(code(op)) and \(code(term)) tie, and left-associative means reduce.", "\(code(op)) e \(code(term)) empatam, e associar à esquerda manda reduzir.")
            : t("\(code(op)) is stronger than \(code(term)), so reduce.", "\(code(op)) é mais forte que \(code(term)), então reduz."))
    }

    private static func level(_ op: String) -> Int? { ["+": 1, "*": 2][op] }

    // MARK: - Texto

    private func texts(of label: Label, only parts: [Label]? = nil) -> [String] {
        (parts.map { [$0] } ?? forest[label] ?? []).flatMap { children -> [String] in
            guard !children.isEmpty else { return [label.symbol] }
            let options = children.map { texts(of: $0) }
            guard options.count == 3 else { return options[0] }
            return options[0].flatMap { left in options[2].map { right in "(\(children[1].symbol) \(left) \(right))" } }
        }
    }

    private func labels(_ actions: [LRAction]) -> String {
        TraceText.list(actions.map { action in
            action.type == .shift
                ? t("push and go to \(action.to ?? 0)", "empilhar e ir para \(action.to ?? 0)")
                : t("reduce by \(code(table.rules[action.rule ?? 0].text))", "reduzir por \(code(table.rules[action.rule ?? 0].text))")
        }, language: language)
    }

    private mutating func record(_ kind: Step.Kind, cells: [Cell] = [], path: [Node] = [], fresh: Node? = nil, _ message: String) {
        prune()
        steps.append(Step(
            kind: kind, consumed: position, nodes: nodes,
            edges: links.map { PlacedEdge(from: $0.from, to: $0.to, lane: $0.lane, trees: texts(of: $0.label)) },
            tops: pending + ready.filter { !pending.contains($0) }, cells: cells, path: path, fresh: fresh, message: message
        ))
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }
    private func code(_ text: String) -> String { TraceText.code(text) }
}
