import Foundation
import LearnCore

/// O que fica gravado de um checkpoint.
public struct CheckpointProgress: Codable, Equatable, Sendable {
    /// O código do aluno; sem ele, vale o código inicial.
    public var code: String?
    public var solved = false
    public var passed = 0
    public var total = 0
    public var hintsShown = 0
    public var sawSolution = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        passed = try c.decodeIfPresent(Int.self, forKey: .passed) ?? 0
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        hintsShown = try c.decodeIfPresent(Int.self, forKey: .hintsShown) ?? 0
        sawSolution = try c.decodeIfPresent(Bool.self, forKey: .sawSolution) ?? false
    }
}

/// O arquivo de progresso de um curso de peças: os checkpoints, as leituras lidas até o fim e a
/// última tela. O que o curso guarda de seu (a rede com as peças do aluno, os desafios vencidos)
/// fica em `extras`, com as chaves dele no mesmo nível das outras: o arquivo é o mesmo de antes
/// de a mecânica sair do TCP, e uma chave que o app não conhece volta intacta na gravação.
public struct PieceState: Codable, Equatable, Sendable {
    public var checkpoints: [String: CheckpointProgress] = [:]
    public var lastRoute: String?
    public var readings: Set<String> = []
    public var extras: [String: JSONValue]

    public init(extras: [String: JSONValue] = [:]) {
        self.extras = extras
    }

    private enum Key: String, CodingKey, CaseIterable {
        case checkpoints, lastRoute, readings
    }

    private struct ExtraKey: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    /// O que falta no arquivo fica com o valor inicial: o progresso de versões antigas continua valendo.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        checkpoints = try c.decodeIfPresent([String: CheckpointProgress].self, forKey: .checkpoints) ?? [:]
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        readings = try c.decodeIfPresent(Set<String>.self, forKey: .readings) ?? []
        let all = try decoder.container(keyedBy: ExtraKey.self)
        let known = Set(Key.allCases.map(\.rawValue))
        extras = try all.allKeys.filter { !known.contains($0.stringValue) }.reduce(into: [:]) { extras, key in
            extras[key.stringValue] = try all.decode(JSONValue.self, forKey: key)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(checkpoints, forKey: .checkpoints)
        try c.encodeIfPresent(lastRoute, forKey: .lastRoute)
        // Em ordem: um Set sai numa ordem diferente a cada execução, e o arquivo mudaria à toa.
        try c.encode(readings.sorted(), forKey: .readings)
        var all = encoder.container(keyedBy: ExtraKey.self)
        for (key, value) in extras { try all.encode(value, forKey: ExtraKey(stringValue: key)) }
    }
}
