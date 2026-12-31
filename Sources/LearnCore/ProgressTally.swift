import Foundation

/// An exercise or a checkpoint as the app's Welcome screen shows it: the id and the title.
public struct CourseItem: Decodable, Sendable, Equatable {
    public let id: String
    public let title: String

    public init(id: String, title: String) {
        self.id = id
        self.title = title
    }
}

/// A course's progress counted without opening the course: how many items it has, how many the
/// learner solved and the first one still unsolved. The Welcome screen counts all the courses at
/// once, off the main thread, so nothing here loads more than the ids.
public struct ProgressTally: Sendable, Equatable {
    public let done: Int
    public let total: Int
    /// The id of the first unsolved item, in course order.
    public let next: String?
    /// Whether the learner has already done something in the course, even without solving anything:
    /// tried an item or left it on a screen other than the Overview (a chapter read, an exercise
    /// open).
    public let started: Bool

    /// The Overview's key in every course's routes, the one progress saves.
    static let overviewRoute = "welcome"

    public init(items: [String], solved: Set<String>, touched: Bool = false) {
        total = items.count
        done = items.count { solved.contains($0) }
        next = items.first { !solved.contains($0) }
        started = done > 0 || touched
    }

    /// Reads a course's progress, in the given file and in the other language's, because what was
    /// solved counts in both (`SharedProgress`): the ids marked `"solved": true` inside `key`
    /// (`exercises`, or `checkpoints` in TCP), whether there is any entry there and the
    /// `lastRoute`, the screen the course reopens on. A file that is missing or doesn't decode
    /// counts as no progress and stays where it is: `ProgressFile` is the one that sets it aside,
    /// when the course opens.
    public init(items: [String], progressFile url: URL, under key: String) {
        var solved: Set<String> = []
        var touched = false
        for file in [url, ProgressFile<JSONValue>.twin(of: url)].compactMap(\.self) {
            let root = (try? Data(contentsOf: file))
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let entries = root[key] as? [String: Any] ?? [:]
            solved.formUnion(entries.compactMap { id, entry in
                (entry as? [String: Any])?["solved"] as? Bool == true ? id : nil
            })
            let lastRoute = root["lastRoute"] as? String
            touched = touched || !entries.isEmpty || lastRoute.map { $0 != Self.overviewRoute } ?? false
        }
        self.init(items: items, solved: solved, touched: touched)
    }
}
