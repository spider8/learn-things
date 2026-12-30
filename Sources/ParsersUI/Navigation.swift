import LearnUI
import SwiftUI

enum Route: Hashable {
    /// A Visão geral. A chave continua "welcome": é a gravada no progresso e a do `-route`.
    case overview
    case chapter(String)
    case exercise(String)
    case grammar
    case bench
    case library
}

extension Route {
    /// Forma em texto, para salvar a última tela e abrir uma tela pela linha de comando
    /// (`--route exercise:hora`).
    var key: String {
        switch self {
        case .overview: "welcome"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        case .grammar: "grammar"
        case .bench: "bench"
        case .library: "library"
        }
    }

    init?(key: String) {
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        switch (parts.first, parts.count) {
        case ("welcome", 1): self = .overview
        case ("grammar", 1): self = .grammar
        case ("bench", 1): self = .bench
        case ("library", 1): self = .library
        case ("chapter", 2): self = .chapter(parts[1])
        case ("exercise", 2): self = .exercise(parts[1])
        default: return nil
        }
    }
}

struct NavItem: Identifiable, Hashable {
    let route: Route
    let title: String
    let symbol: String
    var id: Route { route }
}

struct NavSection: Identifiable {
    let title: String
    let color: Color
    let items: [NavItem]
    /// A primeira tela, que não muda com o idioma: pelo título, trocar de idioma refazia a lista toda, e a `NSOutlineView` caía.
    var id: Route? { items.first?.route }
}

typealias Navigator = RouteNavigator<Route>

extension RouteNavigator<Route> {
    /// Abre a tela vizinha que as setas e o ⌘[ ⌘] escolheram.
    func open(step key: String) { Route(key: key).map { go($0) } }
}
