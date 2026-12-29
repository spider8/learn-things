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
        /// O próprio curso, a Visão geral dele, e as telas que não são de ler nem de resolver: laboratórios, Rascunho.
        case course, overview, tool
        /// Uma anotação sua, buscada à parte do índice dos cursos.
        case note
    }

    public let kind: Kind
    public let title: String
    /// Outro nome que também acha o documento, como o do outro idioma. Não aparece.
    public let alias: String?
    /// O capítulo ou a parte, já no idioma; `nil` onde o título basta.
    public let place: String?
    /// O texto corrido, sem marcação. Nunca a solução, as dicas ou os testes.
    public let text: String
    public let target: SearchTarget

    public init(kind: Kind, title: String, alias: String? = nil, place: String? = nil, text: String, target: SearchTarget) {
        self.kind = kind
        self.title = title
        self.alias = alias
        self.place = place
        self.text = text
        self.target = target
    }
}

extension SearchDocument {
    /// O curso e as telas dele (a Visão geral, o Rascunho, os laboratórios), a partir das telas que ele declara nos dois idiomas. O que é
    /// de ler ou de resolver tem dois-pontos na rota ("chapter:c20") e chega por `CourseEntry.search`.
    public static func screens(of course: CourseID, places: [CoursePlace], otherPlaces: [CoursePlace], language: AppLanguage) -> [SearchDocument] {
        let other = language == .en ? AppLanguage.pt : .en
        let names = Dictionary(otherPlaces.map { ($0.route, $0.title) }, uniquingKeysWith: { first, _ in first })
        let home = SearchDocument(kind: .course, title: course.title(language), alias: course.title(other),
                                  text: course.tagline(language), target: SearchTarget(route: ProgressTally.overviewRoute))
        return [home] + places.filter { !$0.route.contains(":") }.map {
            SearchDocument(kind: $0.route == ProgressTally.overviewRoute ? .overview : .tool, title: $0.title, alias: names[$0.route], place: $0.place, text: "", target: SearchTarget(route: $0.route))
        }
    }
}

/// O que o aluno digitou: as palavras, já dobradas, os trechos de código como foram escritos, e o
/// curso, quando começa com o id, o nome ou o começo do nome dele (`sql:`, `banco:`).
public struct SearchQuery: Sendable, Equatable {
    public let course: CourseID?
    public let terms: [String]
    /// Os pedaços com símbolos (`2>&1`, `:=`, `&mut`): separados em palavras, viram "2" e "1".
    public let literals: [String]
    /// O que grifar: cada trecho literal inteiro, e as palavras do resto da busca.
    let marked: [String]

