import Foundation

/// Figures out the type of what comes before the dot. File 0 is the learner's; the others are what
/// the course and the language already declare. What the learner declares with the same name wins,
/// as at run time.
struct TSResolver {
    let files: [TSSource]
    /// Types that point to themselves can't hang the editor.
    private static let maxDepth = 40

    private var user: TSSource { files[0] }

    // MARK: Members

    /// What fits after the dot. `inside` says whether the one asking is inside the class.
    func members(of type: TSType, inside: Bool, depth: Int = 0) -> [TSMember] {
        guard depth < Self.maxDepth else { return [] }
        switch resolve(type, depth) {
        case .named(let name, let args):
            guard let found = declaration(name) else { return [] }
            let map = arguments(of: found, args)
            var list = found.members.filter { !$0.isStatic && (inside || !$0.isPrivate) }
            // The learner's class, while it is being written, may declare less than its parents.
            for parent in found.parents {
                let inherited = members(of: parent, inside: inside, depth: depth + 1)
                list += inherited.filter { new in !list.contains { $0.name == new.name } }
            }
            return list.map { $0.replacing(map) }
        case .object(let members, _): return members
        case .tuple(let parts): return members(of: .array(.union(parts)), inside: inside, depth: depth + 1)
        case .typeOf(let name): return declaration(name)?.members.filter { $0.isStatic && (inside || !$0.isPrivate) } ?? []
        case .intersection(let parts):
            return parts.reduce(into: []) { list, part in
                list += members(of: part, inside: inside, depth: depth + 1).filter { new in !list.contains { $0.name == new.name } }
            }
        case .union(let parts):
            // A string or a number only has what is common to all; among objects, each variant
            // contributes its fields, which the learner reaches after checking which one it is.
            let lists = parts.map { members(of: $0, inside: inside, depth: depth + 1) }
            guard let first = lists.first, !lists.contains(where: \.isEmpty) else { return [] }
            let shared = first.filter { m in lists.allSatisfy { $0.contains { $0.name == m.name } } }
            if parts.contains(where: isPrimitive) { return shared }
            return lists.joined().reduce(into: shared) { list, m in if !list.contains(where: { $0.name == m.name }) { list.append(m) } }
        default: return []
        }
    }

    private func isPrimitive(_ type: TSType) -> Bool {
        if case .named(let name, _) = type { return ["string", "number", "boolean", "bigint", "symbol"].contains(name) }
        return false
    }

    private func member(_ name: String, of type: TSType, _ depth: Int) -> TSType? {
        if let found = members(of: type, inside: true, depth: depth + 1).first(where: { $0.name == name || ($0.isQuoted && $0.name.dropFirst().dropLast() == name) }) {
            return found.type
        }
        // `attrs.class`, when `attrs` accepts any name.
        return switch resolve(type, depth + 1) {
        case .named("Record", let args): args.last
        case .object(_, let index): index
        case .named(let name, _): declaration(name)?.index
        default: nil
        }
    }

    private static let primitives = ["string": "String", "number": "Number", "boolean": "Boolean", "ReadonlyArray": "Array", "ReadonlyMap": "Map", "ReadonlySet": "Set"]

    func declaration(_ name: String) -> TSDeclaration? {
        let name = Self.primitives[name] ?? name
        for file in files { if let found = file.types[name] { return found } }
        return nil
    }

    private func arguments(of declaration: TSDeclaration, _ args: [TSType]) -> [String: TSType] {
        Dictionary(declaration.parameters.enumerated().map { ($1, $0 < args.count ? args[$0] : .unknown) }, uniquingKeysWith: { a, _ in a })
    }

    // MARK: Types

