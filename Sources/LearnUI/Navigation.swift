import LearnCore
import Observation
import SwiftUI

/// O que as telas de um curso pedem ao app: trocar de curso ou voltar às Boas-vindas.
public struct LibraryActions: Sendable {
    public var language: AppLanguage
    public var open: @MainActor @Sendable (CourseID?) -> Void

    public init(language: AppLanguage, open: @escaping @MainActor @Sendable (CourseID?) -> Void) {
        self.language = language
        self.open = open
    }

    static let inert = LibraryActions(language: .en, open: { _ in })
}

public extension EnvironmentValues {
    @Entry var library = LibraryActions.inert
}

/// Histórico de navegação com voltar e avançar, como no Language Model Builder. Cada curso dá
/// o seu tipo de rota.
@MainActor
@Observable
public final class RouteHistory<Route: Hashable> {
    public private(set) var route: Route
    /// Para onde rolar na tela aberta (uma seção, um título, um exemplo); quem rola limpa.
    public var anchor: String?
    private var back: [Route] = []
    private var forward: [Route] = []
    private let goReplacesAnchor: Bool

    /// Com `goReplacesAnchor`, todo `go` troca a âncora pela que recebe, mesmo nenhuma (SQL).
    /// Sem, `go` sem âncora deixa a pendente como está (Parsers).
    public init(start: Route, goReplacesAnchor: Bool = false) {
        route = start
        self.goReplacesAnchor = goReplacesAnchor
    }

    public var canGoBack: Bool { !back.isEmpty }
    public var canGoForward: Bool { !forward.isEmpty }

    public func go(_ next: Route, anchor: String? = nil) {
        if anchor != nil || goReplacesAnchor { self.anchor = anchor }
        guard next != route else { return }
        back.append(route)
        forward.removeAll()
        route = next
    }

    public func goBack() {
        guard let previous = back.popLast() else { return }
        forward.append(route)
        route = previous
    }

    public func goForward() {
        guard let next = forward.popLast() else { return }
        back.append(route)
        route = next
    }
}
