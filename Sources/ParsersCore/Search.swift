import Foundation
import LearnCore

/// O que a busca global procura no Parsers: cada trecho de capítulo entre dois títulos, que abre
/// o capítulo rolado até o título; cada termo do glossário; cada exercício; e cada seção da
/// Biblioteca do Scanner. Soluções, dicas e testes ficam fora.
public enum ParsersSearch {
    public static func documents(_ language: AppLanguage) -> [SearchDocument] {
        let dir = ResourceLocator.directory(for: language)
        var documents: [SearchDocument] = []
        if let guide = try? Guide.load(from: dir) {
            documents += guide.chapters.flatMap(chapter)
        }
        if let book = try? ExerciseBook.load(from: dir) {
            documents += book.exercises.map {
                SearchDocument(kind: .exercise, title: $0.title, place: language.t("Exercises", "Exercícios"),
                               text: RichText.plain($0.summary), target: SearchTarget(route: "exercise:" + $0.id))
            }
        }
        if let library = try? ScannerLibrary.load(from: dir) {
            documents += self.library(library, language: language)
        }
        return documents
    }

    private static func chapter(_ chapter: Chapter) -> [SearchDocument] {
        let route = "chapter:" + chapter.id
        var documents: [SearchDocument] = []
        var title = chapter.title
        var anchor: String?
        var texts: [String] = []
        var terms: [SearchDocument] = []

        func flush() {
            let text = texts.filter { !$0.isEmpty }.joined(separator: "\n\n")
            if anchor == nil || !text.isEmpty {
                documents.append(SearchDocument(kind: .section, title: title, place: anchor == nil ? nil : chapter.title,
                                                text: text, target: SearchTarget(route: route, anchor: anchor)))
            }
            documents += terms
            texts = []
            terms = []
        }

        for block in chapter.blocks {
            switch block {
            case .heading(_, let text, let id):
                flush()
                title = RichText.plain(text)
                anchor = id
            case .glossary(let items):
                // Cada termo tem documento próprio, que abre no trecho em que ele está.
                terms += items.map {
                    SearchDocument(kind: .glossary, title: RichText.plain($0.term), place: chapter.title,
                                   text: RichText.plain($0.html), target: SearchTarget(route: route, anchor: anchor))
                }
            default:
                texts.append(text(block))
            }
        }
        flush()
        return documents
    }

    private static func text(_ block: ChapterBlock) -> String {
        switch block {
        case .prose(let html, _): RichText.plain(html)
        case .heading(_, let text, _): RichText.plain(text)
        case .uses(let label, let html): label + ": " + RichText.plain(html)
        case .code(let snippet): code(snippet)
        case .facts(let items), .glossary(let items): items.map { RichText.plain($0.term) + ": " + RichText.plain($0.html) }.joined(separator: "\n")
        case .prosCons(let pc): (pc.pros + pc.cons).map(RichText.plain).joined(separator: "\n")
        case .table(let table): ([table.head.map(RichText.plain)] + table.rows.map { $0.cells.map { RichText.plain($0.html) } })
            .map { $0.joined(separator: " ") }.joined(separator: "\n")
        case .columns(let columns): columns.map { $0.title + "\n" + RichText.plain($0.html) }.joined(separator: "\n")
        case .grammarPair(let pair): [pair.before.caption, code(pair.before.code), pair.after.caption, code(pair.after.code)].joined(separator: "\n")
        case .refs(let refs): refs.map { $0.title + " " + RichText.plain($0.note) }.joined(separator: "\n")
        case .figure(let figure): [figure.label, figure.title, figure.caption].compactMap { $0.map(RichText.plain) }.joined(separator: " ")
        case .demo(let demo): [demo.title, demo.caption].compactMap { $0.map(RichText.plain) }.joined(separator: " ")
        }
    }

    private static func code(_ snippet: CodeSnippet) -> String {
        snippet.segments.map(\.text).joined()
    }

    private static func library(_ library: ScannerLibrary, language: AppLanguage) -> [SearchDocument] {
        let page = library.page
        let place = language.t("Scanner library", "Biblioteca do Scanner")
        return LibraryPage.Section.allCases.map { section in
            let texts: [String] = switch section {
            case .ebnf: [page.ebnf, page.ebnfNote]
            case .summary: [page.summary] + ([page.summaryTable.head] + page.summaryTable.rows).map { $0.joined(separator: " ") }
            case .pick: [page.pick] + library.pick.map { $0.grammar + " " + $0.situation + " " + $0.code }
            case .lab: [page.lab]
            case .mistakes: library.mistakes.map { $0.title + " " + $0.why }
            case .scanner: library.methods.map { $0.signature + " " + $0.what + " " + $0.use }
            case .tokenStream: [page.tokenStream, page.parseError] + library.tokenStream.map { $0.scanner + " " + $0.tokenStream + " " + $0.difference }
            case .editor: page.editorNotes.map { $0.title + " " + $0.text }
            }
            return SearchDocument(kind: .section, title: page.titles[section], place: place,
                                  text: texts.map(RichText.plain).joined(separator: "\n\n"),
                                  target: SearchTarget(route: "library", anchor: section.rawValue))
        }
    }
}