    /// Peels a type's layers until something with members is left: follows the `type`s, computes
    /// the values, and forgets the `null` and `undefined` in unions.
    func resolve(_ type: TSType, _ depth: Int = 0) -> TSType {
        guard depth < Self.maxDepth else { return .unknown }
        switch type {
        case .named(let name, let args):
            if let inner = args.first, ["Readonly", "Partial", "Required", "NonNullable", "Awaited"].contains(name) { return resolve(inner, depth + 1) }
            guard let found = declaration(name), let alias = found.alias else { return type }
            return resolve(alias.replacing(arguments(of: found, args)), depth + 1)
        case .union(let parts):
            var list: [TSType] = []
            for part in parts {
                switch resolve(part, depth + 1) {
                case .named("null", _), .named("undefined", _), .named("void", _), .named("never", _): continue
                case .union(let inner): list += inner
                case .named(let name, let args): if args.isEmpty, list.contains(where: { $0.written == name }) { continue } else { list.append(.named(name, args)) }
                case let other: list.append(other)
                }
            }
            return list.count == 1 ? list[0] : list.isEmpty ? .unknown : .union(list)
        case .value(let file, let range): return resolve(value(files[file], range, depth + 1), depth + 1)
        case .returned(let file, let body): return resolve(returned(files[file], body, depth + 1), depth + 1)
        case .typeOf(let name):
            // `typeof breakLines`, the type of a function or a value, and not of a class.
            if declaration(name)?.isClass == true { return type }
            guard let found = files.lazy.compactMap({ file in file.bindings.last { $0.name == name } }).first else { return .unknown }
            return resolve(found.type, depth + 1)
        case .element(let list): return resolve(element(of: list, depth + 1), depth + 1)
        case .member(let owner, let name): return member(name, of: owner, depth).map { resolve($0, depth + 1) } ?? .unknown
        case .item(let list, let i):
            if case .tuple(let parts) = resolve(list, depth + 1) { return i < parts.count ? resolve(parts[i], depth + 1) : .unknown }
            return resolve(.element(list), depth + 1)
        case .argument(let file, let arrow, let parameter): return resolve(argument(files[file], arrow, parameter, depth + 1), depth + 1)
        default: return type
        }
    }

    /// What a loop or an index takes out of a collection.
    private func element(of list: TSType, _ depth: Int) -> TSType {
        switch resolve(list, depth) {
        case .named(let name, let args):
            switch name {
            case "string": return .string
            case "Map", "ReadonlyMap": return .tuple(args)
            case "Record": return args.count > 1 ? args[1] : .unknown
            default:
                if let first = args.first { return first }
                // `Uint8Array` and whatever extends `Array<…>` say what they hold in the index or
                // in the parent.
                guard let found = declaration(name) else { return .unknown }
                return found.index ?? found.parents.first.map { .element($0) } ?? (name.hasSuffix("Array") ? .number : .unknown)
            }
        case .tuple(let parts): return .union(parts)
        case .object(_, let index): return index ?? .unknown
        default: return .unknown
        }
    }

    private func returned(_ file: TSSource, _ body: Int, _ depth: Int) -> TSType {
        let tokens = file.tokens
        guard tokens.isMark(body, "{") else { return .value(file: file.id, body..<max(body, tokens.expressionEnd(from: body))) }
        var i = body + 1
        while i < tokens.pair[body] {
            if tokens.isWord(i, "return") { return .value(file: file.id, i + 1..<max(i + 1, tokens.expressionEnd(from: i + 1))) }
            // An inner function's `return` isn't this one's.
            i = tokens.isMark(i, "=>") && tokens.isMark(i + 1, "{") ? tokens.pair[i + 1] + 1 : i + 1
        }
        return .unknown
    }

    // MARK: Values

