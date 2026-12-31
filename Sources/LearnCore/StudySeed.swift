import Foundation

/// An item as progress from before the journal left it: solved or not, with how much help, and
/// whether the learner got the answer wrong. Without dates, which progress never kept.
public struct StudySeed: Sendable, Equatable {
    public let id: String
    public var solved: Bool
    public var help: StudyHelp
    public var missed: Int

    public init(id: String, solved: Bool, help: StudyHelp = .none, missed: Int = 0) {
        self.id = id
        self.solved = solved
        self.help = help
        self.missed = missed
    }

    /// A course's items in the two progress files (`progresso.json` and `progress-en.json`), inside
    /// `key` (`exercises`, or `checkpoints` in TCP).
    ///
    /// `sawSolution` only means help where `solutionIsHelp` says so: in most courses it was also
    /// set when the learner opened the solution after getting it right, to compare. There it counts
    /// as hints, so the weak spots don't fill up with items that aren't.
    public static func read(_ course: CourseID, under key: String, solutionIsHelp: (String) -> Bool = { _ in false }) -> [StudySeed] {
        let files = AppLanguage.allCases.map { ProgressFile<JSONValue>.url(for: course, language: $0) }
        return read(files: files, under: key, solutionIsHelp: solutionIsHelp)
    }

    /// The same items in given files: SQL has a single file for both languages.
    public static func read(files: [URL], under key: String, solutionIsHelp: (String) -> Bool = { _ in false }) -> [StudySeed] {
        merging(files.map { file in
            let root = (try? Data(contentsOf: file))
                .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let entries = root[key] as? [String: Any] ?? [:]
            return entries.compactMap { id, value in
                guard let entry = value as? [String: Any] else { return nil }
                let solved = entry["solved"] as? Bool ?? false
                let hints = entry["hintsShown"] as? Int ?? 0
                let sawSolution = entry["sawSolution"] as? Bool ?? false
                // A prediction answered and not solved was answered wrong.
                let missed = entry["prediction"] is String && !solved ? 1 : 0
                let help: StudyHelp = sawSolution ? (solutionIsHelp(id) ? .solution : .hints) : hints > 0 ? .hints : .none
                guard solved || missed > 0 else { return nil }
                return StudySeed(id: id, solved: solved, help: help, missed: missed)
            }
        })
    }

    /// Joins lists of the same course (the two languages, or exercises and questions): an item
    /// solved in any of them is solved, and the most help and the most mistakes count.
    public static func merging(_ lists: [[StudySeed]]) -> [StudySeed] {
        var byID: [String: StudySeed] = [:]
        var order: [String] = []
        for seed in lists.joined() {
            if var known = byID[seed.id] {
                known.solved = known.solved || seed.solved
                known.help = max(known.help, seed.help)
                known.missed = max(known.missed, seed.missed)
                byID[seed.id] = known
            } else {
                byID[seed.id] = seed
                order.append(seed.id)
            }
        }
        return order.map { byID[$0]! }
    }
}
