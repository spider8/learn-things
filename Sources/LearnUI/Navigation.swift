import LearnCore
import Observation
import SwiftUI

/// O que as telas de um curso pedem ao app: trocar de curso, voltar às Boas-vindas ou à tela de
/// antes, que pode ser de outro curso. O idioma não vem aqui: é o `\.appLanguage`.
public struct LibraryActions: Sendable {
    /// Voltar ou avançar: aonde leva, no idioma do app, e como ir.
    public struct Step: Sendable {
        public let title: String
        public let go: @MainActor @Sendable () -> Void

        public init(title: String, go: @escaping @MainActor @Sendable () -> Void) {
            self.title = title
            self.go = go
        }
    }

    public var open: @MainActor @Sendable (CourseID?) -> Void
    /// `nil` quando não há para onde ir.
    public var back: Step?
    public var forward: Step?

    public init(open: @escaping @MainActor @Sendable (CourseID?) -> Void, back: Step? = nil, forward: Step? = nil) {
        self.open = open
        self.back = back
        self.forward = forward
    }

    static let inert = LibraryActions(open: { _ in })
}

public extension EnvironmentValues {
    @Entry var library = LibraryActions.inert
}

/// A tela aberta de um curso e para onde rolar nela. Cada curso dá o seu tipo de rota. O voltar e
/// o avançar são do app (`LibraryActions`), porque atravessam os cursos.
@MainActor
@Observable
public final class RouteNavigator<Route: Hashable> {
    public private(set) var route: Route
    /// Para onde rolar na tela aberta (uma seção, um título, um exemplo); quem rola limpa.
    public var anchor: String?
    private let goReplacesAnchor: Bool
    @ObservationIgnored private var follower: ((Route) -> Void)?

    /// Com `goReplacesAnchor`, todo `go` troca a âncora pela que recebe, mesmo nenhuma (SQL).
    /// Sem, `go` sem âncora deixa a pendente como está (Parsers).
    public init(start: Route, goReplacesAnchor: Bool = false) {
        route = start
        self.goReplacesAnchor = goReplacesAnchor
    }

    public func go(_ next: Route, anchor: String? = nil) {
        if anchor != nil || goReplacesAnchor { self.anchor = anchor }
        guard next != route else { return }
        route = next
        follower?(next)
    }

    /// Chama `action` com a rota de agora e com cada uma que abrir, antes de a tela se desenhar. Num `onChange` ela só
    /// chegaria depois do primeiro desenho.
    public func follow(_ action: @escaping (Route) -> Void) {
        follower = action
        action(route)
    }
}
