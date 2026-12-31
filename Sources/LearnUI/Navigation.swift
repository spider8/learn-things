import LearnCore
import Observation
import SwiftUI

/// What a course's screens ask of the app: switch courses, go back to Welcome or to the previous
/// screen, which may belong to another course. The language doesn't come here: it is
/// `\.appLanguage`.
public struct LibraryActions: Sendable {
    /// Back or forward: where it leads, in the app's language, and how to go.
    public struct Step: Sendable {
        public let title: String
        public let go: @MainActor @Sendable () -> Void

        public init(title: String, go: @escaping @MainActor @Sendable () -> Void) {
            self.title = title
            self.go = go
        }
    }

    public var open: @MainActor @Sendable (CourseID?) -> Void
    /// `nil` when there is nowhere to go.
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

/// A course's open screen and where to scroll in it. Each course provides its route type. Back and
/// forward belong to the app (`LibraryActions`), because they cross courses.
@MainActor
@Observable
public final class RouteNavigator<Route: Hashable> {
    public private(set) var route: Route
    /// Where to scroll in the open screen (a section, a heading, an example); whoever scrolls clears it.
    public var anchor: String?
    private let goReplacesAnchor: Bool
    @ObservationIgnored private var follower: ((Route) -> Void)?

    /// With `goReplacesAnchor`, every `go` replaces the anchor with the one it receives, even none
    /// (SQL). Without it, `go` with no anchor leaves the pending one as is (Parsers).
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

    /// Calls `action` with the current route and with each one that opens, before the screen is
    /// drawn. In an `onChange` it would only arrive after the first draw.
    public func follow(_ action: @escaping (Route) -> Void) {
        follower = action
        action(route)
    }
}
