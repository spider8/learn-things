import LearnCore

/// The chapter's Earley running one item at a time. Each step says which item was handled and which
/// one entered because of it, and "completer" has a step just for going back to the origin, which
/// is the part that gets lost when the sets show up ready-made. The test compares the sets with
/// those of `Engine.earley`.
public struct EarleyTrace: Sendable {
    public enum Grammar: String, CaseIterable, Sendable, Identifiable {
        /// `S → S "+" S | n`: each sum can group in more than one way.
        case ambiguous
        /// `S → S "+" n | n`: only to the left.
        case unambiguous
        /// `S → A B A`, with `A` and `B` that may be empty.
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
        /// Only the direct empty rules: in these grammars no nullable depends on another.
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

    /// An item in a set: the set and the order in which it entered.
    public struct Place: Hashable, Sendable {
        public let set: Int
        public let index: Int
    }

    public enum Reason: Sendable { case start, predict, scan, complete }

    public struct Entry: Sendable, Identifiable {
        public let item: Item
        public let place: Place
        public let reason: Reason
        /// The step in which it entered.
        public let step: Int
        /// In how many ways the item was formed, with each one's step and the two items that gave
        /// it: the one that finished and the one waiting for it.
        public fileprivate(set) var ways: [Way]
        public var id: Place { place }
    }

    public struct Way: Sendable, Hashable {
        public let step: Int
        /// The item the loop was handling; nil at the start.
        public let cause: Place?
        /// Who was waiting, in the origin set. Only in "completer".
        public let waiting: Place?
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case start, predict, scan, lookBack, complete, accept, reject }
        public let kind: Kind
        /// The item the loop is handling.
        public let current: Place?
        /// The item that entered, or that gained one more way; nil when the derivation was already counted.
        public let added: Place?
        /// In `lookBack`: the origin set and who is waiting there.
        public let origin: Int?
        public let waiting: [Place]
        /// Short HTML, with <code>.
        public let message: String
    }

    public let grammar: Grammar
    public let words: [String]
    public private(set) var sets: [[Entry]]
    public private(set) var steps: [Step] = []
    public private(set) var accepted = false

    /// What the drawing shows side by side. The same chapter's CYK uses the same cap.
    public static let limit = TypingLimit.tokens(7) { words(in: $0).count }

    public static func words(in source: String) -> [String] { source.filter { !$0.isWhitespace }.map(String.init) }

    /// - advancesNullable: Aycock and Horspool's fix: predicting a nullable nonterminal also
    ///   advances whoever was waiting for it.
    public init(grammar: Grammar, source: String, advancesNullable: Bool = false, language: AppLanguage) {
        self.grammar = grammar
        words = Self.words(in: source)
        sets = Array(repeating: [], count: words.count + 1)
        run(advancesNullable: advancesNullable, language)
    }

    /// The items of a set that already exist at a step.
    public func entries(in set: Int, through step: Int) -> [Entry] { sets[set].filter { $0.step <= step } }

    public func entry(_ place: Place) -> Entry { sets[place.set][place.index] }

    public func isFinal(_ entry: Entry) -> Bool {
        entry.place.set == words.count && entry.item.rule.lhs == "S" && entry.item.isComplete && entry.item.origin == 0
    }

    // MARK: - The algorithm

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
            // Those that went past an empty when predicting and haven't had that empty completed yet.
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
                        : t("\(article(lhs)) \(code(lhs)) from \(item.origin) to \(k)", "um \(code(lhs)) de \(item.origin) a \(k)")
                    steps.append(Step(kind: .lookBack, current: current, added: nil, origin: item.origin, waiting: waiting, message: waiting.isEmpty
                        ? t("\(show(item)) is \(stretch). Back in set \(item.origin), nobody was waiting for \(code(lhs)).", "\(show(item)) é \(stretch). Lá no conjunto \(item.origin), ninguém esperava \(code(lhs)).")
                        : t("\(show(item)) is \(stretch). Who was waiting for \(article(lhs)) \(code(lhs)) in set \(item.origin)?", "\(show(item)) é \(stretch). Quem esperava um \(code(lhs)) no conjunto \(item.origin)?")))
                    for place in waiting {
                        let parent = entry(place).item
                        // The empty being completed now is the one prediction had already skipped:
                        // the same derivation.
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
    /// The English article before a letter's name: "an S", "a B".
    private func article(_ symbol: String) -> String { "AEFHILMNORSX".contains(symbol.prefix(1)) ? "an" : "a" }
    private func show(_ item: Item) -> String { TraceText.code(item.description) }
}

extension EarleyTrace.Item: CustomStringConvertible {
    /// `S → S + • S`, without the origin, which each drawing shows in its own way.
    public var description: String {
        var parts = rule.rhs
        parts.insert("•", at: dot)
        return "\(rule.lhs) → " + parts.joined(separator: " ")
    }
}
