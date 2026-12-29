import LearnCore
import SQLCore
import Testing

/// Quem busca uma construção pelo nome quer a seção que a ensina, e não a que tem as duas palavras soltas.
@Test(arguments: AppLanguage.allCases) func aConstructionIsFoundWhereItIsTaught(_ language: AppLanguage) {
    let index = SearchIndex([(.sql, SQLSearch.documents(language))])
    let sections = index.search(SearchQuery("DISTINCT ON")).filter { $0.document.kind == .section }.map(\.document.target.route)
    #expect(sections.prefix(3).contains("chapter:c04"))
    #expect(sections.prefix(9).contains("chapter:c08"))
}
