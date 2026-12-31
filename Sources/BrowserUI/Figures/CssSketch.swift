import Foundation

/// A small sheet in pieces, from which the learner removes punctuation, and the fate of each one.
/// The test removes each mark, and each pair of them, and compares what is left with the cascade of
/// the reference engine.
nonisolated struct CssSketch: Sendable {
    enum Fate: Sendable { case stays, parserDrops, cascadeDrops, comment }

    struct Piece: Identifiable, Sendable {
        let id: Int
        let line: Int
        let text: String
        /// A mark that can be removed: `;`, `:`, `{`, `}`, `,` and the ends of the comment.
        var isMark: Bool { [";", ":", "{", "}", ",", "/*", "*/"].contains(text) }
        var isSpace: Bool { text.allSatisfy(\.isWhitespace) }
    }

    struct Survivor: Equatable, Sendable {
        let selector: String
        let property: String
        let value: String
    }

    static func lines(comment: String) -> [[String]] {
        [
            ["p", " ", "{"],
            ["  ", "colr", ":", " ", "red", ";"],
            ["  ", "color", ":", " ", "12px", ";"],
            ["  ", "margin", ":", " ", "1em", ";"],
            ["  ", "color", " ", "navy", ";"],
            ["  ", "height", ":", " ", "5px"],
            ["}"],
            ["p::", ",", " ", "h1", " ", "{", " ", "color", ":", " ", "red", " ", "}"],
            ["/*", " \(comment) ", "*/"],
            ["h2", " ", "{", " ", "color", ":", " ", "blue", " ", "}"],
        ]
    }

    let pieces: [Piece]
    let removed: Set<Int>
    private(set) var fates: [Int: Fate] = [:]
    private(set) var survivors: [Survivor] = []

    init(comment: String, removed: Set<Int> = []) {
        var pieces: [Piece] = []
        for (line, texts) in Self.lines(comment: comment).enumerated() {
            for text in texts { pieces.append(Piece(id: pieces.count, line: line, text: text)) }
        }
        self.pieces = pieces
        self.removed = removed
        read()
    }

    /// The sheet as text, without the removed marks.
    var css: String {
        Dictionary(grouping: pieces, by: \.line).sorted { $0.key < $1.key }
            .map { $0.value.filter { !removed.contains($0.id) }.map(\.text).joined() }.joined(separator: "\n")
    }

    private mutating func read() {
        var tokens: [Piece] = []
        var inComment = false
        for piece in pieces where !removed.contains(piece.id) {
            if piece.text == "/*" { inComment = true }
            if inComment { fates[piece.id] = .comment } else { tokens.append(piece) }
            if piece.text == "*/" { inComment = false }
        }
        var i = 0
        while i < tokens.count {
            let start = i
            while i < tokens.count, tokens[i].text != "{" { i += 1 }
            let prelude = tokens[start..<i]
            guard i < tokens.count else { mark(prelude, .parserDrops); break }
            let opening = i
            var depth = 0
            repeat {
                depth += tokens[i].text == "{" ? 1 : tokens[i].text == "}" ? -1 : 0
                i += 1
            } while i < tokens.count && depth > 0
            let closed = depth == 0
            let body = tokens[(opening + 1)..<(closed ? i - 1 : i)]
            let selector = prelude.filter { !$0.isSpace }.map(\.text)
            // Only a single name on its own is a selector the course reads, in this sheet.
            guard selector.count == 1, ["p", "h1", "h2"].contains(selector[0]) else {
                mark(tokens[start..<i], .parserDrops)
                continue
            }
            mark(tokens[start..<i], .stays)
            for part in split(body) { declare(part, selector: selector[0]) }
        }
    }

    /// Cuts at the `;` that are not inside a block. Each part takes its `;`.
    private func split(_ body: ArraySlice<Piece>) -> [[Piece]] {
        var parts: [[Piece]] = [[]], depth = 0
        for piece in body {
            parts[parts.count - 1].append(piece)
            if piece.text == "{" { depth += 1 }
            if piece.text == "}" { depth = max(0, depth - 1) }
            if piece.text == ";", depth == 0 { parts.append([]) }
        }
        return parts
    }

    private mutating func declare(_ part: [Piece], selector: String) {
        var words = part.filter { !$0.isSpace }.map(\.text)
        if words.last == ";" { words.removeLast() }
        guard !words.isEmpty else { return }
        let visible = part.drop { $0.isSpace }
        guard words.count > 2, words[1] == ":" else { return mark(visible, .parserDrops) }
        let value = Array(words.dropFirst(2))
        let fits = switch words[0] {
        case "color": ["red", "blue", "navy"].contains(value[0])
        case "margin", "height": value[0].hasSuffix("px") || value[0].hasSuffix("em")
        default: false
        }
        guard fits, value.count == 1 else { return mark(visible, .cascadeDrops) }
        survivors.removeAll { $0.selector == selector && $0.property == words[0] }
        survivors.append(Survivor(selector: selector, property: words[0], value: value[0]))
    }

    private mutating func mark(_ pieces: some Sequence<Piece>, _ fate: Fate) {
        for piece in pieces { fates[piece.id] = fate }
    }
}
