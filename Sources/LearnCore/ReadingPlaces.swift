/// Which parts of a chapter have been on screen, in fractions of it (0 to 1).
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

    /// The same parts on a page that now has another height.
    mutating func scale(by factor: Double) {
        let old = seen
        seen = []
        old.forEach { see($0.lowerBound * factor...$0.upperBound * factor) }
    }

    public var fraction: Double { seen.reduce(0) { $0 + $1.upperBound - $1.lowerBound } }
}

/// A line of the page and how far from the visible top it starts; negative when the start is already past.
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

/// Where a chapter's reading stopped, and how much of it has been seen.
public struct ReadingSpot: Equatable, Sendable {
    /// The scroll, in points from the top.
    public var offset = 0.0
    /// On a page that only measures lines as it passes them, the first line in view.
    public var row: String?
    /// On the page that draws everything, the line at the top and where it was: the scroll in
    /// points is a different section after the window or text size changes.
    public var anchor: ReadingAnchor?
    private var coverage = ReadingCoverage()
    private var finished = false
    private var height: Double?

    public init() {}

    /// The same in points, on a page `height` points tall. The page grows right after opening, when
    /// the figures get their width: what was seen on it counts as the points seen, and not the
    /// fraction they were of the still short page, which counted as read a chapter opened and
    /// skipped to the end.
    public mutating func see(_ range: ClosedRange<Double>, height: Double, atEnd: Bool) -> Bool {
        if let old = self.height, old != height { coverage.scale(by: old / height) }
        self.height = height
        return see(range.lowerBound / height...range.upperBound / height, atEnd: atEnd)
    }

    /// The same page with another width or text size: what was already seen is the same part of it.
    public mutating func reflow(height: Double) {
        self.height = height
    }

    /// What is in view now, and whether the end of the chapter is. Returns `true` at the moment the
    /// chapter starts counting as read: the end in view and at least half the text seen, because
    /// reaching the end by a jump isn't reading. Only once: someone who unmarks the chapter doesn't
    /// see it marked again on scrolling.
    public mutating func see(_ range: ClosedRange<Double>, atEnd: Bool) -> Bool {
        coverage.see(range)
        guard atEnd, !finished, coverage.fraction >= 0.5 else { return false }
        finished = true
        return true
    }
}

/// Where the learner stopped in each chapter of a course, while the app is open: going back to a
/// chapter reopens it at that point.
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
