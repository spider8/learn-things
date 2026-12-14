import Foundation

/// O texto fixo das demos do guia que não sai do motor: as classes de gramática, o filtro
/// "minha situação" do comparativo e os dois diagramas do capítulo de produção. Fica em
/// `demos.json`, mantido à mão nos dois idiomas com os mesmos ids.
public struct DemoContent: Decodable, Sendable {
    public let grammarClasses: GrammarClasses
    public let techniquePicks: TechniquePicks
    public let errorRecovery: [ErrorRecoveryStrategy]
    public let incrementalEdit: IncrementalEdit

    public static func load(from resources: URL) throws -> DemoContent {
        let data = try Data(contentsOf: resources.appendingPathComponent("demos.json"))
        return try JSONDecoder().decode(DemoContent.self, from: data)
    }
}

/// O mapa das classes de gramática: o que define cada uma e uma gramática que só cabe a
/// partir dela. A região de cada classe no desenho fica na view, pelo `id`.
public struct GrammarClasses: Decodable, Sendable {
    public struct Class: Decodable, Sendable, Identifiable {
        public let id: String
        public let title: String
        public let text: String
        public let grammar: String
    }

    /// What VoiceOver reads for the map.
    public let label: String
    /// Da região de fora para a de dentro, e a faixa de LL(1) por último, como no SVG.
    public let classes: [Class]
}
