import Foundation
import LearnCore
import Observation

/// A busca global (⌘K): o índice dos cursos num idioma, o que está digitado, os resultados e
/// as últimas buscas. O índice é montado fora da thread principal na primeira vez que o painel
/// abre em cada idioma, e fica guardado até o app sair; cada busca também roda fora dela, e a
/// tecla seguinte cancela a anterior. As anotações, poucas e mudando a toda hora, ficam fora do
/// índice: a cada tecla são buscadas à parte e misturadas aos resultados pela mesma pontuação.
@MainActor
@Observable
final class GlobalSearch {
    private(set) var isPresented = false
    var query = "" {
        didSet { if query != oldValue { run() } }
    }
    private(set) var hits: [SearchHit] = []
    /// A linha escolhida com ↑ e ↓: um resultado ou, com o campo vazio, uma busca recente.
    var selection = 0
    private(set) var recents: [String]
    /// O índice do idioma ainda está sendo montado.
    private(set) var isBuilding = false
    /// A busca do que está digitado ainda não respondeu: `hits` é o da tecla de antes.
    private(set) var isSearching = false

    @ObservationIgnored private var language: AppLanguage = .en
    @ObservationIgnored private var indexes: [AppLanguage: SearchIndex] = [:]
    @ObservationIgnored private var builder: Task<Void, Never>?
    @ObservationIgnored private var searching: Task<Void, Never>?
    @ObservationIgnored private let defaults: UserDefaults
    /// O texto das anotações, como documentos de busca.
    @ObservationIgnored var notes: () -> [(CourseID, [SearchDocument])] = { [] }

    static let recentsKey = "recentSearches"
    static let recentLimit = 5

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        recents = defaults.stringArray(forKey: Self.recentsKey) ?? []
    }

    /// As linhas que ↑ e ↓ percorrem.
    var rowCount: Int { query.trimmingCharacters(in: .whitespaces).isEmpty ? recents.count : hits.count }

    /// O idioma vem só de `setLanguage`. Quem chama não o diz: o item do menu guardava o de quando o menu foi
    /// desenhado, e depois de uma troca o ⌘K buscava no idioma anterior.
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

    /// O idioma do app mudou: o painel aberto passa a buscar no outro índice.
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

    /// Guarda a busca que levou a um resultado aberto, a mais nova primeiro.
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
