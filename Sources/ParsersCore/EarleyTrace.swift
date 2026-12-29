import LearnCore

/// O Earley do capítulo rodando um item por vez. Cada passo diz qual item foi tratado e qual
/// entrou por causa dele, e o "completar" tem um passo só para a volta à origem, que é a parte
/// que se perde quando os conjuntos aparecem prontos. O teste compara os conjuntos com os de
/// `Engine.earley`.
public struct EarleyTrace: Sendable {
    public enum Grammar: String, CaseIterable, Sendable, Identifiable {
        /// `S → S "+" S | n`: cada soma pode agrupar de mais de um jeito.
        case ambiguous
        /// `S → S "+" n | n`: só à esquerda.
        case unambiguous
        /// `S → A B A`, com `A` e `B` que podem ser vazios.
        case nullable

        public var id: String { rawValue }

        public struct Rule: Sendable, Hashable {
            public let lhs: String
            public let rhs: [String]
        }

        public var rules: [Rule] {
            switch self {
            case .ambiguous: [Rule(lhs: "S", rhs: ["S", "+", "S"]), Rule(lhs: "S", rhs: ["n"])]
            case .unambiguous: [Rule(lhs: "S", rhs: ["S", "+", "n"]), Rule(lhs: "S", rhs: ["n"])]
            case .nullable: [
                Rule(lhs: "S", rhs: ["A", "B", "A"]), Rule(lhs: "A", rhs: ["a"]), Rule(lhs: "A", rhs: []),
                Rule(lhs: "B", rhs: ["b"]), Rule(lhs: "B", rhs: []),
            ]
            }
        }

        public var samples: [String] {
            switch self {
            case .ambiguous, .unambiguous: ["n + n + n", "n + n", "n + + n"]
            case .nullable: ["", "a", "a b a"]
            }
        }

        public func isNonterminal(_ symbol: String) -> Bool { rules.contains { $0.lhs == symbol } }
        /// Só as regras vazias diretas: nestas gramáticas nenhum anulável depende de outro.
        func isNullable(_ symbol: String) -> Bool { rules.contains { $0.lhs == symbol && $0.rhs.isEmpty } }
    }

    public struct Item: Hashable, Sendable {
        public let rule: Grammar.Rule
        public let dot: Int
        public let origin: Int

        public var next: String? { dot < rule.rhs.count ? rule.rhs[dot] : nil }
        public var isComplete: Bool { next == nil }
        var advanced: Item { Item(rule: rule, dot: dot + 1, origin: origin) }
    }

    /// Um item num conjunto: o conjunto e a ordem em que ele entrou.
    public struct Place: Hashable, Sendable {
        public let set: Int
        public let index: Int
    }

    public enum Reason: Sendable { case start, predict, scan, complete }

    public struct Entry: Sendable, Identifiable {
        public let item: Item
        public let place: Place
        public let reason: Reason
        /// O passo em que entrou.
        public let step: Int
        /// De quantos jeitos o item se formou, com o passo de cada um e os dois itens que o deram:
        /// o que terminou e o que esperava por ele.
        public fileprivate(set) var ways: [Way]
        public var id: Place { place }
    }

