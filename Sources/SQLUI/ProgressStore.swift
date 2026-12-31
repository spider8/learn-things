import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// What is saved for each playground and guide exercise.
struct ExerciseProgress: Codable, Equatable {
    var code: String?
    var solved = false
    var passed = 0
    var total = 0
    var hintsShown = 0
    var sawSolution = false
    /// The draft of the pending review.
    var review: ReviewDraft?

    init() {}

    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        passed = try c.decodeIfPresent(Int.self, forKey: .passed) ?? 0
        total = try c.decodeIfPresent(Int.self, forKey: .total) ?? 0
        hintsShown = try c.decodeIfPresent(Int.self, forKey: .hintsShown) ?? 0
        sawSolution = try c.decodeIfPresent(Bool.self, forKey: .sawSolution) ?? false
        review = try c.decodeIfPresent(ReviewDraft.self, forKey: .review)
    }
}

struct SavedState: Codable {
    /// Playground and guide exercises; the ids don't collide (cNN-eN belong to the guide).
    var exercises: [String: ExerciseProgress] = [:]
    /// Edited code of guide examples; with no entry, the original applies.
    var examples: [String: String] = [:]
    /// The option chosen in each quiz.
    var quizzes: [String: String] = [:]
    var visitedChapters: Set<String> = []
    var lastRoute: String?
    /// Last opened screens, the most recent first.
    var recent: [Visit] = []
    /// Text of the query editor and of the plan screen.
    var editor: String?
    var planQuery: String?
    var hasEnglishNames = true

    struct Visit: Codable, Equatable {
        let route: String
        let at: Date
    }

    init() {}

    /// A field missing from the file keeps its default value: progress saved by an earlier version
    /// of the app is still valid when the state gains new fields.
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exercises = try c.decodeIfPresent([String: ExerciseProgress].self, forKey: .exercises) ?? [:]
        examples = try c.decodeIfPresent([String: String].self, forKey: .examples) ?? [:]
        quizzes = try c.decodeIfPresent([String: String].self, forKey: .quizzes) ?? [:]
        visitedChapters = try c.decodeIfPresent(Set<String>.self, forKey: .visitedChapters) ?? []
        lastRoute = try c.decodeIfPresent(String.self, forKey: .lastRoute)
        recent = try c.decodeIfPresent([Visit].self, forKey: .recent) ?? []
        editor = try c.decodeIfPresent(String.self, forKey: .editor)
        planQuery = try c.decodeIfPresent(String.self, forKey: .planQuery)
        hasEnglishNames = try c.decodeIfPresent(Bool.self, forKey: .hasEnglishNames) ?? false
    }
}

extension SavedState: RenamableProgress {
    mutating func renameCode(_ rename: (_ code: String, _ item: String) -> String) {
        for (id, saved) in exercises {
            exercises[id]?.code = saved.code.map { rename($0, id) }
            if let draft = saved.review { exercises[id]?.review?.code = rename(draft.code, id) }
        }
        for (id, code) in examples { examples[id] = rename(code, id) }
        editor = editor.map { rename($0, "") }
        planQuery = planQuery.map { rename($0, "") }
    }
}

/// Progress in ~/Library/Application Support/LearnThings/sql/progresso.json, beside the database. A
/// single file, for both languages.
@MainActor
@Observable
final class ProgressStore {
    private(set) var state: SavedState
    @ObservationIgnored private let file: ProgressFile<SavedState>

    init(url: URL = ProgressStore.defaultURL) {
        file = ProgressFile(url: url, course: .sql)
        state = file.load() ?? SavedState()
    }

    nonisolated static var defaultURL: URL {
        LearnResources.supportDirectory(for: .sql).appendingPathComponent("progresso.json")
    }

    func progress(_ id: String) -> ExerciseProgress { state.exercises[id] ?? ExerciseProgress() }

    func update(_ id: String, _ change: (inout ExerciseProgress) -> Void) {
        var p = progress(id)
        change(&p)
        guard p != state.exercises[id] else { return }
        state.exercises[id] = p
        scheduleSave()
    }

    func exampleCode(_ id: String) -> String? { state.examples[id] }

    /// Stores an example's code; the original passed in applies again when the text equals it.
    func setExampleCode(_ id: String, _ code: String, original: String) {
        let value: String? = code == original ? nil : code
        guard state.examples[id] != value else { return }
        state.examples[id] = value
        scheduleSave()
    }

    func quizAnswer(_ id: String) -> String? { state.quizzes[id] }

    func answerQuiz(_ id: String, _ key: String) {
        state.quizzes[id] = key
        scheduleSave()
    }

    var editor: String? {
        get { state.editor }
        set { state.editor = newValue; scheduleSave() }
    }

    var planQuery: String? {
        get { state.planQuery }
        set { state.planQuery = newValue; scheduleSave() }
    }

    /// Stores the open screen to reopen the course on it and for the Overview's recents list.
    func visit(_ route: Route, at date: Date = .now) {
        state.lastRoute = route.key
        if route != .overview {
            state.recent.removeAll { $0.route == route.key }
            state.recent.insert(SavedState.Visit(route: route.key, at: date), at: 0)
            if state.recent.count > 6 { state.recent.removeLast(state.recent.count - 6) }
        }
        scheduleSave()
    }

    /// The sidebar ✓: mark or unmark a chapter as read by hand.
    func setRead(_ chapter: String, _ read: Bool) {
        guard state.visitedChapters.contains(chapter) != read else { return }
        if read { state.visitedChapters.insert(chapter) } else { state.visitedChapters.remove(chapter) }
        scheduleSave()
    }

    func resetAll() {
        state = SavedState()
        scheduleSave()
    }

    func flush() { file.flush() }

    private func scheduleSave() { file.save(state) }
}
