import LearnCore
import SQLCore
import Testing

/// Someone who searches for a construct by name wants the section that teaches it, not the one that
/// has the two words apart.
@Test(arguments: AppLanguage.allCases) func aConstructionIsFoundWhereItIsTaught(_ language: AppLanguage) {
    let index = SearchIndex([(.sql, SQLSearch.documents(language))])
    let sections = index.search(SearchQuery("DISTINCT ON")).filter { $0.document.kind == .section }.map(\.document.target.route)
    #expect(sections.prefix(3).contains("chapter:c04"))
    #expect(sections.prefix(9).contains("chapter:c08"))
}
