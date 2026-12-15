import Foundation
import Testing
@testable import LearnCore

struct SearchTests {
    private func doc(_ title: String, place: String? = nil, text: String = "", route: String = "chapter:x") -> SearchDocument {
        SearchDocument(kind: .section, title: title, place: place, text: text, target: SearchTarget(route: route, anchor: title))
    }

    private func titles(_ hits: [SearchHit]) -> [String] { hits.map(\.document.title) }

    @Test func queryFoldsAndSplitsAndReadsTheCourse() {
        #expect(SearchQuery("  Função  ÚTIL ").terms == ["funcao", "util"])
        #expect(SearchQuery("SKIP LOCKED;").terms == ["skip", "locked"])
        let sql = SearchQuery("sql: skip locked")
        #expect(sql.course == .sql)
        #expect(sql.terms == ["skip", "locked"])
        #expect(SearchQuery("Rust:ownership").course == .rust)
        #expect(SearchQuery("Rust:ownership").terms == ["ownership"])
        // Um prefixo que não é curso fica na busca.
        #expect(SearchQuery("nota: lock").course == nil)
        #expect(SearchQuery("nota: lock").terms == ["nota", "lock"])
        #expect(SearchQuery("sql:").isEmpty)
        #expect(SearchQuery("   ").isEmpty)
    }

    @Test func ignoresCaseAndAccents() {
        let index = SearchIndex([(.rust, [doc("Funções e closures"), doc("Coleções")])])
        #expect(titles(index.search(SearchQuery("funcoes"))) == ["Funções e closures"])
        #expect(titles(index.search(SearchQuery("COLEÇÕES"))) == ["Coleções"])
    }

    @Test func everyWordMustStartAWord() {
        let index = SearchIndex([(.sql, [
            doc("Locks", text: "row locks and table locks"),
            doc("Unlocked", text: "nothing here"),
            doc("Transactions", text: "a transação começa"),
        ])])
        // "lock" casa com o começo de "locks", mas não com o meio de "unlocked".
        #expect(titles(index.search(SearchQuery("lock"))) == ["Locks"])
        #expect(titles(index.search(SearchQuery("transa"))) == ["Transactions"])
        // Todas as palavras precisam aparecer.
        #expect(titles(index.search(SearchQuery("row table"))) == ["Locks"])
        #expect(index.search(SearchQuery("row nothing")).isEmpty)
    }

    @Test func titleBeatsPlaceBeatsText() {
        let index = SearchIndex([(.sql, [
            doc("Body", place: "Chapter", text: "about indexes"),
            doc("Other", place: "Indexes", text: ""),
            doc("Indexes", place: "Chapter", text: ""),
        ])])
        #expect(titles(index.search(SearchQuery("index"))) == ["Indexes", "Other", "Body"])
    }

    @Test func wholeWordsAndThePhraseRankHigher() {
        let index = SearchIndex([(.sql, [
            doc("Lockers", text: ""),
            doc("Locks", text: ""),
            doc("Pitfalls", text: "skip the queue; rows locked by others"),
            doc("Summary", text: "use skip locked for job queues"),
            doc("NOWAIT, SKIP LOCKED and job queues", text: ""),
        ])])
        #expect(titles(index.search(SearchQuery("locks"))) == ["Locks"])
        // Só prefixo em todos os títulos: empatam, o mais curto primeiro, e o texto vem depois.
        #expect(titles(index.search(SearchQuery("lock"))) == ["Locks", "Lockers", "NOWAIT, SKIP LOCKED and job queues", "Summary", "Pitfalls"])
        #expect(titles(index.search(SearchQuery("skip locked"))) == ["NOWAIT, SKIP LOCKED and job queues", "Summary", "Pitfalls"])
    }

    @Test func tiesPreferTheShorterTitle() {
        let index = SearchIndex([(.go, [doc("Maps and goroutines"), doc("Goroutines")])])
        #expect(titles(index.search(SearchQuery("goroutine"))) == ["Goroutines", "Maps and goroutines"])
    }

