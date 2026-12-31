import Foundation

/// A type, as written or as it can be inferred. The cases below are only computed when someone
/// asks: most of the file doesn't matter to the point the learner typed.
indirect enum TSType: Sendable {
    case named(String, [TSType])
    case object([TSMember], index: TSType?)
    case function(TSFunction)
    case union([TSType])
    case intersection([TSType])
    case tuple([TSType])
    /// `typeof X`, and also the class itself used as a value.
    case typeOf(String)
    case unknown

    /// The value of an expression, between two symbols of a file. The file is a number, and not the
    /// object, which keeps these types and would hold on to itself.
    case value(file: Int, Range<Int>)
    /// What a function without an annotation returns; the index is that of the start of the body.
    case returned(file: Int, body: Int)
    /// What a `for…of` loop hands out.
    case element(TSType)
    case member(TSType, String)
    case item(TSType, Int)
    /// The unannotated parameter of a function passed to a call: `itens.map(x => …)`.
    case argument(file: Int, arrow: Int, parameter: Int)

    static let string = TSType.named("string", [])
    static let number = TSType.named("number", [])
    static let boolean = TSType.named("boolean", [])
    static func array(_ t: TSType) -> TSType { .named("Array", [t]) }

    /// Replaces the type parameters with the arguments: the `T` of `Array<T>` with `Token`.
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

    /// The type written in a signature; nil when it doesn't fit or isn't known.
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
        // The function's own parameter hides the outer one with the same name.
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
    /// A name in quotes (`'margin-top'`), which the dot can't reach.
    var isQuoted = false
    /// The signature, as in the code and without the modifiers.
    var signature: String
    var doc = ""

    func replacing(_ map: [String: TSType]) -> TSMember {
        var copy = self
        copy.type = type.replacing(map)
        // In the signature too: `push(...items: Token[])` says more than `push(...items: T[])`.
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

/// A class, an interface or a `type`.
struct TSDeclaration: Sendable {
    var parameters: [String]
    var parents: [TSType] = []
    var members: [TSMember] = []
    var index: TSType?
    /// What is on the right of a `type X = …`.
    var alias: TSType?
    var isClass = false
    var signature: String
    var doc = ""
}

/// A name that holds in a stretch of the file: a variable, a parameter, a function.
struct TSBinding: Sendable {
    let name: String
    let type: TSType
    /// The symbols between which the name exists.
    let scope: Range<Int>
    let declaredAt: Int
    let isFunction: Bool
    let signature: String
    let doc: String
}