    public init(_ raw: String) {
        var rest = Substring(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        var course: CourseID?
        if let colon = rest.firstIndex(of: ":"), let id = Self.course(named: String(rest[..<colon]), before: rest[rest.index(after: colon)...]) {
            course = id
            rest = rest[rest.index(after: colon)...]
        }
        self.course = course
        let chunks = SearchIndex.fold(String(rest)).split(whereSeparator: \.isWhitespace)
        terms = chunks.flatMap { SearchIndex.words(String($0)) }
        literals = chunks.compactMap(Self.literal)
        marked = chunks.flatMap { chunk in Self.literal(chunk).map { [$0] } ?? SearchIndex.words(String(chunk)) }
    }

    public var isEmpty: Bool { terms.isEmpty && literals.isEmpty }

    /// O curso pelo id, pelas letras do selo ou pelo nome da tela, em qualquer dos dois idiomas. Três
    /// letras do começo bastam quando só um curso começa assim; `str::` e `val:=` são código.
    private static func course(named raw: String, before rest: Substring) -> CourseID? {
        let name = SearchIndex.fold(raw.trimmingCharacters(in: .whitespaces))
        func names(_ id: CourseID) -> [String] { [id.rawValue, SearchIndex.fold(id.monogram)] + AppLanguage.allCases.map { SearchIndex.fold(id.title($0)) } }
        if let exact = CourseID.allCases.first(where: { names($0).contains(name) }) { return exact }
        guard name.count >= 3, rest.first != ":", rest.first != "=" else { return nil }
        let started = CourseID.allCases.filter { names($0).contains { $0.hasPrefix(name) } }
        return started.count == 1 ? started[0] : nil
    }

    /// O pedaço, se ele tem símbolo de código. A pontuação de uma frase nas pontas ("locked;",
    /// "(índice)") e o que liga duas palavras ("b-tree", "tcp/ip", "fmt.println") não contam.
    private static func literal(_ chunk: Substring) -> String? {
        guard chunk.contains(where: SearchIndex.isWordCharacter) else {
            let isPunctuation = chunk.count == 1 && ",.;:?!-/".contains(chunk) || chunk.allSatisfy { "'\"()".contains($0) }
            return isPunctuation ? nil : String(chunk)
        }
        let trimmed = chunk.trimmingCharacters(in: CharacterSet(charactersIn: ",.;:?!'\"()“”‘’"))
        let joiners: Set<Character> = ["-", "/", ".", ",", ":", "'", "’"]
        let isCode = trimmed.hasPrefix("-") || trimmed.contains { !SearchIndex.isWordCharacter($0) && !joiners.contains($0) }
        // `$(date)` e `f(x)` perderam o parêntese no corte: o trecho é o que foi digitado.
        return isCode ? (trimmed.contains("(") ? String(chunk) : trimmed) : nil
    }
}

/// Um resultado: o documento e o trecho do texto em volta do primeiro acerto.
public struct SearchHit: Sendable, Identifiable {
    public let course: CourseID
    public let document: SearchDocument
    public let score: Int
    /// Uma linha do texto, com reticências onde foi cortada; vazia quando o acerto foi só no
    /// título ou no lugar.
    public let snippet: String
    /// O que casou, para o negrito do trecho e o grifo na tela: as palavras ou o trecho literal.
    public let terms: [String]
    /// A busca pedia um trecho com símbolos e só as palavras dele foram achadas.
    public let wordsOnly: Bool
    /// Onde `terms` está em `snippet`.
    public let marks: [Range<String.Index>]

    public var id: String { "\(course.rawValue)/\(document.target.route)#\(document.target.anchor ?? "")#\(document.title)" }
}

/// O índice dos cursos num idioma: o vocabulário de todos os documentos, em ordem, e em
/// quais documentos e campos cada palavra aparece. Montado uma vez, com maiúsculas e acentos
/// dobrados; cada palavra da busca é um intervalo do vocabulário, achado por busca binária, em vez
/// de uma varredura do texto de todos os documentos a cada tecla.
///
/// Cada palavra da busca precisa casar com o começo de uma palavra do documento, no título, no
/// lugar ou no texto. Casar no título vale mais que no lugar, e este mais que no texto; a palavra
/// inteira vale o dobro do prefixo, e a frase inteira, como foi digitada, ganha um bônus. Um pedaço
/// com símbolos (`2>&1`) precisa aparecer como foi digitado; se nenhum documento o tem, valem só as
/// palavras dele. Com pontos iguais vem antes o título mais curto, e depois a ordem dos cursos e de cada curso.
public struct SearchIndex: Sendable {
    public static let limit = 50

    private struct Entry: Sendable {
        let course: CourseID
        let document: SearchDocument
        let title: String
        let text: String
    }

    /// Um documento em que uma palavra aparece, e em quais campos.
    private struct Posting: Sendable {
        let document: Int32
        let fields: UInt8
    }

    private static let title: UInt8 = 1, place: UInt8 = 2, text: UInt8 = 4

    private let entries: [Entry]
    private let words: [String]
    private let postings: [[Posting]]

