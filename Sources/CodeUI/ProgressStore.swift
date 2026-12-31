import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// What is saved for each exercise.
struct ExerciseProgress: Codable, Equatable {
    /// The learner's code; without it, the starter code applies.
    var code: String?
    var solved = false
    var passed = 0
    var total = 0
    var hintsShown = 0
    var sawSolution = false
    /// In prediction exercises, the `id` of the option answered.
    var prediction: String?
    /// What the learner wrote redoing the exercise in review, while it has no result.
    var review: ReviewDraft?

    /// The exercise's concept tells what there is to discover ("the loop variable is new on every
    /// iteration"): it only shows after the learner has answered.
    var showsConcept: Bool { solved || sawSolution || prediction != nil }

    init() {}

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        passed = try c.decodeIfPresent(Int.self, forKey: .passed) ?? 0
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        hintsShown = try c.decodeIfPresent(Int.self, forKey: .hintsShown) ?? 0
        sawSolution = try c.decodeIfPresent(Bool.self, forKey: .sawSolution) ?? false
        prediction = try c.decodeIfPresent(String.self, forKey: .prediction)
        review = try c.decodeIfPresent(ReviewDraft.self, forKey: .review)
    }
}

struct SavedState: Codable {
    var exercises: [String: ExerciseProgress] = [:]
    var lastRoute: String?
    /// The chapters read to the end.
    var chapters: Set<String> = []
    /// The Playground's code; in Shell, also its standard input and arguments.
    var playground: String?
    var playgroundInput: String?
    var playgroundArguments: String?
    /// The whole project of the Rust Playground (several files, stdin, Cargo), stored as it came:
    /// only the Rust Playground can read it.
    var playgroundWorkspace: JSONValue?
    /// The Playground the other language had at the last switch that brought it here, digested: if
    /// it is still like that there, nobody touched it, and on the way back the one there follows
    /// the one here.
    var playgroundCarried: String?
    /// The learner confirmed that what they had written in the Playground gave way to an example:
    /// it counts as their choice, and the other language's code doesn't cover it.
    var playgroundChosen: Bool?
    var hasEnglishNames = true

    init() {}

    /// A field missing from the file gets the default value: progress from an earlier version of
    /// the app remains valid when the state gains new fields.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        chapters = try c.decodeIfPresent(Set<String>.self, forKey: .chapters) ?? []
        playground = try c.decodeIfPresent(String.self, forKey: .playground)
        playgroundInput = try c.decodeIfPresent(String.self, forKey: .playgroundInput)
        playgroundArguments = try c.decodeIfPresent(String.self, forKey: .playgroundArguments)
        playgroundWorkspace = try c.decodeIfPresent(JSONValue.self, forKey: .playgroundWorkspace)
        playgroundCarried = try c.decodeIfPresent(String.self, forKey: .playgroundCarried)
        playgroundChosen = try c.decodeIfPresent(Bool.self, forKey: .playgroundChosen)
        hasEnglishNames = try c.decodeIfPresent(Bool.self, forKey: .hasEnglishNames) ?? false
    }
}

extension SavedState: RenamableProgress {
    mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String) {
        for (id, saved) in exercises {
            exercises[id]?.code = saved.code.map { rename($0, id) }
            if let draft = saved.review { exercises[id]?.review?.code = rename(draft.code, id) }
        }
    }
}

extension SavedState: BilingualProgress {
    func hasCode(_ id: String) -> Bool { exercises[id]?.code != nil }

    var shared: SharedProgress {
        get {
            SharedProgress(items: exercises.mapValues {
                .init(solved: $0.solved, hintsShown: $0.hintsShown, sawSolution: $0.sawSolution, prediction: $0.prediction)
            }, read: chapters)
        }
        set {
            for id in Set(exercises.keys).union(newValue.items.keys) {
                let new = newValue.items[id] ?? .init()
                var entry = exercises[id] ?? ExerciseProgress()
                // Reset in the other language: the test count here starts over too.
                if entry.solved, !new.solved { (entry.passed, entry.total) = (0, 0) }
                entry.solved = new.solved
                entry.hintsShown = new.hintsShown
                entry.sawSolution = new.sawSolution
                entry.prediction = new.prediction
                exercises[id] = entry
            }
            chapters = newValue.read
        }
    }
}

/// Progress in ~/Library/Application Support/LearnThings/<curso>/, one file per language: the
/// learner's code is written over that language's starter file, with its names. What was solved and
/// read counts in both (`SharedProgress`).
@MainActor
@Observable
package final class ProgressStore {
    private(set) var state: SavedState
    @ObservationIgnored private let file: BilingualProgressFile<SavedState>

    init(url: URL, course: CourseID? = nil) {
        file = BilingualProgressFile(url: url, course: course)
        state = file.load(orElse: SavedState())
    }

    nonisolated static func defaultURL(for course: CourseID, language: AppLanguage) -> URL {
        ProgressFile<SavedState>.url(for: course, language: language)
    }

    /// Switches file on a language switch, first writing what was pending in the previous one.
    func switchFile(to next: URL) {
        guard next != file.url else { return }
        file.move(to: next)
        state = file.load(orElse: SavedState())
    }

    func flush() { file.flush() }

    func hasCodeInOtherLanguage(_ id: String) -> Bool { file.hasCodeInOtherLanguage(id) }

    func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    var lastRoute: String? {
        get { state.lastRoute }
        set {
            guard newValue != state.lastRoute else { return }
            state.lastRoute = newValue
            scheduleSave()
        }
    }

    package var playground: String? {
        get { state.playground }
        set {
            guard newValue != state.playground else { return }
            state.playground = newValue
            scheduleSave()
        }
    }

    var playgroundInput: String? {
        get { state.playgroundInput }
        set {
            guard newValue != state.playgroundInput else { return }
            state.playgroundInput = newValue
            scheduleSave()
        }
    }

    var playgroundArguments: String? {
        get { state.playgroundArguments }
        set {
            guard newValue != state.playgroundArguments else { return }
            state.playgroundArguments = newValue
            scheduleSave()
        }
    }

    /// The Rust Playground's project.
    package func setPlaygroundWorkspace(_ workspace: JSONValue?) {
        guard workspace != state.playgroundWorkspace else { return }
        state.playgroundWorkspace = workspace
        scheduleSave()
    }

    package var playgroundWorkspace: JSONValue? { state.playgroundWorkspace }

    package var playgroundCarried: String? {
        get { state.playgroundCarried }
        set {
            guard newValue != state.playgroundCarried else { return }
            state.playgroundCarried = newValue
            scheduleSave()
        }
    }

    package var playgroundChosen: Bool {
        get { state.playgroundChosen ?? false }
        set {
            guard newValue != playgroundChosen else { return }
            state.playgroundChosen = newValue
            scheduleSave()
        }
    }

    func isRead(_ chapter: String) -> Bool { state.chapters.contains(chapter) }

    func markRead(_ chapter: String) {
        guard state.chapters.insert(chapter).inserted else { return }
        scheduleSave()
    }

    func toggleRead(_ chapter: String) {
        if state.chapters.contains(chapter) {
            state.chapters.remove(chapter)
        } else {
            state.chapters.insert(chapter)
        }
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    private func scheduleSave() { file.save(state) }
}
