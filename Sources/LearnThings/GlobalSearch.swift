import Foundation
import LearnCore
import Observation

/// Global search (⌘K): the index of the courses in one language, what is typed, the results and the
/// recent searches. The index is built off the main thread the first time the panel opens in each
/// language, and is kept until the app quits; each search also runs off it, and the next keystroke
/// cancels the previous one. Notes, few and changing all the time, stay out of the index: on each
/// keystroke they are searched apart and mixed into the results by the same score.
@MainActor
@Observable
final class GlobalSearch {
    private(set) var isPresented = false
    var query = "" {
        didSet { if query != oldValue { run() } }
    }
    private(set) var hits: [SearchHit] = []
    /// The row chosen with ↑ and ↓: a result or, with the field empty, a recent search.
    var selection = 0
    private(set) var recents: [String]
    /// The language's index is still being built.
    private(set) var isBuilding = false
    /// The search for what is typed hasn't answered yet: `hits` is the one from the previous keystroke.
    private(set) var isSearching = false

    @ObservationIgnored private var language: AppLanguage = .en
    @ObservationIgnored private var indexes: [AppLanguage: SearchIndex] = [:]
    @ObservationIgnored private var builder: Task<Void, Never>?
    @ObservationIgnored private var searching: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults
    /// The text of the notes, as search documents.
    @ObservationIgnored var notes: () -> [(CourseID, [SearchDocument])] = { [] }

    static let recentsKey = "recentSearches"
    static let recentLimit = 5

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        recents = defaults.stringArray(forKey: Self.recentsKey) ?? []
    }

    /// The rows ↑ and ↓ move through.
    var rowCount: Int { query.trimmingCharacters(in: .whitespaces).isEmpty ? recents.count : hits.count }

    /// The language comes only from `setLanguage`. The caller doesn't say it: the menu item kept
    /// the one from when the menu was drawn, and after a switch ⌘K searched in the previous
    /// language.
    func present() {
        isPresented = true
        selection = 0
        prepareIndex()
        run()
    }

    func dismiss() {
        isPresented = false
        searching?.cancel()
    }

    func toggle() {
        isPresented ? dismiss() : present()
    }

    /// The app language changed: the open panel now searches the other index.
    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
        hits = []
        if isPresented {
            prepareIndex()
            run()
        }
    }

    func move(_ delta: Int) {
        guard rowCount > 0 else { return }
        selection = min(max(selection + delta, 0), rowCount - 1)
    }

    /// Keeps the search that led to an opened result, newest first.
    func remember(_ query: String) {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        recents = Array(([query] + recents.filter { $0 != query }).prefix(Self.recentLimit))
        defaults.set(recents, forKey: Self.recentsKey)
    }

    private func prepareIndex() {
        guard indexes[language] == nil, builder == nil else { return }
        isBuilding = true
        let language = language
        builder = Task {
            let index = await Self.build(language)
            indexes[language] = index
            builder = nil
            isBuilding = indexes[self.language] == nil
            if language == self.language { run() } else { prepareIndex() }
        }
    }

    private func run() {
        searching?.cancel()
        let parsed = SearchQuery(query)
        guard !parsed.isEmpty else {
            hits = []
            selection = 0
            isSearching = false
            return
        }
        let noted = SearchIndex(notes()).search(parsed)
        guard let index = indexes[language] else {
            hits = noted
            selection = 0
            isSearching = false
            return
        }
        let language = language
        isSearching = true
        searching = Task {
            let found = await Self.search(index, parsed)
            guard !Task.isCancelled, language == self.language else { return }
            hits = SearchIndex.merge(noted, found)
            selection = 0
            isSearching = false
        }
    }

    @concurrent
    nonisolated private static func search(_ index: SearchIndex, _ query: SearchQuery) async -> [SearchHit] {
        index.search(query)
    }

    @concurrent
    nonisolated private static func build(_ language: AppLanguage) async -> SearchIndex {
        let documents = await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask {
                    let screens = SearchDocument.screens(of: entry.id, places: entry.places(language),
                                                         otherPlaces: entry.places(language == .en ? .pt : .en), language: language)
                    return (entry.id, screens + entry.search(language))
                }
            }
            return await group.reduce(into: [CourseID: [SearchDocument]]()) { $0[$1.0] = $1.1 }
        }
        return SearchIndex(Courses.ids.map { ($0, documents[$0] ?? []) })
    }
}
