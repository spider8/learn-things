import Foundation

/// A file read on the surface: the types, classes and names it declares. What it doesn't
/// understand, it skips. It checks nothing: the exercise tests are what say whether the code is
/// right.
struct TSSource: Sendable {
    let id: Int
    let tokens: TSTokens
    private(set) var types: [String: TSDeclaration] = [:]
    private(set) var bindings: [TSBinding] = []
    /// The brace that opens each class body, with its name.
    private(set) var classes: [Int: String] = [:]
    /// The comments that end right before a symbol document it, if the file wants that.
    private let showsDocs: Bool

    /// Only a library's top level matters: `isLibrary` doesn't look inside functions.
    init(id: Int, text: String, isLibrary: Bool, showsDocs: Bool = true) {
        self.id = id
        self.showsDocs = showsDocs
        tokens = TSTokens(text)
        var i = 0
        while i < tokens.count {
            let next = declaration(at: i)
            i = next ?? (isLibrary && tokens.opens(i) ? tokens.pair[i] + 1 : i + 1)
        }
    }

    /// The type written from symbol `i` on.
    func type(at i: Int) -> TSType {
        var parser = TSParser(tokens, at: i)
        parser.members = { [self] in members($0) }
        return parser.type()
    }

    /// The type arguments that start at the `<` at `i`.
    func arguments(at i: Int) -> [TSType] {
        var parser = TSParser(tokens, at: i)
        parser.members = { [self] in members($0) }
        return parser.arguments()
    }

    // MARK: Declarations

    /// Reads the declaration that starts at `i` and says where to continue from: inside it, when
    /// there is still something to read, such as the variables in a function body.
    private mutating func declaration(at i: Int) -> Int? {
        guard let token = tokens[i] else { return nil }
        if token.kind == .mark {
            if token.text == "(" { parameters(at: i) } else if token.text == "=>" { bareArrow(at: i) }
            return nil
        }
        guard token.kind == .word, !tokens.isMark(i - 1, "."), !tokens.isMark(i - 1, "?."), !tokens.isMark(i + 1, ":") else { return nil }
        let named = tokens[i + 1]?.kind == .word
        switch token.text {
        case "class" where named: return type(at: i, isClass: true)
        case "interface" where named: return type(at: i, isClass: false)
        case "type" where named && (tokens.isMark(i + 2, "=") || tokens.isMark(i + 2, "<")): return alias(at: i)
        case "function": return function(at: i)
        case "let", "const", "var": return variables(at: i)
        default: return nil
        }
    }

    private mutating func type(at i: Int, isClass: Bool) -> Int {
        let name = tokens[i + 1]!.text
        var parser = TSParser(tokens, at: i + 2)
        var declaration = TSDeclaration(parameters: parser.typeParameters(), isClass: isClass, signature: "", doc: doc(before: i))
        while let word = tokens[parser.i], !word.isMark("{"), !word.isMark(";") {
            let implements = word.text == "implements"
            parser.i += 1
            repeat {
                let parent = parser.type()
                if !implements { declaration.parents.append(parent) }
            } while parser.take(",")
            if !tokens.isWord(parser.i, "implements"), !tokens.isMark(parser.i, "{") { break }
        }
        declaration.signature = tokens.slice(i..<parser.i)
        guard tokens.isMark(parser.i, "{") else { types[name] = declaration; return parser.i }
        let open = parser.i
        (declaration.members, declaration.index) = members(open)
        types[name] = declaration
        if isClass { classes[open] = name }
        return isClass ? open + 1 : tokens.pair[open] + 1
    }

    private mutating func alias(at i: Int) -> Int {
        var parser = TSParser(tokens, at: i + 2)
        let parameters = parser.typeParameters()
        guard parser.take("=") else { return i + 2 }
        parser.members = { [self] in members($0) }
        let type = parser.type()
        types[tokens[i + 1]!.text] = TSDeclaration(parameters: parameters, alias: type, signature: tokens.slice(i..<parser.i), doc: doc(before: i))
        return parser.i
    }

    private mutating func function(at i: Int) -> Int? {
        let start = tokens.isMark(i + 1, "*") ? i + 2 : i + 1
        guard let name = tokens[start], name.kind == .word else { return nil }
        let (type, end) = callable(at: start + 1)
        add(name.text, .function(type), scope(at: i), at: i, isFunction: true, signature: tokens.slice(start..<end), doc: doc(before: i))
        // The `(` is still to be read, and with it the parameters.
        return start + 1
    }

