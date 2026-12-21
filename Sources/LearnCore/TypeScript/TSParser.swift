import Foundation

/// Lê um tipo a partir de um símbolo.
struct TSParser {
    static let modifiers: Set<String> = [
        "public", "private", "protected", "readonly", "static", "abstract", "override", "declare", "async", "get", "set", "accessor",
    ]

    let tokens: TSTokens
    var i: Int
    /// Quem lê o que há entre as chaves de um tipo de objeto.
    var members: ((Int) -> ([TSMember], TSType?))?

    init(_ tokens: TSTokens, at i: Int) {
        self.tokens = tokens
        self.i = i
    }

    mutating func take(_ mark: String) -> Bool {
        guard tokens.isMark(i, mark) else { return false }
        i += 1
        return true
    }

    mutating func type() -> TSType {
        _ = take("|")
        var parts = [intersection()]
        while take("|") { parts.append(intersection()) }
        return parts.count == 1 ? parts[0] : .union(parts)
    }

    private mutating func intersection() -> TSType {
        _ = take("&")
        var parts = [postfix()]
        while take("&") { parts.append(postfix()) }
        return parts.count == 1 ? parts[0] : .intersection(parts)
    }

    private mutating func postfix() -> TSType {
        var type = primary()
        while tokens.isMark(i, "["), tokens[i]?.startsLine == false {
            let close = tokens.pair[i]
            if close == i + 1 {
                type = .array(type)
            } else if let key = tokens[i + 1], key.kind == .string {
                type = .member(type, String(key.text.dropFirst().dropLast()))
            } else {
                type = .element(type)
            }
            i = close + 1
        }
        return type
    }

    private mutating func primary() -> TSType {
        guard let token = tokens[i] else { return .unknown }
        switch token.kind {
        case .string:
            // Um tipo com partes trocáveis (`border-${lado}`) continua sendo um texto.
            i += 1
            while tokens.isMark(i, "${") { i = tokens.pair[i] + 2 }
            return .string
        case .number: i += 1; return .number
        case .regex: return .unknown
        case .mark: break
        case .word:
            i += 1
            switch token.text {
            case "typeof":
                guard let name = tokens[i], name.kind == .word else { return .unknown }
                i += 1
                var type = TSType.typeOf(name.text)
                while take("."), let key = tokens[i] { type = .member(type, key.text); i += 1 }
                return type
            case "keyof": _ = postfix(); return .string
            case "readonly", "unique", "asserts": return postfix()
            case "new", "abstract": return type()
            case "infer": return primary()
            case "is": return .boolean
            case "true", "false": return .boolean
            default: break
            }
            // `x is T`, o que devolve uma função que confere um tipo.
            if tokens.isWord(i, "is"), tokens[i]?.startsLine == false { i += 1; _ = type(); return .boolean }
            var name = token.text
            while tokens.isMark(i, "."), let next = tokens[i + 1], next.kind == .word { name = next.text; i += 2 }
            return .named(name, arguments())
        }
        switch token.text {
        case "-": i += 1; return primary()
        case "{":
            let open = i
            i = tokens.pair[open] + 1
            let (found, index) = members?(open) ?? ([], nil)
            return .object(found, index: index)
        case "[":
            let close = tokens.pair[i]
            var parts: [TSType] = []
            i += 1
            while i < close {
                let isRest = take("...")
                if tokens[i]?.kind == .word, tokens.isMark(i + 1, ":") { i += 2 } else if tokens.isMark(i + 1, "?"), tokens.isMark(i + 2, ":") { i += 3 }
                let before = i
                let part = type()
                parts.append(isRest ? .element(part) : part)
                _ = take("?")
                if !take(","), i == before { i += 1 }
            }
            i = close + 1
            return .tuple(parts)
        case "<", "(":
            let isFunction = token.text == "<" || tokens.isMark(tokens.pair[i] + 1, "=>")
            if isFunction {
                let generics = typeParameters()
                let parameters = parameters()
                guard take("=>") else { return .unknown }
                return .function(TSFunction(typeParameters: generics, parameters: parameters, result: type()))
            }
            let close = tokens.pair[i]
            i += 1
            let inner = type()
            i = close + 1
            return inner
        default: return .unknown
        }
    }

    /// `<string, Token[]>`, os argumentos de um tipo.
    mutating func arguments() -> [TSType] {
        guard tokens.isMark(i, "<") else { return [] }
        let start = i
        i += 1
        var found: [TSType] = []
        repeat { found.append(type()) } while take(",")
        guard take(">") else { i = start; return [] }
        return found
    }

    /// `<K, V extends object = {}>`, os nomes que uma declaração genérica cria.
    mutating func typeParameters() -> [String] {
        guard take("<") else { return [] }
        var names: [String] = []
        while let name = tokens[i], name.kind == .word {
            names.append(name.text)
            i += 1
            if tokens.isWord(i, "extends") { i += 1; _ = type() }
            if take("=") { _ = type() }
            if !take(",") { break }
        }
        _ = take(">")
        return names
    }

    mutating func parameters() -> [TSParameter] {
        guard tokens.isMark(i, "(") else { return [] }
        let close = tokens.pair[i]
        i += 1
        var found: [TSParameter] = []
        while i < close {
            while let word = tokens[i], Self.modifiers.contains(word.text), tokens[i + 1]?.kind == .word { i += 1 }
            let isRest = take("...")
            guard let name = tokens[i] else { break }
            i = tokens.opens(i) ? tokens.pair[i] + 1 : i + 1
            _ = take("?")
            let type = take(":") ? type() : nil
            found.append(TSParameter(name: name.text, type: type, isRest: isRest))
            while i < close, !tokens.isMark(i, ",") { i = tokens.opens(i) ? tokens.pair[i] + 1 : i + 1 }
            i += 1
        }
        i = min(close + 1, max(i, close + 1))
        return found
    }
}
