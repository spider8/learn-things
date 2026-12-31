import Foundation

/// Where a search result opens: the route and the anchor the course accepts in `-route` and `-anchor`.
public struct SearchTarget: Sendable, Hashable {
    public let route: String
    public let anchor: String?

    public init(route: String, anchor: String? = nil) {
        self.route = route
        self.anchor = anchor
    }
}

/// A row of the search index: a passage of a course that opens in one place only. Each course
/// delivers its own (`CourseEntry.search`), in one language, off the main thread.
public struct SearchDocument: Sendable, Equatable {
    public enum Kind: Sendable, Hashable {
        case section, exercise, question, glossary, reading, checkpoint
        /// The course itself, its Overview, and the screens that aren't for reading or solving:
        /// labs, Playground.
        case course, overview, tool
        /// A note of yours, searched apart from the course index.
        case note
    }

    public let kind: Kind
    public let title: String
    /// Another name that also finds the document, such as the other language's. It doesn't show.
    public let alias: String?
    /// The chapter or the part, already in the language; `nil` where the title is enough.
    public let place: String?
    /// The running text, without markup. Never the solution, the hints or the tests.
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
    /// The course and its screens (the Overview, the Playground, the labs), from the screens it
    /// declares in both languages. What is for reading or solving has a colon in the route
    /// ("chapter:c20") and arrives through `CourseEntry.search`.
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

/// What the learner typed: the words, already folded, the code snippets as written, and the course,
/// when it starts with its id, name or the start of its name (`sql:`, `banco:`).
public struct SearchQuery: Sendable, Equatable {
    public let course: CourseID?
    public let terms: [String]
    /// The pieces with symbols (`2>&1`, `:=`, `&mut`): split into words, they become "2" and "1".
    public let literals: [String]
    /// What to mark: each whole literal snippet, and the words of the rest of the search.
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

    /// The course by its id, the letters on its badge or the screen name, in either language. Three
    /// letters from the start are enough when only one course starts that way; `str::` and `val:=`
    /// are code.
    private static func course(named raw: String, before rest: Substring) -> CourseID? {
        let name = SearchIndex.fold(raw.trimmingCharacters(in: .whitespaces))
        func names(_ id: CourseID) -> [String] { [id.rawValue, SearchIndex.fold(id.monogram)] + AppLanguage.allCases.map { SearchIndex.fold(id.title($0)) } }
        if let exact = CourseID.allCases.first(where: { names($0).contains(name) }) { return exact }
        guard name.count >= 3, rest.first != ":", rest.first != "=" else { return nil }
        let started = CourseID.allCases.filter { names($0).contains { $0.hasPrefix(name) } }
        return started.count == 1 ? started[0] : nil
    }

    /// The piece, if it has a code symbol. A sentence's punctuation at the ends ("locked;",
    /// "(index)") and what joins two words ("b-tree", "tcp/ip", "fmt.println") don't count.
    private static func literal(_ chunk: Substring) -> String? {
        guard chunk.contains(where: SearchIndex.isWordCharacter) else {
            let isPunctuation = chunk.count == 1 && ",.;:?!-/".contains(chunk) || chunk.allSatisfy { "'\"()".contains($0) }
            return isPunctuation ? nil : String(chunk)
        }
        let trimmed = chunk.trimmingCharacters(in: CharacterSet(charactersIn: ",.;:?!'\"()“”‘’"))
        let joiners: Set<Character> = ["-", "/", ".", ",", ":", "'", "’"]
        let isCode = trimmed.hasPrefix("-") || trimmed.contains { !SearchIndex.isWordCharacter($0) && !joiners.contains($0) }
        // `$(date)` and `f(x)` lost their parenthesis in the trim: the snippet is what was typed.
        return isCode ? (trimmed.contains("(") ? String(chunk) : trimmed) : nil
    }
}

/// A result: the document and the passage of the text around the first match.
public struct SearchHit: Sendable, Identifiable {
    public let course: CourseID
    public let document: SearchDocument
    public let score: Int
    /// One line of the text, with an ellipsis where it was cut; empty when the match was only in
    /// the title or the place.
    public let snippet: String
    /// What matched, for the bold in the passage and the mark on screen: the words or the literal snippet.
    public let terms: [String]
    /// The search asked for a snippet with symbols and only its words were found.
    public let wordsOnly: Bool
    /// Where `terms` is in `snippet`.
    public let marks: [Range<String.Index>]

