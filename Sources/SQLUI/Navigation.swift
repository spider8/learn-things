import LearnUI

enum Route: Hashable {
    /// The Overview. The key is still "welcome": it is the one stored in progress and the one for `-route`.
    case overview
    /// A guide chapter (c01…c33).
    case chapter(String)
    /// A playground exercise.
    case exercise(String)
    case editor
    case plan
    case concurrency
    case schema
}

extension Route {
    /// Text form, to save the last screen and to open a screen from the command line (`-route
    /// chapter:c01`).
    var key: String {
        switch self {
        case .overview: "welcome"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        case .editor: "editor"
        case .plan: "plan"
        case .concurrency: "concurrency"
        case .schema: "schema"
        }
    }

    init?(key: String) {
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        switch (parts.first, parts.count) {
        case ("welcome", 1): self = .overview
        case ("editor", 1): self = .editor
        case ("plan", 1): self = .plan
        case ("concurrency", 1): self = .concurrency
        case ("schema", 1): self = .schema
        case ("chapter", 2): self = .chapter(parts[1])
        case ("exercise", 2): self = .exercise(parts[1])
        default: return nil
        }
    }
}

typealias Navigator = RouteNavigator<Route>

extension RouteNavigator<Route> {
    /// Opens the neighboring screen chosen by the arrows and ⌘[ ⌘].
    func open(step key: String) { Route(key: key).map { go($0) } }
}
