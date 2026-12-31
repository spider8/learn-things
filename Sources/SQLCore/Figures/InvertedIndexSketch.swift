/// Um índice invertido: para cada item, a lista dos documentos que o contêm.
///
/// Os documentos vêm de quem desenha, e um item pode ser uma chave de `jsonb`, um lexema ou um trigrama:
/// a mesma figura serve aos capítulos 10 e 14.
package struct InvertedIndexSketch: Sendable {
    package enum Kind: Sendable { case key, value, path, word }
    package struct Item: Hashable, Sendable {
        package let kind: Kind, text: String
        package init(_ kind: Kind, _ text: String) { self.kind = kind; self.text = text }
    }
    package struct Document: Identifiable, Sendable {
        package let id: Int, text: String, items: Set<Item>
        package init(id: Int, text: String, items: Set<Item>) { self.id = id; self.text = text; self.items = items }
    }
    package struct Question: Sendable {
        package let sql: String
        /// Os itens que a pergunta pede ao índice; `nil` se nenhum item responde a ela.
        package let items: [Item]?
        /// Os documentos que satisfazem a condição de verdade.
        package let matches: Set<Int>
        package init(sql: String, items: [Item]?, matches: Set<Int>) { self.sql = sql; self.items = items; self.matches = matches }
    }

    package let documents: [Document], question: Question

    package init(documents: [Document], question: Question) {
        self.documents = documents
        self.question = question
    }

    package func postings(_ item: Item) -> [Int] { documents.filter { $0.items.contains(item) }.map(\.id) }
    package var itemCount: Int { documents.reduce(into: Set()) { $0.formUnion($1.items) }.count }

    /// Quem está em todas as listas pedidas. É o que o índice entrega, antes de o servidor abrir os documentos.
    package var candidates: [Int] {
        guard let items = question.items else { return documents.map(\.id) }
        return documents.filter { $0.items.isSuperset(of: items) }.map(\.id)
    }
    package var kept: [Int] { candidates.filter(question.matches.contains) }
    package var dropped: [Int] { candidates.filter { !question.matches.contains($0) } }
}

/// Os documentos de `events` da figura do capítulo 10, com o que cada classe de operadores tira deles.
package struct EventSketch: Sendable {
    package enum Class: String, CaseIterable, Sendable { case keysAndValues = "jsonb_ops", paths = "jsonb_path_ops" }
    package enum Ask: String, CaseIterable, Sendable {
        case contains = #"doc @> '{"device": {"os": "ios"}}'"#, hasKey = "doc ? 'value'", greater = "(doc ->> 'value')::numeric > 5"
    }

    package struct Event: Sendable {
        package let id: Int, country: String, type: String, system: String, amount: Double?, origin: String?

        package var json: String {
            var fields = [#""country": "\#(country)""#, #""type": "\#(type)""#]
            if let amount { fields.append(#""value": \#(amount)"#) }
            fields.append(#""device": {"os": "\#(system)"}"#)
            if let origin { fields.append(#""origin": "\#(origin)""#) }
            return "{" + fields.joined(separator: ", ") + "}"
        }

        /// Os caminhos até cada valor.
        fileprivate var leaves: [(path: [String], value: String)] {
            [(["country"], country), (["type"], type), (["device", "os"], system)]
                + (amount.map { [(["value"], "\($0)")] } ?? []) + (origin.map { [(["origin"], $0)] } ?? [])
        }

        package func items(_ of: Class) -> Set<InvertedIndexSketch.Item> {
            switch of {
            case .keysAndValues: Set(leaves.flatMap { $0.path.map { .init(.key, $0) } + [.init(.value, $0.value)] })
            case .paths: Set(leaves.map { .init(.path, $0.path.joined(separator: ".") + " = " + $0.value) })
            }
        }
    }

    package static func index(_ of: Class, _ ask: Ask) -> InvertedIndexSketch {
        let items: [InvertedIndexSketch.Item]? = switch (ask, of) {
        case (.contains, .keysAndValues): [.init(.key, "device"), .init(.key, "os"), .init(.value, "ios")]
        case (.contains, .paths): [.init(.path, "device.os = ios")]
        case (.hasKey, .keysAndValues): [.init(.key, "value")]
        case (.hasKey, .paths), (.greater, _): nil
        }
        let matches = events.filter {
            switch ask {
            case .contains: $0.system == "ios"
            case .hasKey: $0.amount != nil
            case .greater: ($0.amount ?? 0) > 5
            }
        }
        return InvertedIndexSketch(documents: events.map { .init(id: $0.id, text: $0.json, items: $0.items(of)) },
                                   question: .init(sql: ask.rawValue, items: items, matches: Set(matches.map(\.id))))
    }

    /// Os seis primeiros da tabela, sem `user_account` e `app`, e um sétimo inventado, com `ios` no lugar errado.
    package static let events = [
        Event(id: 1, country: "BR", type: "busca", system: "android", amount: nil, origin: nil),
        Event(id: 2, country: "BR", type: "compra", system: "android", amount: 7.4, origin: nil),
        Event(id: 3, country: "AR", type: "visita", system: "ios", amount: nil, origin: nil),
        Event(id: 4, country: "PT", type: "login", system: "ios", amount: nil, origin: nil),
        Event(id: 5, country: "US", type: "clique", system: "ios", amount: nil, origin: nil),
        Event(id: 6, country: "BR", type: "busca", system: "linux", amount: nil, origin: nil),
        Event(id: 7, country: "US", type: "visita", system: "linux", amount: nil, origin: "ios"),
    ]
}