    public var id: String { "\(course.rawValue)/\(document.target.route)#\(document.target.anchor ?? "")#\(document.title)" }
}

/// The index of the courses in one language: the vocabulary of all documents, in order, and in
/// which documents and fields each word appears. Built once, with case and accents folded; each
/// search word is a range of the vocabulary, found by binary search, instead of a scan of the text
/// of every document on each keystroke.
///
/// Each search word must match the start of a word of the document, in the title, the place or the
/// text. A match in the title is worth more than in the place, and that more than in the text; the
/// whole word is worth twice the prefix, and the whole phrase, as typed, gets a bonus. A piece with
/// symbols (`2>&1`) must appear as typed; if no document has it, only its words count. With equal
/// scores the shorter title comes first, and then the order of the courses and of each course.
public struct SearchIndex: Sendable {
    public static let limit = 50

    private struct Entry: Sendable {
        let course: CourseID
        let document: SearchDocument
        let title: String
        let text: String
    }

    /// A document a word appears in, and in which fields.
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

    /// The results of two indexes, each already in order, by score and up to `limit`; on a tie, the
    /// first one's. This is how the search joins the notes to the courses. If one of them found the
    /// literal snippet, what the other found only by words is dropped.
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
        // The documents that have all the words, with the sum of each one's points.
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
                    // The phrase in the text is worth more than the loose words in a title, and
                    // even more where it repeats: "DISTINCT ON" belongs to the section that teaches
                    // it, not to "Aggregation and DISTINCT".
                    let times = Self.count(phrase, in: entry.text, upTo: 10)
                    if times > 0 { score += 12 * query.terms.count + 2 * times }
                }
            }
            return (Int(document), score + bonus(entries[Int(document)], for: query))
        }
        // With equal scores, the shorter title: the searched word weighs more in it ("Goroutines"
        // before "Maps and goroutines", a section before a whole quiz question).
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

    /// Someone searching for the name of a course or lab wants the screen, ahead of the chapters
    /// that talk about it.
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

    /// The documents with a word that starts with `term`, and each one's best score: the field's
    /// weight (title 10, place 3, text 1), doubled when the word is the whole `term`.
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

    /// The documents in `scores` that have all the snippets, each one worth what a whole word is
    /// worth in the title or the text.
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

    /// Byte by byte: with only symbols in the search, this scans the text of every course on each keystroke.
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

    /// One line around the first match in the text, cut at whole words.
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

    /// What to mark on the screen a result opens: the search phrase, where the text has it;
    /// otherwise the words (`SearchHit.terms`), by its rule, but short ones only whole. On a whole
    /// page, the "o" of "o laço" and the "por" of "receptores por ponteiro" would highlight "outro"
    /// and "porque".
    public static func marks(_ terms: [String], in text: String) -> [Range<String.Index>] {
        if terms.count > 1 {
            let phrase = ranges([terms.joined(separator: " ")], in: text)
            if !phrase.isEmpty { return phrase }
        }
        return ranges(marked(terms), in: text, wholeUpTo: terms.count > 1 ? 3 : 2)
    }

    /// Without words of one or two letters and those that only link others ("que", "com"), unless
    /// the search has only those. Someone searching for a chapter title would see every "que" on
    /// the page highlighted.
    private static func marked(_ terms: [String]) -> [String] {
        let telling = terms.filter { !isShortWord($0) && !fillers.contains(fold($0)) }
        return telling.isEmpty ? terms : telling
    }

    /// Folded like the index texts, with three letters or more, in both languages: a Portuguese
    /// title quotes English words. "for", "from" and "where" are also code, but in a search with
    /// another word what gets highlighted is the phrase or the other one ("for range").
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

    /// Where the words appear in a text: ignoring case and accents, each one at the start of a
    /// word; what starts with a symbol counts anywhere ("x:=1"). In order and without overlap:
    /// "sel" and "select" on the same passage give a single mark.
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