    private mutating func add(_ name: String, _ type: TSType, _ scope: Range<Int>, at i: Int, isFunction: Bool = false, signature: String = "", doc: String = "") {
        bindings.append(TSBinding(name: name, type: type, scope: scope, declaredAt: i, isFunction: isFunction,
                                  signature: signature.isEmpty ? name : signature, doc: doc))
    }

    /// From what opens the surrounding block to what closes it.
    private func scope(at i: Int) -> Range<Int> {
        let open = tokens.parent[i]
        return open < 0 ? 0..<max(1, tokens.count) : open..<max(open + 1, tokens.pair[open])
    }

    // MARK: Variables

    private mutating func variables(at i: Int) -> Int {
        var scope = scope(at: i)
        // `for (const x of …)`: the name also holds in the loop body.
        if tokens.isMark(scope.lowerBound, "("), tokens.isWord(scope.lowerBound - 1, "for") || tokens.isWord(scope.lowerBound - 1, "await") {
            scope = scope.lowerBound..<max(scope.upperBound, statementEnd(from: tokens.pair[scope.lowerBound] + 1))
        }
        var k = i + 1
        while let target = tokens[k] {
            let isPattern = target.isMark("{") || target.isMark("[")
            guard target.kind == .word || isPattern else { break }
            var parser = TSParser(tokens, at: isPattern ? tokens.pair[k] + 1 : k + 1)
            parser.members = { [self] in members($0) }
            _ = parser.take("!")
            var type = parser.take(":") ? parser.type() : nil
            let head = parser.i
            if tokens.isWord(parser.i, "of") {
                let end = tokens.expressionEnd(from: parser.i + 1)
                type = type ?? .element(.value(file: id, parser.i + 1..<max(parser.i + 1, end)))
                parser.i = parser.i + 1
            } else if parser.take("=") {
                let start = parser.i
                type = type ?? .value(file: id, start..<max(start, tokens.expressionEnd(from: start)))
            }
            // `let` with no type in sight: only the name goes in the list.
            if isPattern {
                pattern(at: k, type ?? .unknown, scope)
            } else {
                add(target.text, type ?? .unknown, scope, at: k, signature: tokens.slice(k..<head), doc: k == i + 1 ? doc(before: i) : "")
            }
            let end = tokens.isMark(parser.i - 1, "=") ? tokens.expressionEnd(from: parser.i) : parser.i
            guard tokens.isMark(end, ",") else { break }
            // The other names of the same `let`; each one's value is still to be read inside.
            k = end + 1
        }
        return i + 1
    }

    /// `const [a, b] = …` and `const { a, b: c } = …`.
    private mutating func pattern(at open: Int, _ type: TSType, _ scope: Range<Int>) {
        let isList = tokens.isMark(open, "[")
        var k = open + 1, position = 0
        while k < tokens.pair[open] {
            let isRest = tokens.isMark(k, "...")
            if isRest { k += 1 }
            guard let token = tokens[k] else { return }
            if token.isMark(",") { position += 1; k += 1; continue }
            var target = k
            var part: TSType = isList ? (isRest ? type : .item(type, position)) : (isRest ? .unknown : .member(type, token.text))
            if !isList, tokens.isMark(k + 1, ":") { target = k + 2 }
            if tokens.opens(target) {
                pattern(at: target, part, scope)
            } else if tokens[target]?.kind == .word {
                if case .unknown = type { part = .unknown }
                add(tokens[target]!.text, part, scope, at: target)
            }
            // A default value or whatever else there is, up to the next comma.
            k = target
            while k < tokens.pair[open], !tokens.isMark(k, ",") { k = tokens.opens(k) ? tokens.pair[k] + 1 : k + 1 }
        }
    }

    /// Where the statement that starts at `i` ends: a whole block, or up to the semicolon.
    private func statementEnd(from i: Int) -> Int {
        var k = i
        while let token = tokens[k], !token.isMark(";"), !token.isMark("}") {
            if token.isMark("{") { return tokens.pair[k] }
            k = tokens.opens(k) ? tokens.pair[k] + 1 : k + 1
        }
        return k
    }

    // MARK: Parameters