    public struct Way: Sendable, Hashable {
        public let step: Int
        /// O item que o laço estava tratando; nil no começo.
        public let cause: Place?
        /// Quem esperava, no conjunto de origem. Só no "completar".
        public let waiting: Place?
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case start, predict, scan, lookBack, complete, accept, reject }
        public let kind: Kind
        /// O item que o laço está tratando.
        public let current: Place?
        /// O item que entrou, ou que ganhou mais uma forma; nil quando a derivação já estava contada.
        public let added: Place?
        /// No `lookBack`: o conjunto de origem e quem espera lá.
        public let origin: Int?
        public let waiting: [Place]
        /// HTML curto, com <code>.
        public let message: String
    }

    public let grammar: Grammar
    public let words: [String]
    public private(set) var sets: [[Entry]]
    public private(set) var steps: [Step] = []
    public private(set) var accepted = false

    /// O máximo de tokens que o desenho mostra lado a lado.
    public static let maxWords = 7

    public static func words(in source: String) -> [String] { source.filter { !$0.isWhitespace }.map(String.init) }

    /// O começo do texto que cabe em `maxWords` tokens.
    public static func limited(_ source: String) -> String {
        var words = 0
        return String(source.prefix { character in
            if !character.isWhitespace { words += 1 }
            return words <= maxWords
        })
    }

    /// - advancesNullable: o conserto de Aycock e Horspool: prever um não-terminal anulável também
    ///   avança quem o esperava.
    public init(grammar: Grammar, source: String, advancesNullable: Bool = false, language: AppLanguage) {
        self.grammar = grammar
        words = Array(Self.words(in: source).prefix(Self.maxWords))
        sets = Array(repeating: [], count: words.count + 1)
        run(advancesNullable: advancesNullable, language)
    }

    /// Os itens de um conjunto que já existem num passo.
    public func entries(in set: Int, through step: Int) -> [Entry] { sets[set].filter { $0.step <= step } }

    public func entry(_ place: Place) -> Entry { sets[place.set][place.index] }

    public func isFinal(_ entry: Entry) -> Bool {
        entry.place.set == words.count && entry.item.rule.lhs == "S" && entry.item.isComplete && entry.item.origin == 0
    }

    // MARK: - O algoritmo

    private mutating func run(advancesNullable: Bool, _ language: AppLanguage) {
        func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }
        for rule in grammar.rules where rule.lhs == "S" {
            let item = Item(rule: rule, dot: 0, origin: 0)
            add(item, to: 0, as: .start, cause: nil, kind: .start, message: t(
                "Set 0 starts with every production of \(code("S")): \(show(item)), begun at 0.",
                "O conjunto 0 começa com todas as produções de \(code("S")): \(show(item)), iniciada em 0."
            ))
        }
        for k in sets.indices {
            // Quem passou por um vazio ao prever e ainda não teve esse vazio completado.
            var skipped: Set<Place> = []
            var i = 0
            while i < sets[k].count {
                let current = sets[k][i].place
                let item = sets[k][i].item
                if let next = item.next {
                    if grammar.isNonterminal(next) {
                        for rule in grammar.rules where rule.lhs == next {
                            let new = Item(rule: rule, dot: 0, origin: k)
                            guard !contains(new, in: k) else { continue }
                            add(new, to: k, as: .predict, cause: current, kind: .predict, message: t(
                                "\(show(item)) expects \(code(next)) here. Predict: \(show(new)), begun at \(k).",
                                "\(show(item)) espera \(code(next)) aqui. Prever: \(show(new)), iniciada em \(k)."
                            ))
                        }
                        if advancesNullable, grammar.isNullable(next), !contains(item.advanced, in: k) {
                            skipped.insert(current)
                            add(item.advanced, to: k, as: .predict, cause: current, kind: .predict, message: t(
                                "\(code(next)) can be empty, so \(show(item)) also moves its dot past it right away.",
                                "\(code(next)) pode ser vazio, então \(show(item)) também passa o ponto por ele na hora."
                            ))
                        }
                    } else if k < words.count, words[k] == next {
                        add(item.advanced, to: k + 1, as: .scan, cause: current, kind: .scan, message: t(
                            "\(show(item)) expects \(code(next)), and that's the next token. Scan: the dot moves on and the item goes to set \(k + 1).",
                            "\(show(item)) espera \(code(next)), e é esse o próximo token. Ler: o ponto anda e o item vai para o conjunto \(k + 1)."
                        ))
                    }
                } else {
                    let lhs = item.rule.lhs
                    let waiting = sets[item.origin].filter { $0.item.next == lhs }.map(\.place)
                    let stretch = item.origin == k
                        ? t("an empty \(code(lhs)) at \(k)", "um \(code(lhs)) vazio em \(k)")
                        : t("an \(code(lhs)) from \(item.origin) to \(k)", "um \(code(lhs)) de \(item.origin) a \(k)")
                    steps.append(Step(kind: .lookBack, current: current, added: nil, origin: item.origin, waiting: waiting, message: waiting.isEmpty
                        ? t("\(show(item)) is \(stretch). Back in set \(item.origin), nobody was waiting for \(code(lhs)).", "\(show(item)) é \(stretch). Lá no conjunto \(item.origin), ninguém esperava \(code(lhs)).")
                        : t("\(show(item)) is \(stretch). Who was waiting for an \(code(lhs)) in set \(item.origin)?", "\(show(item)) é \(stretch). Quem esperava um \(code(lhs)) no conjunto \(item.origin)?")))
                    for place in waiting {
                        let parent = entry(place).item
                        // O vazio que se completa agora é o que a previsão já tinha pulado: a mesma derivação.
                        if skipped.remove(place) != nil {
                            steps.append(Step(kind: .complete, current: current, added: nil, origin: item.origin, waiting: [place], message: t(
                                "\(show(parent)) was waiting, but it already moved past \(code(lhs)) when it was predicted. It's the same derivation: nothing changes.",
                                "\(show(parent)) esperava, mas já passou por \(code(lhs)) quando ele foi previsto. É a mesma derivação: nada muda."
                            )))
                            continue
                        }
                        let again = contains(parent.advanced, in: k)
                        add(parent.advanced, to: k, as: .complete, cause: current, waiting: place, kind: .complete, message: again
                            ? t("\(show(parent)) was waiting too, but \(show(parent.advanced)) is already in set \(k): there's a second way to get here.", "\(show(parent)) também esperava, mas \(show(parent.advanced)) já está no conjunto \(k): há mais uma forma de chegar aqui.")
                            : t("\(show(parent)) was waiting in set \(item.origin). Complete: \(show(parent.advanced)) enters set \(k), still begun at \(parent.origin).", "\(show(parent)) esperava no conjunto \(item.origin). Completar: \(show(parent.advanced)) entra no conjunto \(k), ainda iniciada em \(parent.origin)."))
                    }
                }
                i += 1
            }
        }
        let final = sets[words.count].first(where: isFinal)
        accepted = final != nil
        if let final {
            steps.append(Step(kind: .accept, current: final.place, added: nil, origin: nil, waiting: [], message: t(
                "The last set has \(show(final.item)) begun at 0: the input is an \(code("S")) from start to end.",
                "O último conjunto tem \(show(final.item)) iniciada em 0: a entrada é um \(code("S")) do começo ao fim."
            )))
        } else if let empty = sets.firstIndex(where: \.isEmpty) {
            steps.append(Step(kind: .reject, current: nil, added: nil, origin: nil, waiting: [], message: t(
                "Set \(empty) is empty: no item could scan token \(empty). The input is rejected there.",
                "O conjunto \(empty) está vazio: nenhum item conseguiu ler o token \(empty). A entrada é recusada ali."
            )))
        } else {
            steps.append(Step(kind: .reject, current: nil, added: nil, origin: nil, waiting: [], message: t(
                "No complete \(code("S")) begun at 0 in the last set: the input is rejected.",
                "Nenhum \(code("S")) completo iniciado em 0 no último conjunto: a entrada é recusada."
            )))
        }
    }

    private func contains(_ item: Item, in set: Int) -> Bool { sets[set].contains { $0.item == item } }

    private mutating func add(_ item: Item, to set: Int, as reason: Reason, cause: Place?, waiting: Place? = nil, kind: Step.Kind, message: String) {
        let way = Way(step: steps.count, cause: cause, waiting: waiting)
        let index: Int
        if let known = sets[set].firstIndex(where: { $0.item == item }) {
            index = known
            sets[set][known].ways.append(way)
        } else {
            index = sets[set].count
            sets[set].append(Entry(item: item, place: Place(set: set, index: index), reason: reason, step: steps.count, ways: [way]))
        }
        steps.append(Step(kind: kind, current: cause, added: Place(set: set, index: index), origin: waiting?.set, waiting: [waiting].compactMap { $0 }, message: message))
    }

    private func code(_ text: String) -> String { TraceText.code(text) }
    private func show(_ item: Item) -> String { TraceText.code(item.description) }
}

extension EarleyTrace.Item: CustomStringConvertible {
    /// `S → S + • S`, sem a origem, que cada desenho mostra a seu modo.
    public var description: String {
        var parts = rule.rhs
        parts.insert("•", at: dot)
        return "\(rule.lhs) → " + parts.joined(separator: " ")
    }
}
