import Foundation

/// Onde um resultado da busca abre: a rota e a âncora que o curso aceita em `-route` e `-anchor`.
public struct SearchTarget: Sendable, Hashable {
    public let route: String
    public let anchor: String?

    public init(route: String, anchor: String? = nil) {
        self.route = route
        self.anchor = anchor
    }
}

/// Uma linha do índice da busca: um trecho de um curso que abre num lugar só. Cada curso entrega
/// os seus (`CourseEntry.search`), num idioma, fora da thread principal.
public struct SearchDocument: Sendable, Equatable {
    public enum Kind: Sendable, Hashable {
        case section, exercise, question, glossary, reading, checkpoint
    }

    public let kind: Kind
    public let title: String
    /// O capítulo ou a parte, já no idioma; `nil` onde o título basta.
    public let place: String?
    /// O texto corrido, sem marcação. Nunca a solução, as dicas ou os testes.
    public let text: String
    public let target: SearchTarget

    public init(kind: Kind, title: String, place: String? = nil, text: String, target: SearchTarget) {
        self.kind = kind
        self.title = title
        self.place = place
        self.text = text
        self.target = target
    }
}

/// O que o aluno digitou: as palavras, já dobradas, e o curso, quando começa com `sql:`.
public struct SearchQuery: Sendable, Equatable {
    public let course: CourseID?
    public let terms: [String]

    public init(_ raw: String) {
        var rest = Substring(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        var course: CourseID?
        if let colon = rest.firstIndex(of: ":"),
           let id = CourseID(rawValue: rest[..<colon].lowercased()) {
            course = id
            rest = rest[rest.index(after: colon)...]
        }
        self.course = course
        terms = SearchIndex.fold(String(rest)).split(whereSeparator: { !SearchIndex.isWordCharacter($0) }).map(String.init)
    }

    public var isEmpty: Bool { terms.isEmpty }
}

/// Um resultado: o documento e o trecho do texto em volta do primeiro acerto.
public struct SearchHit: Sendable, Identifiable {
    public let course: CourseID
    public let document: SearchDocument
    public let score: Int
    /// Uma linha do texto, com reticências onde foi cortada; vazia quando o acerto foi só no
    /// título ou no lugar.
    public let snippet: String
    /// As palavras da busca dentro de `snippet`, para o negrito.
    public let marks: [Range<String.Index>]

    public var id: String { "\(course.rawValue)/\(document.target.route)#\(document.target.anchor ?? "")#\(document.title)" }
}

/// O índice dos seis cursos num idioma. Dobra maiúsculas e acentos uma vez, na montagem; cada
/// busca só percorre as cópias dobradas.
///
/// Cada palavra da busca precisa casar com o começo de uma palavra do documento, no título, no
/// lugar ou no texto. Casar no título vale mais que no lugar, e este mais que no texto; a palavra
/// inteira vale o dobro do prefixo, e a frase inteira, como foi digitada, ganha um bônus. Com
/// pontos iguais vale a ordem dos cursos e de cada curso.
public struct SearchIndex: Sendable {
    public static let limit = 50

    private struct Entry: Sendable {
        let course: CourseID
        let document: SearchDocument
        let title: String
        let place: String
        let text: String
    }

    private let entries: [Entry]

    public init(_ courses: [(CourseID, [SearchDocument])]) {
        entries = courses.flatMap { course, documents in
            documents.map {
                Entry(course: course, document: $0, title: Self.fold($0.title), place: Self.fold($0.place ?? ""), text: Self.fold($0.text))
            }
        }
    }

    public var count: Int { entries.count }

    public func search(_ query: SearchQuery, limit: Int = Self.limit) -> [SearchHit] {
        guard !query.isEmpty else { return [] }
        let phrase = query.terms.joined(separator: " ")
        var scored: [(index: Int, score: Int)] = []
        for (index, entry) in entries.enumerated() {
            if let course = query.course, entry.course != course { continue }
            guard let score = Self.score(entry, terms: query.terms, phrase: phrase) else { continue }
            scored.append((index, score))
        }
        scored.sort { $0.score != $1.score ? $0.score > $1.score : $0.index < $1.index }
        return scored.prefix(limit).map { index, score in
            let entry = entries[index]
            let (snippet, marks) = Self.snippet(entry.document.text, terms: query.terms)
            return SearchHit(course: entry.course, document: entry.document, score: score, snippet: snippet, marks: marks)
        }
    }

    private static func score(_ entry: Entry, terms: [String], phrase: String) -> Int? {
        var total = 0
        for term in terms {
            let best = [(entry.title, 10), (entry.place, 3), (entry.text, 1)]
                .compactMap { field, weight in match(term, in: field).map { $0 * weight } }
                .max()
            guard let best else { return nil }
            total += best
        }
        if terms.count > 1 {
            if entry.title.contains(phrase) { total += 20 * terms.count }
            else if entry.text.contains(phrase) { total += 2 * terms.count }
        }
        return total
    }

    /// 2 se `term` aparece como palavra inteira em `field`, 1 se só como começo de uma palavra.
    private static func match(_ term: String, in field: String) -> Int? {
        var best: Int?
        var from = field.startIndex
        while let range = field.range(of: term, options: .literal, range: from..<field.endIndex) {
            let startsWord = range.lowerBound == field.startIndex || !isWordCharacter(field[field.index(before: range.lowerBound)])
            if startsWord {
                let endsWord = range.upperBound == field.endIndex || !isWordCharacter(field[range.upperBound])
                if endsWord { return 2 }
                best = 1
            }
            from = field.index(after: range.lowerBound)
        }
        return best
    }

    /// Uma linha em volta do primeiro acerto no texto, cortada em palavras inteiras.
    static func snippet(_ text: String, terms: [String]) -> (String, [Range<String.Index>]) {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let first = terms.compactMap { wordStart($0, in: text, options: options) }.min { $0.lowerBound < $1.lowerBound }
        guard let first else { return ("", []) }
        var start = text.index(first.lowerBound, offsetBy: -60, limitedBy: text.startIndex) ?? text.startIndex
        var end = text.index(first.lowerBound, offsetBy: 120, limitedBy: text.endIndex) ?? text.endIndex
        if start > text.startIndex, let space = text[start..<first.lowerBound].firstIndex(where: \.isWhitespace) {
            start = text.index(after: space)
        }
        if end < text.endIndex, let space = text[first.upperBound..<end].lastIndex(where: \.isWhitespace) {
            end = space
        }
        let body = text[start..<end].replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let snippet = (start > text.startIndex ? "…" : "") + body + (end < text.endIndex ? "…" : "")
        var marks: [Range<String.Index>] = []
        for term in terms {
            var from = snippet.startIndex
            while let range = wordStart(term, in: snippet, from: from, options: options) {
                marks.append(range)
                from = range.upperBound
            }
        }
        return (snippet, marks.sorted { $0.lowerBound < $1.lowerBound })
    }

    private static func wordStart(_ term: String, in text: String, from: String.Index? = nil, options: String.CompareOptions) -> Range<String.Index>? {
        var from = from ?? text.startIndex
        while from < text.endIndex, let range = text.range(of: term, options: options, range: from..<text.endIndex) {
            if range.lowerBound == text.startIndex || !isWordCharacter(text[text.index(before: range.lowerBound)]) {
                return range
            }
            from = range.upperBound
        }
        return nil
    }

    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    static func isWordCharacter(_ c: Character) -> Bool {
        c.isLetter || c.isNumber || c == "_"
    }
}
