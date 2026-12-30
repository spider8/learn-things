import Foundation
import LearnCore

/// Os combinadores do capítulo analisando um texto, uma chamada por vez. As peças e a gramática
/// são as dos dois blocos de código de lá: o teste roda aquele JavaScript com as funções
/// embrulhadas e compara a lista de chamadas inteira.
public struct CombinatorTrace: Sendable {
    /// O valor que um parser devolve, escrito como o JavaScript o escreveria.
    public indirect enum Value: Hashable, Sendable, CustomStringConvertible {
        case number(Int), text(String), list([Value])

        public var description: String {
            switch self {
            case .number(let n): "\(n)"
            case .text(let t): "\"\(t)\""
            case .list(let items): "[" + items.map(\.description).joined(separator: ", ") + "]"
            }
        }
    }

    public enum Rule: Sendable {
        case expr, term, factor, number

        /// O nome que a regra tem no código do capítulo.
        public func name(for language: AppLanguage) -> String {
            switch self {
            case .expr: "expr"
            case .term: language.t("term", "termo")
            case .factor: language.t("factor", "fator")
            case .number: language.t("number", "numero")
            }
        }
    }

    public struct Call: Sendable, Identifiable {
        public let id: Int
        public let parent: Int?
        public let depth: Int
        /// `map`, `seq`, `choice`, `many`, `lazy`, `"+"` ou `numero`.
        public let label: String
        /// A regra que esta função é, quando ela tem nome na gramática.
        public let rule: Rule?
        public let position: Int
        public let isLeaf: Bool
        public fileprivate(set) var children: [Int] = []
        /// O passo em que a chamada abriu e o passo em que devolveu.
        public fileprivate(set) var opened: Int
        public fileprivate(set) var closed: Int?
        /// nil quando devolveu `null`.
        public fileprivate(set) var result: Result?

