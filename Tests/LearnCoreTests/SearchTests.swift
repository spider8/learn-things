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
        // A prefix that isn't a course stays in the query.
        #expect(SearchQuery("nota: lock").course == nil)
        #expect(SearchQuery("nota: lock").terms == ["nota", "lock"])
        #expect(SearchQuery("sql:").isEmpty)
        #expect(SearchQuery("   ").isEmpty)
    }

    @Test(arguments: [
        ("banco de dados: wal", CourseID.database), ("Database: wal", .database), ("database:wal", .database),
        ("editor de texto: desfazer", .editor), ("editor: undo", .editor),
        ("Navegador: css", .browser), ("browser: css", .browser),
        ("PROJEÇÃO 3D: câmera", .projection), ("projecao 3d : camera", .projection),
        ("3D Projection: camera", .projection), ("projection: camera", .projection),
        ("3d: camera", .projection), ("DB: wal", .database), ("vi: undo", .editor), ("web: css", .browser), ("rs: vec", .rust),
    ])
    func theCourseFilterTakesTheNameInBothLanguages(_ raw: String, _ course: CourseID) {
        let query = SearchQuery(raw)
        #expect(query.course == course)
        #expect(query.terms.count == 1)
    }

    @Test func symbolsBecomeLiterals() {
        #expect(SearchQuery("2>&1").literals == ["2>&1"])
        #expect(SearchQuery(":=").literals == [":="])
        #expect(!SearchQuery(":=").isEmpty)
        #expect(SearchQuery("&mut self").literals == ["&mut"])
        #expect(SearchQuery("$(date)").literals == ["$(date)"])
        #expect(SearchQuery("shell: grep -v").literals == ["-v"])
        #expect(SearchQuery("a || b").literals == ["||"])
        // Sentence punctuation and linking words don't ask for the literal passage.
        for plain in ["skip locked;", "b-tree", "TCP/IP", "fmt.Println", "(índice)", "o que é?", "a - b", "d'água", "()"] {
            #expect(SearchQuery(plain).literals.isEmpty, "\(plain)")
        }
    }

    @Test func symbolsMatchTheLiteralText() throws {
        let index = SearchIndex([
            (.sql, [doc("Quiz", text: "2 rows and 1 column")]),
            (.shell, [doc("Redirections", text: "cmd > out.txt 2>&1 sends both")]),
            (.go, [doc("Mutexes", text: "a mutex guards"), doc("Variables", text: "x:=1 declares"), doc("The := operator")]),
            (.rust, [doc("Borrowing", text: "take &mut v")]),
        ])
        #expect(titles(index.search(SearchQuery("2>&1"))) == ["Redirections"])
        #expect(titles(index.search(SearchQuery(":="))) == ["The := operator", "Variables"])
        #expect(titles(index.search(SearchQuery("&mut"))) == ["Borrowing"])
        #expect(titles(index.search(SearchQuery("go: :="))) == ["The := operator", "Variables"])
        #expect(index.search(SearchQuery("sql: :=")).isEmpty)
        #expect(index.search(SearchQuery("<=>")).isEmpty)
        let hit = try #require(index.search(SearchQuery("2>&1")).first)
        #expect(hit.marks.map { String(hit.snippet[$0]) } == ["2>&1"])
        let short = try #require(index.search(SearchQuery(":=")).last)
        #expect(short.marks.map { String(short.snippet[$0]) } == [":="])
    }

    /// No document has the passage: better its words than "Nada encontrado".
    @Test func anUnknownLiteralFallsBackToItsWords() throws {
        let index = SearchIndex([(.rust, [doc("Vectors", text: "a vec of numbers")])])
        let hit = try #require(index.search(SearchQuery("vec<>")).first)
        #expect(hit.document.title == "Vectors")
        #expect(hit.terms == ["vec"])
    }

    /// Notes are another index: without the passage in them, its words don't get into the results.
    @Test func mergeDropsWordsWhenTheOtherIndexHasTheLiteral() {
        let notes = SearchIndex([(.shell, [doc("Note", text: "chapters 2 and 1")])])
        let courses = SearchIndex([(.shell, [doc("Redirections", text: "cmd 2>&1")])])
        let query = SearchQuery("2>&1")
        #expect(titles(SearchIndex.merge(notes.search(query), courses.search(query))) == ["Redirections"])
        #expect(titles(SearchIndex.merge(notes.search(query), [])) == ["Note"])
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
        // "lock" matches the start of "locks", but not the middle of "unlocked".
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
        // Prefix only in all the titles: they tie, shortest first, and body text comes after.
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
        // A title is worth more than body text; in a text-to-text tie, the note comes first.
        #expect(titles(merged) == ["Locks", "Transactions", "Indexes"])
        #expect(merged[1].document.kind == .note)
        #expect(SearchIndex.merge(notes.search(query), courses.search(query), limit: 2).count == 2)
        #expect(titles(SearchIndex.merge([], courses.search(query))) == ["Locks", "Indexes"])
    }

    /// Highlighting on the open screen: every occurrence, ignoring accents and case, only at the
    /// start of a word.
    @Test func marksFindEveryWordStartIgnoringCaseAndAccents() {
        let text = "Uma função e FUNCAO; a disfunção não conta. SELECT … select_all"
        let words = SearchIndex.marks(SearchQuery("funcao select").terms, in: text).map { String(text[$0]) }
        #expect(words == ["função", "FUNCAO", "SELECT", "select"])
    }

    /// "o" and "de" don't highlight the whole page.
    @Test func shortWordsOnlyMarkAloneAndWhole() {
        let text = "O operador do laço: o maior `o` ou outro"
        #expect(SearchIndex.marks(SearchQuery("o laço do").terms, in: text).map { String(text[$0]) } == ["laço"])
        #expect(SearchIndex.marks(SearchQuery("o").terms, in: text).map { String(text[$0]) } == ["O", "o", "o"])
        let code = "x := y; x:=1; grep -v"
        #expect(SearchIndex.marks([":=", "-v"], in: code).count == 3)
    }

    /// Someone still typing sees the start of the word in bold in the panel.
    @Test func aShortPrefixStillMarksTheSnippet() throws {
        let index = SearchIndex([(.sql, [doc("Durability", text: "The WAL comes first.")])])
        let hit = try #require(index.search(SearchQuery("wa")).first)
        #expect(hit.marks.map { String(hit.snippet[$0]) } == ["WA"])
    }

    @Test func marksMergeOverlappingTerms() {
        let text = "selection and select"
        let words = SearchIndex.marks(["sel", "select"], in: text).map { String(text[$0]) }
        #expect(words == ["select", "select"])
        #expect(SearchIndex.marks([], in: text).isEmpty)
        #expect(SearchIndex.marks(["xyz"], in: text).isEmpty)
    }

    /// Searching for "receptores por ponteiro" showed the "por" in "porque" highlighted on the page.
    @Test func thePageMarksThePhraseOrWholeShortWords() {
        func marked(_ query: String, _ text: String) -> [String] {
            SearchIndex.marks(SearchQuery(query).terms, in: text).map { String(text[$0]) }
        }
        #expect(marked("receptores por ponteiro", "Receptores por ponteiro mudam o valor, porque por trás há um endereço.") == ["Receptores por ponteiro"])
        #expect(marked("receptores por ponteiro", "Os ponteiros, porque um receptor copia por valor.") == ["ponteiro"])
        // A chapter title: the phrase highlights, and the loose "que", "com" and "por" don't.
        let title = "O que o runtime faz por você"
        #expect(marked(title, "Veja o que o runtime faz por você.") == ["o que o runtime faz por você"])
        #expect(marked(title, "O que é que o coletor, com o runtime, faz por aí?") == ["runtime", "faz"])
        #expect(marked("What the runtime does for you", "What does the scheduler, the part of the runtime for you, do?") == ["runtime"])
        #expect(marked("não com até", "não com até") == ["não com até"])
        #expect(marked("com", "com o que") == ["com"])
        // Alone, the short word still counts as a prefix.
        #expect(marked("sel", "SELECT") == ["SEL"])
    }

    @Test(arguments: [("banco: pagina", CourseID.database), ("projeção: eixo", .projection), ("proj: eixo", .projection),
                      ("nav: css", .browser), ("parser: pilha", .parsers), ("dat: page", .database)])
    func theStartOfACourseNameIsAFilter(_ raw: String, _ course: CourseID) {
        #expect(SearchQuery(raw).course == course)
    }

    @Test func codeAndShortStartsAreNotFilters() {
        for raw in ["s: x", "ed: x", "par::new", "dat:=1", "banca: x", "std::vec"] {
            #expect(SearchQuery(raw).course == nil, "\(raw)")
        }
    }

    /// "pocket network" and "Rust" only found the chapters that talk about them.
    @Test func coursesAndLabsComeBeforeTheChaptersAboutThem() {
        let places = [CoursePlace(route: "welcome", title: "Visão geral"), CoursePlace(route: "playground", title: "Rascunho"),
                      CoursePlace(route: "chapter:x", title: "Capítulo")]
        let english = [CoursePlace(route: "welcome", title: "Overview"), CoursePlace(route: "playground", title: "Playground")]
        let screens = SearchDocument.screens(of: .rust, places: places, otherPlaces: english, language: .pt)
        #expect(screens.map(\.kind) == [.course, .overview, .tool])
        #expect(screens.map(\.target.route) == ["welcome", "welcome", "playground"])
        let index = SearchIndex([
            (.sql, [doc("Rust"), doc("O rascunho do rascunho", text: "rust rust")]),
            (.rust, screens + [doc("Unsafe Rust"), doc("Rascunho")]),
        ])
        #expect(index.search(SearchQuery("rust")).first?.document.kind == .course)
        #expect(index.search(SearchQuery("rascunho")).first?.document.kind == .tool)
        #expect(index.search(SearchQuery("playground")).first?.document.title == "Rascunho")
        for query in ["visão geral", "overview", "rust: visão", "rust: visão geral"] {
            #expect(index.search(SearchQuery(query)).first?.document.title == "Visão geral", "\(query)")
        }
        #expect(index.search(SearchQuery("rust: rascunho")).first?.document.kind == .tool)
    }
}