    /// The type of a whole expression. Looks for the lowest-precedence operator outside parentheses.
    private func value(_ file: TSSource, _ range: Range<Int>, _ depth: Int) -> TSType {
        let tokens = file.tokens
        guard depth < Self.maxDepth, !range.isEmpty, let first = tokens[range.lowerBound], range.upperBound <= tokens.count else { return .unknown }
        let part = { (r: Range<Int>) -> TSType in .value(file: file.id, r) }
        var marks: [(Int, String)] = []
        var i = range.lowerBound
        while i < range.upperBound {
            let token = tokens.all[i]
            if token.kind == .mark || ["as", "satisfies", "instanceof", "in"].contains(token.text), i > range.lowerBound { marks.append((i, token.text)) }
            i = tokens.opens(i) ? tokens.pair[i] + 1 : i + 1
        }
        func mark(_ texts: String...) -> Int? { marks.last { texts.contains($0.1) }?.0 }
        func after(_ k: Int) -> Range<Int> { k + 1..<max(k + 1, range.upperBound) }

        // `x => …`, `(a, b) => …`
        if let arrow = marks.first(where: { $0.1 == "=>" })?.0, first.isMark("(") || arrow == range.lowerBound + 1 {
            var parser = TSParser(tokens, at: range.lowerBound)
            return .function(TSFunction(parameters: parser.parameters(), result: .returned(file: file.id, body: arrow + 1)))
        }
        if let ask = marks.first(where: { $0.1 == "?" })?.0, let colon = marks.first(where: { $0.1 == ":" && $0.0 > ask })?.0 {
            return .union([part(ask + 1..<colon), part(after(colon))])
        }
        if let k = mark("??", "||") { return .union([part(range.lowerBound..<k), part(after(k))]) }
        if let k = mark("&&") { return part(after(k)) }
        if mark("===", "!==", "==", "!=", "<", ">", "<=", "instanceof", "in") != nil, !marks.contains(where: { $0.1 == "<" && tokens.callAfterTypeArguments(at: $0.0) != nil }) { return .boolean }
        if let k = mark("as", "satisfies") {
            if tokens.isWord(k + 1, "const") { return part(range.lowerBound..<k) }
            return file.type(at: k + 1)
        }
        if first.isMark("!") { return .boolean }
        if let k = mark("+") {
            let sides = [part(range.lowerBound..<k), part(after(k))].map { resolve($0, depth + 1) }
            if sides.contains(where: { $0.written == "string" }) { return .string }
            return sides.allSatisfy { $0.written == "number" } ? .number : .unknown
        }
        if first.isMark("-") || first.isMark("+") || first.isMark("~") || mark("-", "*", "/", "%", "**", "&", "|", "^", "<<") != nil { return .number }
        if first.kind == .word {
            switch first.text {
            case "typeof": return .string
            case "await":
                if case .named("Promise", let args) = resolve(part(after(range.lowerBound)), depth + 1) { return args.first ?? .unknown }
                return part(after(range.lowerBound))
            case "function", "class", "yield", "void", "delete": return .unknown
            default: break
            }
        }
        if first.isMark("{"), tokens.pair[range.lowerBound] == range.upperBound - 1 { return literal(file, range.lowerBound) }
        return ending(file, at: range.upperBound - 1, depth + 1)
    }

    /// `{ a: 1, b, ...c }`
    private func literal(_ file: TSSource, _ open: Int) -> TSType {
        let tokens = file.tokens
        var members: [TSMember] = []
        var i = open + 1
        while i < tokens.pair[open], let name = tokens[i] {
            let end = tokens.expressionEnd(from: tokens.isMark(i + 1, ":") ? i + 2 : i)
            if name.kind == .word || name.kind == .string {
                let value = tokens.isMark(i + 1, ":") ? i + 2..<max(i + 2, end) : i..<i + 1
                members.append(TSMember(name: name.text, type: .value(file: file.id, value), isQuoted: name.kind == .string, signature: name.text))
            }
            i = max(end, i) + 1
        }
        return .object(members, index: nil)
    }

    /// The type of the value that ends at symbol `i`: `s`, `this.campo`, `f(x)`, `lista[0]`, `x!`…
    func ending(_ file: TSSource, at i: Int, _ depth: Int = 0) -> TSType {
        let tokens = file.tokens
        guard depth < Self.maxDepth, let token = tokens[i] else { return .unknown }
        switch token.kind {
        case .string: return .string
        case .number: return .number
        case .regex: return .named("RegExp", [])
        case .word:
            if tokens.isMark(i - 1, ".") || tokens.isMark(i - 1, "?.") {
                return member(token.text, of: ending(file, at: i - 2, depth + 1), depth) ?? .unknown
            }
            if tokens.isWord(i - 1, "new") { return .named(token.text, []) }
            return name(token.text, in: file, at: i)
        case .mark: break
        }
        switch token.text {
        case "!": return tokens.endsExpression(i - 1) ? ending(file, at: i - 1, depth + 1) : .unknown
        case ")":
            let open = tokens.pair[i]
            guard open < i else { return .unknown }
            guard let callee = callee(tokens, open) else { return .value(file: file.id, open + 1..<max(open + 1, i)) }
            return call(file, callee: callee, open: open, depth + 1)
        case "]":
            let open = tokens.pair[i]
            guard open < i else { return .unknown }
            guard tokens.endsExpression(open - 1), !tokens.isMark(open - 1, "}") else {
                let isSpread = tokens.isMark(open + 1, "...")
                let first = isSpread ? open + 2 : open + 1
                guard first < i else { return .array(.unknown) }
                let item = TSType.value(file: file.id, first..<max(first + 1, tokens.expressionEnd(from: first)))
                return .array(isSpread ? .element(item) : item)
            }
            let owner = ending(file, at: tokens.isMark(open - 1, "?.") ? open - 2 : open - 1, depth + 1)
            if let key = tokens[open + 1], open + 2 == i {
                if key.kind == .number, let k = Int(key.text) { return .item(owner, k) }
                if key.kind == .string, let found = member(String(key.text.dropFirst().dropLast()), of: owner, depth) { return found }
            }
            return .element(owner)
        case "}":
            let open = tokens.pair[i]
            return open < i ? literal(file, open) : .unknown
        default: return .unknown
        }
    }

