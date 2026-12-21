import Foundation

/// Um tipo, como foi escrito ou como dá para deduzir. Os casos de baixo só são calculados quando
/// alguém pergunta: a maior parte do arquivo não interessa ao ponto que o aluno digitou.
indirect enum TSType: Sendable {
    case named(String, [TSType])
    case object([TSMember], index: TSType?)
    case function(TSFunction)
    case union([TSType])
    case intersection([TSType])
    case tuple([TSType])
    /// `typeof X`, e também a própria classe usada como valor.
    case typeOf(String)
    case unknown

    /// O valor de uma expressão, entre dois símbolos de um arquivo. O arquivo é um número, e não o
    /// objeto, que guarda estes tipos e se prenderia a si mesmo.
    case value(file: Int, Range<Int>)
    /// O que uma função sem anotação devolve; o índice é o do começo do corpo.
    case returned(file: Int, body: Int)
    /// O que um laço `for…of` entrega.
    case element(TSType)
    case member(TSType, String)
    case item(TSType, Int)
    /// O parâmetro sem anotação de uma função passada a uma chamada: `itens.map(x => …)`.
    case argument(file: Int, arrow: Int, parameter: Int)

    static let string = TSType.named("string", [])
    static let number = TSType.named("number", [])
    static let boolean = TSType.named("boolean", [])
    static func array(_ t: TSType) -> TSType { .named("Array", [t]) }

    /// Troca os parâmetros de tipo pelos argumentos: o `T` de `Array<T>` por `Token`.
    func replacing(_ map: [String: TSType]) -> TSType {
        if map.isEmpty { return self }
        return switch self {
        case .named(let name, let args): args.isEmpty ? map[name] ?? self : .named(name, args.map { $0.replacing(map) })
        case .object(let members, let index): .object(members.map { $0.replacing(map) }, index: index?.replacing(map))
        case .function(let f): .function(f.replacing(map))
        case .union(let parts): .union(parts.map { $0.replacing(map) })
        case .intersection(let parts): .intersection(parts.map { $0.replacing(map) })
        case .tuple(let parts): .tuple(parts.map { $0.replacing(map) })
        case .element(let t): .element(t.replacing(map))
        case .member(let t, let name): .member(t.replacing(map), name)
        case .item(let t, let i): .item(t.replacing(map), i)
        case .typeOf, .unknown, .value, .returned, .argument: self
        }
    }

    /// O tipo escrito numa assinatura; nil quando não cabe ou não se sabe.
    var written: String? {
        func list(_ types: [TSType], _ separator: String) -> String? {
            let parts = types.compactMap(\.written)
            return parts.count == types.count ? parts.joined(separator: separator) : nil
        }
        switch self {
        case .named("Array", let args) where args.count == 1:
            guard let item = args[0].written else { return nil }
            return item.contains(" ") ? "(\(item))[]" : item + "[]"
        case .named(let name, let args): return args.isEmpty ? name : list(args, ", ").map { "\(name)<\($0)>" }
        case .union(let parts): return list(parts, " | ")
        case .tuple(let parts): return list(parts, ", ").map { "[\($0)]" }
        default: return nil
        }
    }
}

struct TSParameter: Sendable {
    let name: String
    let type: TSType?
    let isRest: Bool
}

struct TSFunction: Sendable {
    var typeParameters: [String] = []
    var parameters: [TSParameter]
    var result: TSType

    func replacing(_ map: [String: TSType]) -> TSFunction {
        // O parâmetro da própria função esconde o de fora com o mesmo nome.
        let map = map.filter { !typeParameters.contains($0.key) }
        return TSFunction(
            typeParameters: typeParameters,
            parameters: parameters.map { TSParameter(name: $0.name, type: $0.type?.replacing(map), isRest: $0.isRest) },
            result: result.replacing(map)
        )
    }
}

struct TSMember: Sendable {
    let name: String
    var type: TSType
    var isMethod = false
    var isStatic = false
    var isPrivate = false
    /// Um nome entre aspas (`'margin-top'`), que não se alcança com o ponto.
    var isQuoted = false
    /// A assinatura, como está no código e sem os modificadores.
    var signature: String
    var doc = ""

    func replacing(_ map: [String: TSType]) -> TSMember {
        var copy = self
        copy.type = type.replacing(map)
        // Na assinatura também: `push(...items: Token[])` diz mais que `push(...items: T[])`.
        for (name, type) in map {
            guard let written = type.written ?? (signature.contains(name) ? "any" : nil) else { continue }
            let simple = written.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
            copy.signature = copy.signature
                .replacingOccurrences(of: #"\b\#(name)\b(?=\[)"#, with: NSRegularExpression.escapedTemplate(for: simple ? written : "(\(written))"), options: .regularExpression)
                .replacingOccurrences(of: #"\b\#(name)\b(?!\??:)"#, with: NSRegularExpression.escapedTemplate(for: written), options: .regularExpression)
        }
        return copy
    }
}

/// Uma classe, uma interface ou um `type`.
struct TSDeclaration: Sendable {
    var parameters: [String]
    var parents: [TSType] = []
    var members: [TSMember] = []
    var index: TSType?
    /// O que está à direita de um `type X = …`.
    var alias: TSType?
    var isClass = false
    var signature: String
    var doc = ""
}

/// Um nome que vale num trecho do arquivo: uma variável, um parâmetro, uma função.
struct TSBinding: Sendable {
    let name: String
    let type: TSType
    /// Os símbolos entre os quais o nome existe.
    let scope: Range<Int>
    let declaredAt: Int
    let isFunction: Bool
    let signature: String
    let doc: String
}