        public struct Result: Hashable, Sendable {
            public let value: Value
            public let end: Int
        }
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case call, value, null, done }
        public let kind: Kind
        /// A chamada que o passo mostra.
        public let call: Int
        /// HTML curto, com <code>.
        public let message: String
    }

    /// Uma coluna por letra: é o que cabe embaixo das caixas.
    public static let limit = TypingLimit.characters(9)

    /// Com os espaços: as definições do capítulo não os pulam, e a análise para neles.
    public let input: [String]
    public private(set) var calls: [Call] = []
    public private(set) var steps: [Step] = []
    /// O valor devolvido por `expr`, ou nil.
    public private(set) var result: Call.Result?

    private let language: AppLanguage
    private let numberFirst: Bool

    /// - numberFirst: a ordem do `choice` de `fator`: número antes do parêntese, como no capítulo.
    public init(_ source: String, numberFirst: Bool = true, language: AppLanguage) {
        input = source.map(String.init)
        self.numberFirst = numberFirst
        self.language = language
        result = run(grammar(.expr), at: 0, parent: nil)
        let left = input.count - (result?.end ?? 0)
        let space = input.dropFirst(result?.end ?? 0).first == " " ? t(" No definition in the chapter skips spaces.", " Nenhuma definição do capítulo pula espaços.") : ""
        let ending = switch (result, left) {
        case (let r?, 0): t("The whole input was read. The value of \(code("expr")) is \(code(r.value.description)).", "A entrada inteira foi lida. O valor de \(code("expr")) é \(code(r.value.description)).")
        case (let r?, _): t("\(code("expr")) returned a value and stopped at \(r.end), with \(language.many(left, "character", "characters", "caractere", "caracteres")) left. Whoever called it has to check that nothing is left over.", "\(code("expr")) devolveu um valor e parou em \(r.end), com \(language.many(left, "character", "characters", "caractere", "caracteres")) sobrando. Quem chamou precisa conferir que não sobrou nada.")
        default: t("\(code("expr")) returned \(code("null")): the input isn't an expression. The value doesn't say where the problem is.", "\(code("expr")) devolveu \(code("null")): a entrada não é uma expressão. O valor não diz onde está o problema.")
        }
        steps.append(Step(kind: .done, call: 0, message: ending + space))
    }

    // MARK: - A gramática do capítulo

    private indirect enum Parser {
        case token(String), number
        case seq([Parser]), choice([Parser], rule: Rule?), many(Parser), lazy(Rule)
        case map(Parser, fold: Fold, rule: Rule?)
    }

    private enum Fold { case left, middle }

    private func grammar(_ rule: Rule) -> Parser {
        func chain(_ item: Rule, _ op: String, rule: Rule) -> Parser {
            .map(.seq([grammar(item), .many(.seq([.token(op), grammar(item)]))]), fold: .left, rule: rule)
        }
        switch rule {
        case .expr: return chain(.term, "+", rule: .expr)
        case .term: return chain(.factor, "*", rule: .term)
        case .factor:
            let group = Parser.map(.seq([.token("("), .lazy(.expr), .token(")")]), fold: .middle, rule: nil)
            return .choice(numberFirst ? [.number, group] : [group, .number], rule: .factor)
        case .number: return .number
        }
    }

    // MARK: - As chamadas

    private mutating func run(_ parser: Parser, at position: Int, parent: Int?) -> Call.Result? {
        switch parser {
        case .token(let text):
            let seen = shown(position)
            let found = input.indices.contains(position) && input[position] == text
            return leaf(parser, at: position, parent: parent, returning: found ? .init(value: .text(text), end: position + 1) : nil, found
                ? t("\(code("token(\"\(text)\")")) finds \(code(text)) at \(position) and moves to \(position + 1).", "\(code("token(\"\(text)\")")) acha \(code(text)) em \(position) e avança para \(position + 1).")
                : t("\(code("token(\"\(text)\")")) finds \(seen) at \(position) and returns \(code("null")).", "\(code("token(\"\(text)\")")) acha \(seen) em \(position) e devolve \(code("null"))."))
        case .number:
            let digit = input.indices.contains(position) ? Int(input[position]) : nil
            let name = code(Rule.number.name(for: language))
            return leaf(parser, at: position, parent: parent, returning: digit.map { .init(value: .number($0), end: position + 1) }, digit != nil
                ? t("\(name) reads the digit at \(position) and returns \(code("\(digit!)")), position \(position + 1).", "\(name) lê o dígito em \(position) e devolve \(code("\(digit!)")), posição \(position + 1).")
                : t("\(name) finds \(shown(position)) at \(position) and returns \(code("null")).", "\(name) acha \(shown(position)) em \(position) e devolve \(code("null"))."))
        case .lazy(let rule):
            let id = open(parser, at: position, parent: parent)
            say(.call, id, t(
                "\(code("lazy")) calls its function now, during the parse, and only then reads \(code(rule.name(for: language))).",
                "\(code("lazy")) chama a função dela agora, durante a análise, e só então lê \(code(rule.name(for: language)))."
            ))
            let r = run(grammar(rule), at: position, parent: id)
            close(id, r)
            return r
        case .map(let inner, let fold, let rule):
            let id = open(parser, at: position, parent: parent)
            // O `map` só repassa a chamada: ele e o `seq` de dentro abrem no mesmo passo.
            let r = run(inner, at: position, parent: id, announcing: rule)
            guard let r else { close(id, nil); return nil }
            let mapped = Call.Result(value: Self.apply(fold, to: r.value), end: r.end)
            close(id, mapped)
            say(.value, id, r.value.description == mapped.value.description
                ? t("\(code("map")) keeps the value.", "\(code("map")) mantém o valor.")
                : t("\(code("map")) turns \(code(r.value.description)) into \(code(mapped.value.description)).", "\(code("map")) troca \(code(r.value.description)) por \(code(mapped.value.description))."))
            return mapped
        case .seq:
            return run(parser, at: position, parent: parent, announcing: nil)
        case .choice(let options, _):
            let id = open(parser, at: position, parent: parent)
            say(.call, id, t(
                "\(code("choice")) tries its parsers in order from \(position) and keeps the first value.",
                "\(code("choice")) tenta os parsers dela em ordem a partir de \(position) e fica com o primeiro valor."
            ))
            for option in options {
                if let r = run(option, at: position, parent: id) {
                    close(id, r)
                    say(.value, id, t("\(code("choice")) has a value and tries nothing else.", "\(code("choice")) tem um valor e não tenta mais nada."))
                    return r
                }
            }
            close(id, nil)
            say(.null, id, t("No option matched: \(code("choice")) returns \(code("null")) too.", "Nenhuma opção casou: \(code("choice")) também devolve \(code("null"))."))
            return nil
        case .many(let inner):
            let id = open(parser, at: position, parent: parent)
            say(.call, id, t("\(code("many")) repeats its parser from \(position) until it fails.", "\(code("many")) repete o parser dela a partir de \(position) até ele falhar."))
            var values: [Value] = []
            var end = position
            while let r = run(inner, at: end, parent: id) {
                values.append(r.value)
                end = r.end
            }
            let r = Call.Result(value: .list(values), end: end)
            close(id, r)
            say(.value, id, values.isEmpty
                ? t("\(code("many")) turns that \(code("null")) into an empty list: zero repetitions is a success.", "\(code("many")) transforma esse \(code("null")) em lista vazia: zero repetições é sucesso.")
                : t("\(code("many")) turns that \(code("null")) into the end of the list and returns \(code(r.value.description)).", "\(code("many")) transforma esse \(code("null")) em fim da lista e devolve \(code(r.value.description))."))
            return r
        }
    }

    private mutating func run(_ parser: Parser, at position: Int, parent: Int?, announcing rule: Rule?) -> Call.Result? {
        guard case .seq(let parts) = parser else { return run(parser, at: position, parent: parent) }
        let id = open(parser, at: position, parent: parent)
        let who = rule.map { "\(code($0.name(for: language)))" }
        say(.call, id, who.map {
            t("\($0) is called at \(position). Its \(code("map")) calls \(code("seq")), which runs its parsers one after the other.", "\($0) é chamada em \(position). O \(code("map")) dela chama \(code("seq")), que roda os parsers um depois do outro.")
        } ?? t("\(code("seq")) needs all \(parts.count) parsers to match, starting at \(position).", "\(code("seq")) precisa que os \(parts.count) parsers casem, a partir de \(position)."))
        var values: [Value] = []
        var end = position
        for part in parts {
            guard let r = run(part, at: end, parent: id) else {
                // A falha sobe no mesmo passo em que aconteceu: o `seq` não tem o que fazer com ela.
                close(id, nil)
                return nil
            }
            values.append(r.value)
            end = r.end
        }
        let r = Call.Result(value: .list(values), end: end)
        close(id, r)
        say(.value, id, t("Every part matched: \(code("seq")) returns the list \(code(r.value.description)), position \(end).", "Todas as partes casaram: \(code("seq")) devolve a lista \(code(r.value.description)), posição \(end)."))
        return r
    }

    private static func apply(_ fold: Fold, to value: Value) -> Value {
        guard case .list(let parts) = value else { return value }
        switch fold {
        case .middle: return parts[1]
        case .left:
            guard case .list(let rest) = parts[1] else { return value }
            return rest.reduce(parts[0]) { left, pair in
                guard case .list(let p) = pair else { return left }
                return .list([p[0], left, p[1]])
            }
        }
    }

    private mutating func open(_ parser: Parser, at position: Int, parent: Int?) -> Int {
        let (label, rule, isLeaf): (String, Rule?, Bool) = switch parser {
        case .token(let text): ("\"\(text)\"", nil, true)
        case .number: (Rule.number.name(for: language), .number, true)
        case .seq: ("seq", nil, false)
        case .choice(_, let rule): ("choice", rule, false)
        case .many: ("many", nil, false)
        case .lazy: ("lazy", nil, false)
        case .map(_, _, let rule): ("map", rule, false)
        }
        let id = calls.count
        calls.append(Call(
            id: id, parent: parent, depth: parent.map { calls[$0].depth + 1 } ?? 0, label: label, rule: rule,
            position: position, isLeaf: isLeaf, opened: steps.count
        ))
        if let parent { calls[parent].children.append(id) }
        return id
    }

    private mutating func close(_ id: Int, _ result: Call.Result?) {
        calls[id].result = result
        // Uma falha que só sobe fecha no passo da folha que falhou, que já foi escrito.
        calls[id].closed = result == nil && calls[id].label != "choice" ? steps.count - 1 : steps.count
    }

    private mutating func leaf(_ parser: Parser, at position: Int, parent: Int?, returning result: Call.Result?, _ message: String) -> Call.Result? {
        let id = open(parser, at: position, parent: parent)
        say(result == nil ? .null : .value, id, message)
        calls[id].result = result
        calls[id].closed = steps.count - 1
        return result
    }

    private mutating func say(_ kind: Step.Kind, _ call: Int, _ message: String) {
        steps.append(Step(kind: kind, call: call, message: message))
    }

    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }
    private func code(_ text: String) -> String { TraceText.code(text) }
    private func shown(_ position: Int) -> String {
        guard input.indices.contains(position) else { return t("the end", "o fim") }
        return input[position] == " " ? t("a space", "um espaço") : code(input[position])
    }
}
