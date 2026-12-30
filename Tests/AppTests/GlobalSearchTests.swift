import Foundation
import LearnCore
import Testing
@testable import LearnThings

/// O ⌘K de verdade, com o índice de todos os cursos.
@MainActor struct GlobalSearchTests {
    private func search() throws -> GlobalSearch {
        GlobalSearch(defaults: try #require(UserDefaults(suiteName: NSTemporaryDirectory() + "busca-\(UUID().uuidString)")))
    }

    private func title(_ search: GlobalSearch, for query: String) async throws -> String? {
        search.query = query
        for _ in 0..<3000 where search.isBuilding || search.isSearching || search.hits.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
        }
        return search.hits.first?.document.title
    }

    /// O item do menu passava o idioma de quando o menu foi desenhado, e a busca ficava uma troca atrás.
    @Test(.timeLimit(.minutes(2))) func theSearchFollowsTheLanguage() async throws {
        let search = try search()
        for language in [AppLanguage.pt, .en, .pt] {
            search.setLanguage(language)
            search.toggle()
            #expect(try await title(search, for: language.t("Overview", "Visão geral")) == language.t("Overview", "Visão geral"))
            search.toggle()
            #expect(!search.isPresented)
            search.query = ""
        }
        // Com o painel aberto, a troca vale na hora.
        search.toggle()
        search.setLanguage(.en)
        #expect(try await title(search, for: "Overview") == "Overview")
        #expect(search.hits.first?.document.kind == .overview)
    }
}
