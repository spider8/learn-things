/// Por onde o aluno passou no app, com voltar e avançar: as telas dos cursos e as páginas do app
/// na mesma fila, para voltar de um curso à lista que o abriu.
public struct VisitHistory<Place: Hashable & Sendable>: Sendable {
    public private(set) var current: Place
    private var back: [Place] = []
    private var forward: [Place] = []

    public init(start: Place) {
        current = start
    }

    public var previous: Place? { back.last }
    public var next: Place? { forward.last }

    /// A tela mudou. Chegar aonde `goBack` ou `goForward` já apontaram não é uma visita nova.
    public mutating func visit(_ place: Place) {
        guard place != current else { return }
        back.append(current)
        forward.removeAll()
        current = place
    }

    /// O lugar anterior, que passa a ser o atual; quem chama abre a tela.
    public mutating func goBack() -> Place? {
        guard let previous = back.popLast() else { return nil }
        forward.append(current)
        current = previous
        return previous
    }

    public mutating func goForward() -> Place? {
        guard let next = forward.popLast() else { return nil }
        back.append(current)
        current = next
        return next
    }
}
