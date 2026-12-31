import Foundation
import LearnCore
import Testing
@testable import LearnThings

/// The real ⌘K, with the index of all the courses.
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

    /// The menu item passed the language from when the menu was drawn, and search stayed one switch behind.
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
        // With the panel open, the switch applies right away.
        search.toggle()
        search.setLanguage(.en)
        #expect(try await title(search, for: "Overview") == "Overview")
        #expect(search.hits.first?.document.kind == .overview)
    }
}
