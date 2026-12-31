import Foundation

/// What holds in both of a course's languages: what was solved, with how much help, and the
/// chapters read. Code is left out, because it is written on top of one language's starter file,
/// with its names.
public struct SharedProgress: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var solved: Bool
        public var hintsShown: Int
        public var sawSolution: Bool
        /// For predictions, the `id` of the chosen option, the same in both languages.
        public var prediction: String?

        public init(solved: Bool = false, hintsShown: Int = 0, sawSolution: Bool = false, prediction: String? = nil) {
            self.solved = solved
            self.hintsShown = hintsShown
            self.sawSolution = sawSolution
            self.prediction = prediction
        }

        func union(_ other: Item) -> Item {
            // With different answers, the one that got it right wins.
            let theirs = other.solved && !solved
            return Item(solved: solved || other.solved,
                        hintsShown: max(hintsShown, other.hintsShown),
                        sawSolution: sawSolution || other.sawSolution,
                        prediction: theirs ? other.prediction ?? prediction : prediction ?? other.prediction)
        }
    }

    public var items: [String: Item]
    public var read: Set<String>

    /// An item where nothing happened is left out, as if there were no entry for it.
    public init(items: [String: Item], read: Set<String>) {
        self.items = items.filter { $0.value != Item() }
        self.read = read
    }

    func union(_ other: SharedProgress) -> SharedProgress {
        SharedProgress(items: items.merging(other.items) { $0.union($1) }, read: read.union(other.read))
    }
}

/// The progress of a course that has one file per language.
public protocol BilingualProgress: Codable {
    /// Whether there is learner code for the item in this language.
    func hasCode(_ id: String) -> Bool
    /// Assigning swaps this whole part: an item that isn't in the new value goes back to unsolved,
    /// and its code stays.
    var shared: SharedProgress { get set }
}

/// A course's progress file in one language, kept up to date with the other's. On open, joins what
/// both have in `SharedProgress`; on save, repeats that part in the other.
@MainActor
public final class BilingualProgressFile<State: BilingualProgress> {
    private let file: ProgressFile<State>

    public init(url: URL, course: CourseID? = nil) {
        file = ProgressFile(url: url, course: course)
        file.didWrite = { [weak self] in self?.share($0) }
    }

    public var url: URL { file.url }

    /// What is saved, or `new` if there is no file in this language yet.
    public func load(orElse new: State) -> State {
        var state = file.load() ?? new
        if let twin { state.shared = state.shared.union(twin.state.shared) }
        return state
    }

    /// The other language's file, if it already exists. Reads from disk, like `hasCodeInOtherLanguage`.
    public var inOtherLanguage: State? { twin?.state }

    /// The learner wrote this item in the other language. Reads the file there: ask once per screen.
    public func hasCodeInOtherLanguage(_ id: String) -> Bool { twin?.state.hasCode(id) ?? false }

    public func save(_ state: State) { file.save(state) }
    public func flush() { file.flush() }
    public func move(to next: URL) { file.move(to: next) }

    private var twin: (url: URL, state: State)? {
        guard let url = ProgressFile<State>.twin(of: file.url), let data = try? Data(contentsOf: url),
              let state = try? JSONDecoder().decode(State.self, from: data) else { return nil }
        return (url, state)
    }

    /// Without a file in the other language there is nothing to update: `load` joins when it is created.
    private func share(_ state: State) {
        guard var twin, twin.state.shared != state.shared else { return }
        twin.state.shared = state.shared
        if let data = try? JSONEncoder().encode(twin.state) {
            try? data.write(to: twin.url, options: .atomic)
        }
    }
}
