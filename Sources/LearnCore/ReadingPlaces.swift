/// Que partes de um capítulo já passaram pela tela, em frações dele (0 a 1).
public struct ReadingCoverage: Equatable, Sendable {
    private var seen: [ClosedRange<Double>] = []

    public init() {}

    public mutating func see(_ range: ClosedRange<Double>) {
        var merged = min(max(range.lowerBound, 0), 1)...min(max(range.upperBound, 0), 1)
        seen.removeAll { old in
            guard old.overlaps(merged) else { return false }
            merged = min(old.lowerBound, merged.lowerBound)...max(old.upperBound, merged.upperBound)
            return true
        }
        seen.append(merged)
    }

    /// As mesmas partes numa página que passou a ter outra altura.
    mutating func scale(by factor: Double) {
        let old = seen
        seen = []
        old.forEach { see($0.lowerBound * factor...$0.upperBound * factor) }
    }

    public var fraction: Double { seen.reduce(0) { $0 + $1.upperBound - $1.lowerBound } }
}

/// Uma linha da página e a que distância do topo visível ela começa; negativa quando o começo já passou.
public struct ReadingAnchor: Equatable, Sendable {
    public let row: String
    public let y: Double
    public let height: Double

    public init(row: String, y: Double, height: Double) {
        self.row = row
        self.y = y
        self.height = height
    }
}

/// Onde a leitura de um capítulo ficou, e quanto dele já foi visto.
public struct ReadingSpot: Equatable, Sendable {
    /// A rolagem, em pontos a partir do topo.
    public var offset = 0.0
    /// Numa página que só mede as linhas quando passa por elas, a primeira linha à vista.
    public var row: String?
    /// Na página que desenha tudo, a linha no alto e onde ela estava: a rolagem em pontos é outra seção depois de
    /// mudar a janela ou o tamanho do texto.
    public var anchor: ReadingAnchor?
    private var coverage = ReadingCoverage()
    private var finished = false
    private var height: Double?

    public init() {}

    /// O mesmo em pontos, numa página de `height` pontos. A página cresce logo depois de abrir, quando
    /// as figuras ganham largura: o que se viu nela vale os pontos vistos, e não a fração que eles eram
    /// da página ainda baixa, que contava como lido um capítulo aberto e pulado até o fim.
    public mutating func see(_ range: ClosedRange<Double>, height: Double, atEnd: Bool) -> Bool {
        if let old = self.height, old != height { coverage.scale(by: old / height) }
        self.height = height
        return see(range.lowerBound / height...range.upperBound / height, atEnd: atEnd)
    }

    /// A mesma página com outra largura ou outro tamanho de texto: o que já foi visto é a mesma parte dela.
    public mutating func reflow(height: Double) {
        self.height = height
    }

    /// O que está à vista agora, e se o fim do capítulo está. Devolve `true` na hora em que o
    /// capítulo passa a contar como lido: o fim à vista e pelo menos metade do texto vista, porque
    /// chegar ao fim por um salto não é ler. Uma vez só: quem desmarca o capítulo não o vê marcado
    /// de novo ao rolar.
    public mutating func see(_ range: ClosedRange<Double>, atEnd: Bool) -> Bool {
        coverage.see(range)
        guard atEnd, !finished, coverage.fraction >= 0.5 else { return false }
        finished = true
        return true
    }
}

/// Onde o aluno parou em cada capítulo de um curso, enquanto o app está aberto: voltar a um
/// capítulo o reabre nesse ponto.
@MainActor
public final class ReadingPlaces {
    private var spots: [String: ReadingSpot] = [:]

    public init() {}

    public subscript(key: String) -> ReadingSpot {
        get { spots[key] ?? ReadingSpot() }
        set { spots[key] = newValue }
    }

    func forget() { spots = [:] }
}