    /// The parameters of the `(` at `open`, if it belongs to a function and not to a call.
    private mutating func parameters(at open: Int) {
        let close = tokens.pair[open]
        guard close < tokens.count, !["if", "for", "while", "switch", "catch", "await"].contains(tokens[open - 1]?.text ?? "") else { return }
        var after = close + 1
        if tokens.isMark(after, ":") {
            var parser = TSParser(tokens, at: after + 1)
            _ = parser.type()
            after = parser.i
        }
        let isArrow = tokens.isMark(after, "=>")
        // Without the arrow, only the body in braces tells a function from a call.
        guard isArrow || (tokens.isMark(after, "{") && !tokens.isMark(open - 1, "=")) else { return }
        let body = isArrow ? after + 1 : after
        let end = tokens.isMark(body, "{") ? tokens.pair[body] : tokens.expressionEnd(from: body)
        var k = open + 1, position = 0
        while k < close {
            while let word = tokens[k], TSParser.modifiers.contains(word.text), tokens[k + 1]?.kind == .word { k += 1 }
            let isRest = tokens.isMark(k, "...")
            if isRest { k += 1 }
            guard let target = tokens[k] else { return }
            let isPattern = tokens.opens(k)
            var parser = TSParser(tokens, at: isPattern ? tokens.pair[k] + 1 : k + 1)
            parser.members = { [self] in members($0) }
            _ = parser.take("?")
            var type = parser.take(":") ? parser.type() : nil
            let head = parser.i
            if parser.take("=") {
                parser.i = tokens.expressionEnd(from: parser.i)
                type = type ?? .value(file: id, head + 1..<max(head + 1, parser.i))
            }
            let known = type ?? (isArrow ? .argument(file: id, arrow: open, parameter: position) : .unknown)
            if isPattern {
                pattern(at: k, known, open..<max(open + 1, end))
            } else if target.kind == .word {
                add(target.text, known, open..<max(open + 1, end), at: k, signature: tokens.slice(k..<head))
            }
            k = max(parser.i, k + 1)
            while k < close, !tokens.isMark(k, ",") { k = tokens.opens(k) ? tokens.pair[k] + 1 : k + 1 }
            k += 1
            position += 1
        }
    }

    /// `x => …`, without the parentheses.
    private mutating func bareArrow(at i: Int) {
        guard let name = tokens[i - 1], name.kind == .word, !tokens.isMark(i - 2, ":") else { return }
        let end = tokens.isMark(i + 1, "{") ? tokens.pair[i + 1] : tokens.expressionEnd(from: i + 1)
        add(name.text, .argument(file: id, arrow: i - 1, parameter: 0), i - 1..<max(i, end), at: i - 1)
    }

    /// The function whose type parameters or parentheses start at `i`, and where the signature ends.
    private func callable(at i: Int) -> (TSFunction, Int) {
        var parser = TSParser(tokens, at: i)
        parser.members = { [self] in members($0) }
        let generics = parser.typeParameters()
        let parameters = parser.parameters()
        let result: TSType = if parser.take(":") {
            parser.type()
        } else {
            tokens.isMark(parser.i, "{") ? .returned(file: id, body: parser.i) : .unknown
        }
        return (TSFunction(typeParameters: generics, parameters: parameters, result: result), parser.i)
    }

    // MARK: Members

    /// What is between the braces of a class, an interface or an object type.
    private func members(_ open: Int) -> ([TSMember], TSType?) {
        var found: [TSMember] = []
        var index: TSType?
        let close = tokens.pair[open]
        var i = open + 1
        while i < close, let first = tokens[i] {
            if first.isMark(";") || first.isMark(",") { i += 1; continue }
            let start = i
            var words: Set<String> = []
            while let word = tokens[i], TSParser.modifiers.contains(word.text), let next = tokens[i + 1],
                  next.kind == .word || next.kind == .string || next.isMark("[") || next.isMark("*") || next.isMark("{") {
                words.insert(word.text)
                i += 1
            }
            // A brace is missing: the body went to the end of the file and reached the outer declarations.
            if startsStatement(at: i) { break }
            if tokens.isMark(i, "*") { i += 1 }
            guard let name = tokens[i] else { break }
            // `[campo: string]: unknown`, a computed name, or the `static { … }` block.
            if tokens.opens(i) {
                var parser = TSParser(tokens, at: tokens.pair[i] + 1)
                parser.members = { [self] in members($0) }
                if name.isMark("["), parser.take(":") { index = parser.type() }
                i = max(parser.i, i + 1)
                continue
            }
            guard name.kind == .word || name.kind == .string || name.kind == .number else { i += 1; continue }
            var parser = TSParser(tokens, at: i + 1)
            parser.members = { [self] in members($0) }
            _ = parser.take("?") || parser.take("!")
            var member = TSMember(name: name.text, type: .unknown, isStatic: words.contains("static"),
                                  isPrivate: words.contains("private") || words.contains("protected") || name.text.hasPrefix("#"),
                                  isQuoted: name.kind != .word, signature: "", doc: doc(before: start))
            if tokens.isMark(parser.i, "(") || tokens.isMark(parser.i, "<") {
                let (function, end) = callable(at: parser.i)
                let isAccessor = words.contains("get") || words.contains("set")
                member.type = isAccessor ? function.result : .function(function)
                member.isMethod = !isAccessor
                // A getter is used as a property: `length: number`, without the parentheses.
                member.signature = isAccessor ? name.text + tokens.slice(tokens.pair[parser.i] + 1..<end) : tokens.slice(i..<end)
                if name.text == "constructor" { found += properties(ofConstructorAt: parser.i) }
                i = tokens.isMark(end, "{") ? tokens.pair[end] + 1 : max(end, i + 1)
            } else {
                let typed = parser.take(":")
                if typed { member.type = parser.type() }
                member.signature = tokens.slice(i..<parser.i)
                if parser.take("=") {
                    let value = parser.i..<max(parser.i, tokens.expressionEnd(from: parser.i))
                    if !typed { member.type = .value(file: id, value) }
                    parser.i = value.upperBound
                }
                i = max(parser.i, i + 1)
            }
            if name.text != "constructor", !found.contains(where: { $0.name == member.name && $0.isStatic == member.isStatic }) { found.append(member) }
        }
        return (found, index)
    }