    public init(_ courses: [(CourseID, [SearchDocument])]) {
        var entries: [Entry] = []
        var fieldsByWord: [String: [Int32: UInt8]] = [:]
        for (course, documents) in courses {
            for document in documents {
                let index = Int32(entries.count)
                let title = Self.fold([document.title, document.alias].compactMap { $0 }.joined(separator: " · "))
                let text = Self.fold(document.text)
                for (field, value) in [(Self.title, title), (Self.place, Self.fold(document.place ?? "")), (Self.text, text)] {
                    for word in Set(Self.words(value)) {
                        fieldsByWord[word, default: [:]][index, default: 0] |= field
                    }
                }
                entries.append(Entry(course: course, document: document, title: title, text: text))
            }
        }
        self.entries = entries
        words = fieldsByWord.keys.sorted()
        postings = words.map { word in
            fieldsByWord[word]!.map { Posting(document: $0.key, fields: $0.value) }
        }
    }

    public var count: Int { entries.count }

    /// Os resultados de dois índices, cada um já em ordem, pela pontuação e até `limit`; no
    /// empate, o do primeiro. A busca junta assim as anotações aos cursos. Se um deles achou o
    /// trecho literal, o que o outro achou só pelas palavras sai.
    public static func merge(_ first: [SearchHit], _ second: [SearchHit], limit: Int = Self.limit) -> [SearchHit] {
        var merged: [SearchHit] = []
        let anyLiteral = (first + second).contains { !$0.wordsOnly }
        var a = first.filter { !anyLiteral || !$0.wordsOnly }[...]
        var b = second.filter { !anyLiteral || !$0.wordsOnly }[...]
        while merged.count < limit, let next = a.first ?? b.first {
            if let other = b.first, a.first.map({ $0.score < other.score }) ?? true {
                merged.append(other)
                b = b.dropFirst()
            } else {
                merged.append(next)
                a = a.dropFirst()
            }
        }
        return merged
    }

    public func search(_ query: SearchQuery, limit: Int = Self.limit) -> [SearchHit] {
        guard !query.isEmpty else { return [] }
        // Os documentos que têm todas as palavras, com a soma dos pontos de cada uma.
        var scores = query.terms.first.map { matches($0, course: query.course) } ?? everyDocument(in: query.course)
        for term in query.terms.dropFirst() where !scores.isEmpty {
            let found = matches(term, course: query.course)
            scores = scores.reduce(into: [:]) { next, pair in
                if let more = found[pair.key] { next[pair.key] = pair.value + more }
            }
        }
        var marked = query.terms
        var wordsOnly = false
        if !query.literals.isEmpty {
            let exact = withLiterals(query.literals, in: scores)
            if !exact.isEmpty || query.terms.isEmpty {
                scores = exact
                marked = query.marked
            } else {
                wordsOnly = true
            }
        }
        let phrase = query.terms.joined(separator: " ")
        var scored = scores.map { document, score -> (index: Int, score: Int) in
            var score = score
            if query.terms.count > 1 {
                let entry = entries[Int(document)]
                if entry.title.contains(phrase) { score += 20 * query.terms.count }
                else {
                    // A frase no texto vale mais que as palavras soltas num título, e mais ainda onde ela se repete:
                    // "DISTINCT ON" é da seção que o ensina, e não de "Agregação e DISTINCT".
                    let times = Self.count(phrase, in: entry.text, upTo: 10)
                    if times > 0 { score += 12 * query.terms.count + 2 * times }
                }
            }
            return (Int(document), score + bonus(entries[Int(document)], for: query))
        }
        // Com pontos iguais, o título mais curto: nele a palavra buscada pesa mais ("Goroutines"
        // antes de "Maps and goroutines", uma seção antes de uma pergunta de quiz inteira).
        scored.sort {
            if $0.score != $1.score { return $0.score > $1.score }
            let lengths = (entries[$0.index].title.count, entries[$1.index].title.count)
            return lengths.0 != lengths.1 ? lengths.0 < lengths.1 : $0.index < $1.index
        }
        return scored.prefix(limit).map { index, score in
            let entry = entries[index]
            let (snippet, marks) = Self.snippet(entry.document.text, terms: marked)
            return SearchHit(course: entry.course, document: entry.document, score: score,
                             snippet: snippet, terms: marked, wordsOnly: wordsOnly, marks: marks)
        }
    }

