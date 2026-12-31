import Foundation

/// The sentence from chapter 10 and the searches in `faq`, by text search configuration.
package struct SearchSketch: Sendable {
    package enum Configuration: String, CaseIterable, Sendable { case portuguese, simple, english, noAccent = "pt_without_accent" }
    package enum Query: String, CaseIterable, Sendable {
        case cancelamento, cartao, notebook, phrase = "\"prazo de entrega\"", reversed = "\"entrega prazo\""
        package var words: [String] { rawValue.replacingOccurrences(of: "\"", with: "").components(separatedBy: " ") }
    }

    package let configuration: Configuration

    package init(_ configuration: Configuration) { self.configuration = configuration }

    /// What comes out of the dictionary; `nil` for a stop word.
    package func lexeme(_ word: String) -> String? {
        let low = word.lowercased()
        switch configuration {
        case .simple: return low
        case .english: return Self.english[low] ?? low
        case .portuguese: return Self.portuguese[low] ?? low
        // The accent is removed before the dictionary sees the word, and "nao" is no longer the
        // stop word "não".
        case .noAccent: return low == "não" ? "nao" : low == "cartao" ? "carta" : Self.portuguese[low] ?? low
        }
    }

    package var vector: [(lexeme: String, position: Int)] {
        Self.words.enumerated().compactMap { i, word in lexeme(word).map { ($0, i + 1) } }.sorted { $0.0 < $1.0 }
    }

    /// In a quoted phrase, the distance also counts the word that was removed.
    package func tsquery(_ query: Query) -> String {
        var text = "", gap = 0
        for word in query.words {
            gap += 1
            guard let lexeme = lexeme(word) else { continue }
            text += (text.isEmpty ? "" : gap == 1 ? " <-> " : " <\(gap)> ") + "'\(lexeme)'"
            gap = 0
        }
        return text
    }

    /// The `faq` questions the search finds, and those an `ILIKE '%…%'` would find.
    package func found(_ query: Query) -> [Int] {
        let stems = configuration == .portuguese || configuration == .noAccent
        switch query {
        case .cancelamento: return stems ? [6] : []
        case .cartao: return configuration == .noAccent ? [3, 6, 11] : []
        case .notebook: return configuration == .english ? [7, 10] : [10]
        case .phrase: return [1]
        case .reversed: return []
        }
    }
    package static func like(_ query: Query) -> [Int] {
        switch query {
        case .cancelamento, .cartao, .reversed: []
        case .notebook: [7, 10]
        case .phrase: [1]
        }
    }

    package static let words = ["Os", "pedidos", "não", "enviados", "podem", "ser", "cancelados"]
    package static let faq = [1: "Qual o prazo de entrega?", 3: "Quais formas de pagamento são aceitas?", 6: "Como cancelar um pedido?", 7: "Os produtos têm garantia?", 10: "Meu notebook chegou com defeito, e agora?", 11: "Posso pagar com cartão de débito?"]

    private static let portuguese: [String: String?] = [
        "os": nil, "pedidos": "ped", "não": nil, "enviados": "envi", "podem": "pod", "ser": "ser", "cancelados": "cancel",
        "cancelamento": "cancel", "cartao": "carta", "prazo": "praz", "de": nil, "entrega": "entreg",
    ]
    private static let english = ["pedidos": "pedido", "enviados": "enviado", "cancelados": "cancelado"]
}

/// `pg_trgm` similarity: the trigrams in common over all that appear.
package struct TrigramSketch: Sendable {
    package let left: Set<String>, right: Set<String>

    package init(_ left: String, _ right: String) {
        self.left = Self.trigrams(left)
        self.right = Self.trigrams(right)
    }

    package var shared: Set<String> { left.intersection(right) }
    package var similarity: Double { left.isEmpty && right.isEmpty ? 0 : Double(shared.count) / Double(left.union(right).count) }

    /// Each word in lowercase, with two spaces before and one after.
    package static func trigrams(_ text: String) -> Set<String> {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.reduce(into: []) { set, word in
            let padded = Array("  " + word + " ")
            for i in 0..<(padded.count - 2) { set.insert(String(padded[i..<(i + 3)])) }
        }
    }
}

/// The bookings of March 10, in half hours, and a new one against the exclusion constraint.
package struct BookingSketch: Sendable {
    package struct Period: Hashable, Sendable {
        /// In half hours since midnight.
        package let start: Int, end: Int
        package init(_ start: Int, _ end: Int) { self.start = start; self.end = end }
    }
    package struct Booking: Identifiable, Sendable { package let id: Int, room: Int, name: String, period: Period }
    package struct Free: Hashable, Sendable { package let period: Period, startsClosed: Bool, endsClosed: Bool }

    package let period: Period, room: Int
    /// `[]` instead of `[)`: the end instant is included too.
    package let closed: Bool

    package init(period: Period, room: Int, closed: Bool) {
        self.period = period
        self.room = room
        self.closed = closed
    }

    /// `&&`: the two have an instant in common.
    package func overlaps(_ a: Period, _ b: Period) -> Bool {
        closed ? a.start <= b.end && b.start <= a.end : a.start < b.end && b.start < a.end
    }
    /// `-|-`: one ends exactly where the other starts, without sharing the instant.
    package func touches(_ a: Period, _ b: Period) -> Bool { !closed && (a.end == b.start || b.end == a.start) }

    package func conflicts(_ booking: Booking) -> Bool { booking.room == room && overlaps(booking.period, period) }
    package var conflict: [Booking] { Self.bookings.filter(conflicts) }

    /// Business hours minus the union of the room's bookings.
    package var free: [Free] {
        var spans: [Free] = [], from = Self.day.start, open = true
        for booking in Self.bookings where booking.room == room {
            if booking.period.start > from { spans.append(Free(period: Period(from, booking.period.start), startsClosed: open, endsClosed: false)) }
            from = booking.period.end
            open = !closed
        }
        if from < Self.day.end { spans.append(Free(period: Period(from, Self.day.end), startsClosed: open, endsClosed: closed)) }
        return spans
    }

    package static let day = Period(16, 36)
    package static let bookings = [
        Booking(id: 1, room: 1, name: "Ana", period: Period(18, 20)), Booking(id: 2, room: 1, name: "Bruno", period: Period(20, 23)), Booking(id: 3, room: 1, name: "Carla", period: Period(28, 30)),
        Booking(id: 4, room: 2, name: "Diego", period: Period(19, 24)), Booking(id: 5, room: 2, name: "Elisa", period: Period(26, 27)),
    ]
    package static func clock(_ half: Int) -> String { (half < 20 ? "0" : "") + "\(half / 2):\(half % 2 == 0 ? "00" : "30")" }
}