    private static let statements: Set<String> = ["function", "let", "const", "var", "class", "interface", "type", "enum", "export", "import"]

    /// `let a` or `function f`, with the name on the same line. A field `let` or a method `type()`
    /// also start with these words, but after them another name never comes without a line break.
    private func startsStatement(at i: Int) -> Bool {
        guard let word = tokens[i], word.kind == .word, Self.statements.contains(word.text), let next = tokens[i + 1] else { return false }
        return next.kind == .word && !next.startsLine
    }

    /// `constructor(private readonly entrada: ByteStream)` also declares a field.
    private func properties(ofConstructorAt open: Int) -> [TSMember] {
        var found: [TSMember] = []
        var i = open + 1
        while i < tokens.pair[open] {
            var words: Set<String> = []
            let start = i
            while let word = tokens[i], TSParser.modifiers.contains(word.text), tokens[i + 1]?.kind == .word { words.insert(word.text); i += 1 }
            if !words.isEmpty, let name = tokens[i] {
                var parser = TSParser(tokens, at: i + 1)
                parser.members = { [self] in members($0) }
                _ = parser.take("?")
                let type = parser.take(":") ? parser.type() : TSType.unknown
                found.append(TSMember(name: name.text, type: type, isPrivate: words.contains("private") || words.contains("protected"),
                                      signature: tokens.slice(i..<parser.i), doc: doc(before: start)))
            }
            while i < tokens.pair[open], !tokens.isMark(i, ",") { i = tokens.opens(i) ? tokens.pair[i] + 1 : i + 1 }
            i += 1
        }
        return found
    }

    // MARK: Documentation

    /// The comments right above the declaration, as running text. A `/** */` goes up to the first
    /// `@` tag, which is for whoever reads the library.
    private func doc(before i: Int) -> String {
        guard showsDocs, let token = tokens[i], !tokens.comments.isEmpty else { return "" }
        // The first comment after the previous symbol; one on that symbol's line is about it.
        var first = i
        while let previous = tokens[first - 1], !previous.startsLine, !tokens[first]!.startsLine { first -= 1 }
        let top = tokens[first]!.startsLine ? tokens[first]!.start : token.start
        var end = top
        var lines: [String] = []
        for range in tokens.comments.reversed() where NSMaxRange(range) <= end {
            let between = tokens.text.substring(with: NSRange(location: NSMaxRange(range), length: end - NSMaxRange(range)))
            let lineStart = tokens.text.lineRange(for: NSRange(location: range.location, length: 0)).location
            let before = tokens.text.substring(with: NSRange(location: lineStart, length: range.location - lineStart))
            guard between.allSatisfy(\.isWhitespace), between.filter({ $0 == "\n" }).count == 1, before.allSatisfy(\.isWhitespace) else { break }
            let comment = tokens.text.substring(with: range)
            let isBlock = comment.hasPrefix("/*")
            if isBlock, !lines.isEmpty { break }
            let text = isBlock ? String(comment.dropFirst(2).dropLast(2)) : String(comment.dropFirst(2))
            lines.insert(contentsOf: text.components(separatedBy: "\n").map {
                $0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: #"^\*+ ?"#, with: "", options: .regularExpression)
            }, at: 0)
            end = lineStart
            if isBlock { break }
        }
        return lines.prefix { !$0.hasPrefix("@") }.joined(separator: " ")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