    /// The last symbol of what is called by the `(` at `open`, without the type arguments; nil when
    /// the parentheses only group.
    private func callee(_ tokens: TSTokens, _ open: Int) -> Int? {
        var i = open - 1
        if tokens.isMark(i, "?.") { i -= 1 }
        if tokens.isMark(i, ">") {
            var depth = 0
            while i >= 0 {
                if tokens.isMark(i, ">") { depth += 1 } else if tokens.isMark(i, "<") { depth -= 1 }
                i -= 1
                if depth == 0 { break }
            }
            return tokens[i]?.kind == .word ? i : nil
        }
        return tokens.endsExpression(i) && !tokens.isMark(i, "}") ? i : nil
    }

    private func call(_ file: TSSource, callee i: Int, open: Int, _ depth: Int) -> TSType {
        let tokens = file.tokens
        let given = file.arguments(at: i + 1)
        if tokens.isWord(i - 1, "new") {
            let name = tokens[i]!.text
            if !given.isEmpty { return .named(name, given) }
            // `new Set(lista)` holds what the list holds.
            if name == "Set", tokens[open + 1]?.isMark(")") == false {
                return .named(name, [.element(.value(file: file.id, open + 1..<max(open + 1, tokens.expressionEnd(from: open + 1))))])
            }
            return .named(name, [])
        }
        if !tokens.isMark(i - 1, "."), let converted = ["String": TSType.string, "Number": .number, "Boolean": .boolean][tokens[i]!.text] { return converted }
        guard case .function(let function) = resolve(ending(file, at: i, depth + 1), depth + 1) else { return .unknown }
        guard !function.typeParameters.isEmpty else { return function.result }
        var map = Dictionary(zip(function.typeParameters, given), uniquingKeysWith: { a, _ in a })
        if map.isEmpty {
            var k = open + 1
            for parameter in function.parameters where k < tokens.pair[open] {
                let end = tokens.expressionEnd(from: k)
                if let type = parameter.type { bind(type, .value(file: file.id, k..<max(k, end)), function.typeParameters, &map, depth + 1) }
                k = end + 1
            }
        }
        for name in function.typeParameters where map[name] == nil { map[name] = .unknown }
        return function.result.replacing(map)
    }

    /// Figures out the type parameters from the arguments: `map`'s `U` from what the function returns.
    private func bind(_ parameter: TSType, _ argument: TSType, _ names: [String], _ map: inout [String: TSType], _ depth: Int) {
        guard depth < Self.maxDepth else { return }
        switch parameter {
        case .named(let name, let args):
            if args.isEmpty { if names.contains(name), map[name] == nil { map[name] = argument }; return }
            if ["Array", "ReadonlyArray", "Iterable", "ArrayLike", "Set"].contains(name) { return bind(args[0], .element(argument), names, &map, depth + 1) }
            if case .named(let other, let given) = resolve(argument, depth), other == name {
                for (a, b) in zip(args, given) { bind(a, b, names, &map, depth + 1) }
            }
        case .function(let f):
            if case .function(let g) = resolve(argument, depth) { bind(f.result, g.result, names, &map, depth + 1) }
        case .union(let parts): for part in parts { bind(part, argument, names, &map, depth + 1) }
        case .tuple(let parts): for (k, part) in parts.enumerated() { bind(part, .item(argument, k), names, &map, depth + 1) }
        default: break
        }
    }