    /// Quem busca o nome de um curso ou de um laboratório quer a tela, antes dos capítulos que falam
    /// dela.
    private func bonus(_ entry: Entry, for query: SearchQuery) -> Int {
        let weight = switch entry.document.kind {
        case .course: 60
        case .overview, .tool: 30
        default: 0
        }
        guard weight > 0, query.literals.isEmpty else { return 0 }
        let words = Self.words(entry.title)
        return query.terms.allSatisfy { term in words.contains { $0.hasPrefix(term) } } ? weight : 0
    }

    /// Os documentos com uma palavra que começa com `term`, e o melhor ponto de cada um: o peso do
    /// campo (título 10, lugar 3, texto 1), em dobro quando a palavra é `term` inteira.
    private func matches(_ term: String, course: CourseID?) -> [Int32: Int] {
        var low = 0, high = words.count
        while low < high {
            let mid = (low + high) / 2
            if words[mid] < term { low = mid + 1 } else { high = mid }
        }
        var best: [Int32: Int] = [:]
        var i = low
        while i < words.count, words[i].hasPrefix(term) {
            let whole = words[i].count == term.count ? 2 : 1
            for posting in postings[i] {
                if let course, entries[Int(posting.document)].course != course { continue }
                let weight = posting.fields & Self.title != 0 ? 10 : posting.fields & Self.place != 0 ? 3 : 1
                best[posting.document] = max(best[posting.document] ?? 0, weight * whole)
            }
            i += 1
        }
        return best
    }

    private func everyDocument(in course: CourseID?) -> [Int32: Int] {
        entries.indices.reduce(into: [:]) { all, i in
            if course == nil || entries[i].course == course { all[Int32(i)] = 0 }
        }
    }

    /// Os documentos de `scores` que têm todos os trechos, cada um valendo o que vale uma palavra
    /// inteira no título ou no texto.
    private func withLiterals(_ literals: [String], in scores: [Int32: Int]) -> [Int32: Int] {
        scores.reduce(into: [:]) { found, pair in
            let entry = entries[Int(pair.key)]
            var score = pair.value
            for literal in literals {
                if Self.contains(literal, in: entry.title) { score += 20 }
                else if Self.contains(literal, in: entry.text) { score += 2 }
                else { return }
            }
            found[pair.key] = score
        }
    }

    /// Byte a byte: com só símbolos na busca, isto varre o texto de todos os cursos a cada tecla.
    private static func contains(_ needle: String, in text: String) -> Bool {
        var text = text, needle = needle
        return text.withUTF8 { text in
            needle.withUTF8 { needle in
                guard let start = text.baseAddress, let sought = needle.baseAddress else { return false }
                return memmem(start, text.count, sought, needle.count) != nil
            }
        }
    }

    private static func count(_ needle: String, in text: String, upTo most: Int) -> Int {
        var text = text, needle = needle
        return text.withUTF8 { text in
            needle.withUTF8 { needle in
                guard var at = text.baseAddress.map(UnsafeRawPointer.init), let sought = needle.baseAddress else { return 0 }
                let end = at + text.count
                var times = 0
                while times < most, let hit = memmem(at, end - at, sought, needle.count) {
                    times += 1
                    at = UnsafeRawPointer(hit) + needle.count
                }
                return times
            }
        }
    }

    static func words(_ folded: String) -> [String] {
        folded.split(whereSeparator: { !isWordCharacter($0) }).map(String.init)
    }

    /// Uma linha em volta do primeiro acerto no texto, cortada em palavras inteiras.
    static func snippet(_ text: String, terms: [String]) -> (String, [Range<String.Index>]) {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let first = marked(terms).compactMap { wordStart($0, in: text, options: options) }.min { $0.lowerBound < $1.lowerBound }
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
        return (snippet, ranges(marked(terms), in: snippet))
    }