    @Test func tiesKeepTheCourseOrder() {
        let index = SearchIndex([(.tcp, [doc("Queue")]), (.sql, [doc("Queue"), doc("Queue", route: "chapter:y")])])
        let hits = index.search(SearchQuery("queue"))
        #expect(hits.map(\.course) == [.tcp, .sql, .sql])
        #expect(hits.map(\.document.target.route) == ["chapter:x", "chapter:x", "chapter:y"])
    }

    @Test func filtersByCourseAndLimits() {
        let many = (0..<80).map { doc("Item \($0)", text: "queue") }
        let index = SearchIndex([(.tcp, many), (.sql, [doc("Queue")])])
        #expect(index.search(SearchQuery("queue")).count == SearchIndex.limit)
        #expect(index.search(SearchQuery("sql: queue")).map(\.course) == [.sql])
        #expect(index.search(SearchQuery("go: queue")).isEmpty)
    }

    @Test func snippetSurroundsTheFirstHitAndMarksTheWords() throws {
        let filler = String(repeating: "word ", count: 30)
        let text = filler + "A transação usa\n  SKIP LOCKED para filas. " + filler
        let index = SearchIndex([(.sql, [doc("Filas", text: text)])])
        let hit = try #require(index.search(SearchQuery("transacao skip")).first)
        #expect(hit.snippet.hasPrefix("…"))
        #expect(hit.snippet.hasSuffix("…"))
        #expect(hit.snippet.contains("A transação usa SKIP LOCKED para filas."))
        #expect(hit.marks.map { String(hit.snippet[$0]) } == ["transação", "SKIP"])
        #expect(hit.snippet.count < 200)
    }

    @Test func snippetIsEmptyWhenOnlyTheTitleMatches() throws {
        let index = SearchIndex([(.go, [doc("Goroutines", text: "lightweight threads")])])
        let hit = try #require(index.search(SearchQuery("goroutines")).first)
        #expect(hit.snippet.isEmpty)
        #expect(hit.marks.isEmpty)
    }

    @Test func shortTextIsNotCut() throws {
        let index = SearchIndex([(.go, [doc("Channels", text: "Use a channel to send values.")])])
        let hit = try #require(index.search(SearchQuery("channel")).first)
        #expect(hit.snippet == "Use a channel to send values.")
    }

    @Test func notesMixWithTheCoursesByScore() {
        let courses = SearchIndex([(.sql, [doc("Locks"), doc("Indexes", text: "locks on pages")])])
        let notes = SearchIndex([(.sql, [SearchDocument(kind: .note, title: "Transactions", text: "Reread locks",
                                                        target: SearchTarget(route: "chapter:c18"))])])
        let query = SearchQuery("locks")
        let merged = SearchIndex.merge(notes.search(query), courses.search(query))
        // O título vale mais que o texto; no empate de texto com texto, a anotação vem antes.
        #expect(titles(merged) == ["Locks", "Transactions", "Indexes"])
        #expect(merged[1].document.kind == .note)
        #expect(SearchIndex.merge(notes.search(query), courses.search(query), limit: 2).count == 2)
        #expect(titles(SearchIndex.merge([], courses.search(query))) == ["Locks", "Indexes"])
    }

    /// O grifo na tela aberta: cada ocorrência, sem acento nem maiúscula, só no começo da palavra.
    @Test func marksFindEveryWordStartIgnoringCaseAndAccents() {
        let text = "Uma função e FUNCAO; a disfunção não conta. SELECT … select_all"
        let words = SearchIndex.marks(SearchQuery("funcao select").terms, in: text).map { String(text[$0]) }
        #expect(words == ["função", "FUNCAO", "SELECT", "select"])
    }

    @Test func marksMergeOverlappingTerms() {
        let text = "selection and select"
        let words = SearchIndex.marks(["sel", "select"], in: text).map { String(text[$0]) }
        #expect(words == ["select", "select"])
        #expect(SearchIndex.marks([], in: text).isEmpty)
        #expect(SearchIndex.marks(["xyz"], in: text).isEmpty)
    }
}