    /// The parameter of a function passed to a call has the type the call expects.
    private func argument(_ file: TSSource, _ arrow: Int, _ parameter: Int, _ depth: Int) -> TSType {
        let tokens = file.tokens
        let open = tokens.parent[arrow]
        guard open >= 0, tokens.isMark(open, "("), let callee = callee(tokens, open), !tokens.isWord(callee - 1, "new") else { return .unknown }
        var position = 0, k = open + 1
        while k < arrow { if tokens.isMark(k, ",") { position += 1 }; k = tokens.opens(k) ? tokens.pair[k] + 1 : k + 1 }
        guard case .function(let function) = resolve(ending(file, at: callee, depth + 1), depth + 1), position < function.parameters.count,
              let expected = function.parameters[position].type, case .function(let shape) = resolve(expected, depth + 1),
              parameter < shape.parameters.count, let type = shape.parameters[parameter].type else { return .unknown }
        // The `U` of `reduce` comes from the initial value.
        var map: [String: TSType] = [:]
        if !function.typeParameters.isEmpty {
            var k = open + 1
            for (p, other) in function.parameters.enumerated() where k < tokens.pair[open] {
                let end = tokens.expressionEnd(from: k)
                if p != position, let type = other.type { bind(type, .value(file: file.id, k..<max(k, end)), function.typeParameters, &map, depth + 1) }
                k = end + 1
            }
        }
        return type.replacing(map)
    }

    // MARK: Names

    private func name(_ name: String, in file: TSSource, at i: Int) -> TSType {
        if name == "this" { return enclosingClass(file, i).map { .named($0, (file.types[$0]?.parameters ?? []).map { .named($0, []) }) } ?? .unknown }
        if name == "super" { return enclosingClass(file, i).flatMap { file.types[$0]?.parents.first } ?? .unknown }
        if ["true", "false"].contains(name) { return .boolean }
        if ["null", "undefined"].contains(name) { return .named(name, []) }
        if let found = binding(name, in: file, at: i) { return found.type }
        if file.types[name]?.isClass == true { return .typeOf(name) }
        for other in files.dropFirst() {
            if let found = other.bindings.last(where: { $0.name == name }) { return found.type }
            if other.types[name]?.isClass == true { return .typeOf(name) }
        }
        return .unknown
    }

    /// The name declared in the innermost block; between two in the same block, the last one before `i`.
    private func binding(_ name: String, in file: TSSource, at i: Int) -> TSBinding? {
        file.bindings.filter { $0.name == name && $0.scope.contains(i) }.max {
            ($0.scope.lowerBound, $0.declaredAt < i ? 1 : 0, $0.declaredAt) < ($1.scope.lowerBound, $1.declaredAt < i ? 1 : 0, $1.declaredAt)
        }
    }

    func enclosingClass(_ file: TSSource, _ i: Int) -> String? {
        guard i >= 0, i < file.tokens.count else { return nil }
        var open = file.tokens.parent[i]
        while open >= 0 {
            if let name = file.classes[open] { return name }
            open = file.tokens.parent[open]
        }
        return nil
    }

    /// Everything that has a name after symbol `i` of the learner's code, from nearest to farthest.
    func names(after i: Int) -> [(name: String, type: TSType?, binding: TSBinding?, declaration: TSDeclaration?)] {
        var seen: Set<String> = []
        var found: [(String, TSType?, TSBinding?, TSDeclaration?)] = []
        func add(_ name: String, _ type: TSType?, _ binding: TSBinding?, _ declaration: TSDeclaration?) {
            if !name.hasPrefix("__"), seen.insert(name).inserted { found.append((name, type, binding, declaration)) }
        }
        // The name the learner is declaring now doesn't suggest itself.
        for b in user.bindings.filter({ $0.scope.contains(max(0, i)) && $0.declaredAt != i + 1 }).sorted(by: { ($0.scope.lowerBound, $1.declaredAt) > ($1.scope.lowerBound, $0.declaredAt) }) {
            add(b.name, b.type, b, nil)
        }
        for file in files {
            if file.id > 0 { for b in file.bindings { add(b.name, b.type, b, nil) } }
            for (name, d) in file.types.sorted(by: { $0.key < $1.key }) where file.id < files.count - 1 || d.isClass { add(name, nil, nil, d) }
        }
        return found
    }
}
