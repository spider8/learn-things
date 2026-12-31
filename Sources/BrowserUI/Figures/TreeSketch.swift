import Foundation

/// The course's tree builder, with the trail the figure shows: the mode, the stack, and the tree
/// after each decision. The test compares the final tree with the reference engine's in all the
/// html5lib cases the course uses.
nonisolated struct TreeSketch: Sendable {
    typealias Token = TokenizerSketch.Token
    typealias Attribute = TokenizerSketch.Attribute

    enum Mode: String, CaseIterable, Sendable {
        case initial, beforeHead = "before-head", inHead = "in-head", afterHead = "after-head"
        case inBody = "in-body", afterBody = "after-body", afterAfterBody = "after-after-body"
    }

    struct Node: Identifiable, Equatable, Sendable {
        enum Kind: Equatable, Sendable { case element(String), text(String), comment(String) }
        let id: Int
        var kind: Kind
        var attributes: [String: String] = [:]
        var children: [Int] = []
        /// Nobody wrote its tag.
        var implied = false

        var tag: String { if case .element(let tag) = kind { tag } else { "" } }
        var shown: String {
            switch kind {
            case .element(let tag): "<\(tag)>"
            case .text(let data): quoted(data)
            case .comment(let data): "<!--\(data)-->"
            }
        }
    }

    enum Reason: Equatable, Sendable {
        case makes(String)
        case leavesHead
        case lateHead(String)
        case opens(String), void(String)
        case closesParagraph(by: String), closesHeading, closesItem
        case text, spaceDropped, comment, doctype, attributesOnly(String), ignored
        case looksPast(String, for: String), barrier(String, for: String), notOpen(String)
        case closes(String, inside: Int), emptyParagraph, lineBreak
        case bodyEnds, htmlEnds, backToBody
        case end
    }

    struct Step: Sendable {
        /// The current token; the number of tokens at the end of the page.
        let token: Int
        let mode: Mode
        let reason: Reason
        /// The same token comes back in the next step, in another mode.
        let triesAgain: Bool
        let stack: [Int]
        let nodes: [Int: Node]
        /// The stack element that an end tag is looking at.
        var cursor: Int?
        var barrier = false
        var touched: Int?
    }

    static let closesP: Set = ["address", "article", "aside", "blockquote", "div", "dl", "footer", "header", "main", "nav", "ol", "p",
                               "section", "ul", "h1", "h2", "h3", "h4", "h5", "h6", "hr", "pre"]
    static let headings: Set = ["h1", "h2", "h3", "h4", "h5", "h6"]
    static let void: Set = ["area", "base", "br", "embed", "hr", "img", "input", "link", "meta", "wbr"]
    static let inHead: Set = ["base", "link", "meta", "style", "title", "script"]
    static let special = closesP.union(["body", "head", "html", "li", "br", "img", "meta", "link", "base", "style", "title", "script"])
    static let raw: Set = ["style", "script", "title", "textarea"]
    /// The document, which isn't an element and doesn't go on the stack.
    static let document = 0

    let tokens: [Token]
    private(set) var steps: [Step] = []
    private var nodes: [Int: Node] = [document: Node(id: document, kind: .element("#document"))]
    private var open: [Int] = []
    private var head: Int?
    private var mode = Mode.initial
    private var index = 0

    init(_ html: String) { self.init(tokens: TokenizerSketch(html).tokens) }

    init(tokens: [Token]) {
        self.tokens = tokens
        for (i, token) in tokens.enumerated() {
            index = i
            process(token)
        }
        index = tokens.count
        if let last = open.last, Self.raw.contains(tag(last)) { open.removeLast() }
        if mode == .initial { process(.end("html"), finishing: true) }
        if mode == .beforeHead { process(.end("html"), finishing: true) }
        if mode == .inHead || mode == .afterHead { process(.end("body"), finishing: true) }
        note(.end)
    }

    /// The tree in depth-first order, without the document.
    static func outline(_ nodes: [Int: Node]) -> [(node: Node, depth: Int)] {
        func walk(_ id: Int, _ depth: Int) -> [(node: Node, depth: Int)] {
            guard let node = nodes[id] else { return [] }
            return (id == document ? [] : [(node, depth)]) + node.children.flatMap { walk($0, depth + 1) }
        }
        return walk(document, -1)
    }

    /// The final tree in the format of the piece tests.
    var shownTree: [String] {
        Self.outline(nodes).flatMap { node, depth in
            let pad = String(repeating: "  ", count: depth)
            if case .comment(let data) = node.kind { return [pad + "<!-- \(data) -->"] }
            return [pad + node.shown] + node.attributes.sorted { Array($0.key.utf16).lexicographicallyPrecedes(Array($1.key.utf16)) }
                .map { "\(pad)  \($0.key)=\(quoted($0.value))" }
        }
    }

    // MARK: the stack and the tree

    private func tag(_ id: Int) -> String { nodes[id]?.tag ?? "" }

    private mutating func note(_ reason: Reason, again: Bool = false, cursor: Int? = nil, barrier: Bool = false, touched: Int? = nil, mode shown: Mode? = nil) {
        steps.append(Step(token: index, mode: shown ?? mode, reason: reason, triesAgain: again, stack: open, nodes: nodes,
                          cursor: cursor, barrier: barrier, touched: touched))
    }

    private mutating func add(_ kind: Node.Kind, _ attributes: [Attribute] = [], implied: Bool = false, to parent: Int? = nil) -> Int {
        let id = nodes.count
        var node = Node(id: id, kind: kind, implied: implied)
        for attribute in attributes where node.attributes[attribute.name] == nil { node.attributes[attribute.name] = attribute.value }
        nodes[id] = node
        nodes[parent ?? open.last ?? Self.document]?.children.append(id)
        return id
    }

    @discardableResult
    private mutating func insert(_ tag: String, _ attributes: [Attribute] = [], implied: Bool = false) -> Int {
        let id = add(.element(tag), attributes, implied: implied)
        open.append(id)
        return id
    }

    private mutating func insertText(_ data: String) -> Int {
        if let parent = open.last, let last = nodes[parent]?.children.last, case .text(let before)? = nodes[last]?.kind {
            nodes[last]?.kind = .text(before + data)
            return last
        }
        return add(.text(data))
    }

    /// Pops up to and including the element, and says how many were on top of it.
    @discardableResult
    private mutating func pop(to id: Int) -> Int {
        guard let place = open.lastIndex(of: id) else { return 0 }
        let above = open.count - place - 1
        open.removeSubrange(place...)
        return above
    }

    /// The nearest open element that fits, without going past `html`.
    private func inScope(_ names: Set<String>) -> Int? { open.last { names.contains(tag($0)) } }

    private mutating func addMissing(_ id: Int?, _ attributes: [Attribute]) {
        guard let id else { return }
        for attribute in attributes where nodes[id]?.attributes[attribute.name] == nil { nodes[id]?.attributes[attribute.name] = attribute.value }
        note(.attributesOnly(tag(id)), touched: id)
    }

    // MARK: one token

    private mutating func process(_ token: Token, finishing: Bool = false) {
        if let top = open.last, Self.raw.contains(tag(top)) {
            if case .text(let data) = token {
                let id = insertText(data)
                return note(.text, touched: id)
            }
            if case .end = token {
                open.removeLast()
                return note(.closes(tag(top), inside: 0), cursor: nil, touched: top)
            }
        }
        switch mode {
        case .initial, .beforeHead: beforeHead(token, finishing)
        case .inHead, .afterHead: aroundHead(token, finishing)
        case .inBody: body(token)
        case .afterBody, .afterAfterBody: afterBody(token)
        }
    }

    private static let mayMakeHead: Set = ["head", "body", "html", "br"]
    private static let mayMakeBody: Set = ["body", "html", "br"]

    private mutating func beforeHead(_ token: Token, _ finishing: Bool) {
        let first = mode == .initial
        var token = token
        switch token {
        case .doctype: return note(.doctype)
        case .comment(let data):
            let id = add(.comment(data), to: first ? Self.document : nil)
            return note(.comment, touched: id)
        case .text(let data):
            let rest = data.drop { isHTMLSpace($0) }
            if rest.isEmpty { return note(.spaceDropped) }
            token = .text(String(rest))
        case .start("html", let attributes, _):
            if !first { return addMissing(open.first, attributes) }
            let id = insert("html", attributes)
            note(.opens("html"), touched: id)
            mode = .beforeHead
            return
        case .start("head", let attributes, _) where !first:
            head = insert("head", attributes)
            note(.opens("head"), touched: head)
            mode = .inHead
            return
        case .end(let name) where !Self.mayMakeHead.contains(name): return note(.ignored)
        default: break
        }
        let id = insert(first ? "html" : "head", implied: true)
        if !first { head = id }
        note(.makes(first ? "html" : "head"), again: true, touched: id)
        mode = first ? .beforeHead : .inHead
        process(token, finishing: finishing)
    }

    private mutating func aroundHead(_ token: Token, _ finishing: Bool) {
        let inside = mode == .inHead
        var token = token
        switch token {
        case .text(let data):
            let space = data.prefix { isHTMLSpace($0) }
            if !space.isEmpty {
                let id = insertText(String(space))
                note(.text, again: space.count < data.count, touched: id)
            }
            if space.count == data.count { return }
            token = .text(String(data.dropFirst(space.count)))
        case .comment(let data):
            let id = add(.comment(data))
            return note(.comment, touched: id)
        case .doctype: return note(.doctype)
        case .start("html", let attributes, _): return addMissing(open.first, attributes)
        case .start("head", _, _): return note(.ignored)
        case .start("body", let attributes, _) where !inside:
            let id = insert("body", attributes)
            note(.opens("body"), touched: id)
            mode = .inBody
            return
        case .start(let name, let attributes, _) where Self.inHead.contains(name):
            if inside { return headElement(name, attributes) }
            guard let head else { break }
            // It arrived after the head closed: the head goes back on the stack only to receive this one.
            open.append(head)
            let id = insert(name, attributes)
            if Self.void.contains(name) { open.removeLast() }
            open.remove(at: open.firstIndex(of: head)!)
            return note(.lateHead(name), touched: id)
        case .end(let name):
            if inside, name == "head" {
                let id = open.removeLast()
                note(.closes("head", inside: 0), touched: id)
                mode = .afterHead
                return
            }
            if !Self.mayMakeBody.contains(name) { return note(.ignored) }
        default: break
        }
        if inside {
            open.removeLast()
            note(.leavesHead, again: true)
            mode = .afterHead
        } else {
            let id = insert("body", implied: true)
            note(.makes("body"), again: !finishing, touched: id)
            mode = .inBody
            if finishing { return }
        }
        process(token, finishing: finishing)
    }

    private mutating func headElement(_ name: String, _ attributes: [Attribute]) {
        let id = insert(name, attributes)
        let empty = Self.void.contains(name)
        if empty { open.removeLast() }
        note(empty ? .void(name) : .opens(name), touched: id)
    }

    private mutating func body(_ token: Token) {
        switch token {
        case .text(let data):
            let id = insertText(data)
            note(.text, touched: id)
        case .comment(let data):
            let id = add(.comment(data))
            note(.comment, touched: id)
        case .doctype: note(.doctype)
        case .start(let name, let attributes, _): start(name, attributes)
        case .end(let name): end(name)
        }
    }

    private mutating func start(_ name: String, _ attributes: [Attribute]) {
        switch name {
        case "html": return addMissing(open.first, attributes)
        case "body": return open.count > 1 && tag(open[1]) == "body" ? addMissing(open[1], attributes) : note(.ignored)
        case "head": return note(.ignored)
        case _ where Self.inHead.contains(name): return headElement(name, attributes)
        default: break
        }
        if Self.closesP.contains(name) { closeParagraph(by: name) }
        if Self.headings.contains(name), let top = open.last, Self.headings.contains(tag(top)) {
            open.removeLast()
            note(.closesHeading, again: true, touched: top)
        }
        if name == "li" {
            if let item = open.last(where: { tag($0) == "li" || Self.special.contains(tag($0)) && !["address", "div", "p"].contains(tag($0)) }), tag(item) == "li" {
                pop(to: item)
                note(.closesItem, again: true, touched: item)
            }
            closeParagraph(by: name)
        }
        let id = insert(name, attributes)
        let empty = Self.void.contains(name)
        if empty { open.removeLast() }
        note(empty ? .void(name) : .opens(name), touched: id)
    }

    private mutating func closeParagraph(by name: String) {
        guard let p = inScope(["p"]) else { return }
        pop(to: p)
        note(.closesParagraph(by: name), again: true, touched: p)
    }

    private mutating func end(_ name: String) {
        switch name {
        case "body", "html":
            note(name == "body" ? .bodyEnds : .htmlEnds)
            mode = name == "body" ? .afterBody : .afterAfterBody
        case "br":
            let id = insert("br", implied: true)
            open.removeLast()
            note(.lineBreak, touched: id)
        case "p":
            if let p = search(name, wanted: ["p"], barriers: []) { return close(p) }
            let id = insert("p", implied: true)
            open.removeLast()
            note(.emptyParagraph, touched: id)
        case "li": if let item = search(name, wanted: ["li"], barriers: ["ul", "ol"]) { close(item) }
        case _ where Self.headings.contains(name): if let heading = search(name, wanted: Self.headings, barriers: []) { close(heading) }
        case _ where Self.closesP.contains(name): if let block = search(name, wanted: [name], barriers: []) { close(block) }
        default: if let element = search(name, wanted: [name], barriers: Self.special) { close(element) }
        }
    }

    /// Walks down the stack looking for what the end tag closes, one step per element that doesn't fit.
    private mutating func search(_ name: String, wanted: Set<String>, barriers: Set<String>) -> Int? {
        for id in open.reversed() {
            if wanted.contains(tag(id)) { return id }
            if tag(id) == "html" || barriers.contains(tag(id)) {
                if ["html", "body"].contains(tag(id)) {
                    if name != "p" { note(.notOpen(name)) }
                } else {
                    note(.barrier(tag(id), for: name), cursor: id, barrier: true)
                }
                return nil
            }
            // The body is only on the path when nothing else is: one step fewer.
            if tag(id) != "body" { note(.looksPast(tag(id), for: name), cursor: id) }
        }
        return nil
    }

    private mutating func close(_ id: Int) {
        let above = pop(to: id)
        note(.closes(tag(id), inside: above), touched: id)
    }

    private mutating func afterBody(_ token: Token) {
        switch token {
        case .comment(let data):
            let id = add(.comment(data), to: mode == .afterBody ? open.first : Self.document)
            return note(.comment, touched: id)
        case .doctype: return note(.doctype)
        case .text(let data) where data.allSatisfy(isHTMLSpace):
            let id = insertText(data)
            return note(.text, touched: id)
        case .start("html", let attributes, _): return addMissing(open.first, attributes)
        case .end("html") where mode == .afterBody:
            note(.htmlEnds)
            mode = .afterAfterBody
            return
        default: break
        }
        note(.backToBody, again: true)
        mode = .inBody
        process(token)
    }
}

/// HTML whitespace. `\r\n` is a single character in Swift, but the tokenizer has already replaced
/// it with `\n`.
nonisolated private func isHTMLSpace(_ c: Character) -> Bool { [" ", "\t", "\n", "\u{c}"].contains(c) }
