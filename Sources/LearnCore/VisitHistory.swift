/// Where the learner has been in the app, with back and forward: course screens and app pages in
/// the same queue, to go from a course back to the list that opened it.
public struct VisitHistory<Place: Hashable & Sendable>: Sendable {
    public private(set) var current: Place
    private var back: [Place] = []
    private var forward: [Place] = []

    public init(start: Place) {
        current = start
    }

    public var previous: Place? { back.last }
    public var next: Place? { forward.last }

    /// The screen changed. Arriving where `goBack` or `goForward` already pointed isn't a new visit.
    public mutating func visit(_ place: Place) {
        guard place != current else { return }
        back.append(current)
        forward.removeAll()
        current = place
    }

    /// The previous place, which becomes the current one; the caller opens the screen.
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
