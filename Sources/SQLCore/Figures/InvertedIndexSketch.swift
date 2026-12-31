/// An inverted index: for each item, the list of documents that contain it.
///
/// The documents come from whoever draws, and an item can be a `jsonb` key, a lexeme, or a trigram:
/// the same figure serves chapters 10 and 14.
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
        /// The items the question asks the index for; `nil` if no item answers it.
        package let items: [Item]?
        /// The documents that actually satisfy the condition.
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

    /// Those that are in all the requested lists. That is what the index returns, before the server
    /// opens the documents.
    package var candidates: [Int] {
        guard let items = question.items else { return documents.map(\.id) }
        return documents.filter { $0.items.isSuperset(of: items) }.map(\.id)
    }
    package var kept: [Int] { candidates.filter(question.matches.contains) }
    package var dropped: [Int] { candidates.filter { !question.matches.contains($0) } }
}

/// The `events` documents of the chapter 10 figure, with what each operator class takes from them.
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

        /// The paths to each value.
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

    /// The first six of the table, without `user_account` and `app`, and a made-up seventh, with
    /// `ios` in the wrong place.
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