    /// O que grifar na tela que um resultado abre: a frase da busca, onde o texto a tem; senão as
    /// palavras (`SearchHit.terms`), pela regra dela, mas as curtas só inteiras. Numa página toda, o
    /// "o" de "o laço" e o "por" de "receptores por ponteiro" acenderiam "outro" e "porque".
    public static func marks(_ terms: [String], in text: String) -> [Range<String.Index>] {
        if terms.count > 1 {
            let phrase = ranges([terms.joined(separator: " ")], in: text)
            if !phrase.isEmpty { return phrase }
        }
        return ranges(marked(terms), in: text, wholeUpTo: terms.count > 1 ? 3 : 2)
    }

    /// Sem as palavras de uma ou duas letras e as que só ligam as outras ("que", "com"), a não ser que
    /// a busca só tenha delas. Quem busca o título de um capítulo veria todo "que" da página aceso.
    private static func marked(_ terms: [String]) -> [String] {
        let telling = terms.filter { !isShortWord($0) && !fillers.contains(fold($0)) }
        return telling.isEmpty ? terms : telling
    }

    /// Dobradas como os textos do índice, com três letras ou mais, nos dois idiomas: um título em
    /// português cita palavras em inglês. "for", "from" e "where" também são código, mas numa busca
    /// com outra palavra quem acende é a frase ou a outra ("for range").
    private static let fillers: Set<String> = Set("""
        ainda algo antes ate cada com como das dela dele deles depois dos ela elas ele eles entre era essa \
        esse esta estao este foi isso isto mais mas mesma mesmo muito nao nas nem nos num numa para pela pelas \
        pelo pelos pode por porque qual quando quanto que quem sao sem ser seu seus sob sobre sua suas tambem \
        tem ter toda todas todo todos uma umas uns voce \
        about after all and any are before but can could did does each every for from had has have how \
        into its more most not off one only onto our out over own same should some such than that the their \
        them then there these they this those through until very was were what when where which while who why \
        will with without would you your
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    private static func isShortWord(_ term: String) -> Bool {
        term.count < 3 && term.allSatisfy(isWordCharacter)
    }

    /// Onde as palavras aparecem num texto: sem maiúsculas nem acentos, cada uma no começo de uma
    /// palavra; o que começa com símbolo vale em qualquer lugar ("x:=1"). Em ordem e sem
    /// sobreposição: "sel" e "select" no mesmo trecho dão um grifo só.
    private static func ranges(_ terms: [String], in text: String, wholeUpTo short: Int = 0) -> [Range<String.Index>] {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        var found: [Range<String.Index>] = []
        for term in Set(terms) where !term.isEmpty {
            let whole = term.count <= short && term.allSatisfy(isWordCharacter)
            var from = text.startIndex
            while let range = wordStart(term, in: text, from: from, options: options) {
                let ends = range.upperBound == text.endIndex || !isWordCharacter(text[range.upperBound])
                if ends || !whole { found.append(range) }
                from = range.upperBound
            }
        }
        found.sort { $0.lowerBound != $1.lowerBound ? $0.lowerBound < $1.lowerBound : $0.upperBound > $1.upperBound }
        var merged: [Range<String.Index>] = []
        for range in found {
            if let last = merged.last, range.lowerBound < last.upperBound {
                if range.upperBound > last.upperBound { merged[merged.count - 1] = last.lowerBound..<range.upperBound }
            } else {
                merged.append(range)
            }
        }
        return merged
    }

    private static func wordStart(_ term: String, in text: String, from: String.Index? = nil, options: String.CompareOptions) -> Range<String.Index>? {
        var from = from ?? text.startIndex
        let anywhere = term.first.map { !isWordCharacter($0) } ?? false
        while from < text.endIndex, let range = text.range(of: term, options: options, range: from..<text.endIndex) {
            if anywhere || range.lowerBound == text.startIndex || !isWordCharacter(text[text.index(before: range.lowerBound)]) {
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
