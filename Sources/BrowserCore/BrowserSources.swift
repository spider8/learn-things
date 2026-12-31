import Foundation
import LearnCore
import PieceCore

/// The browser sources: sucrase, the pocket fonts, the kernel that joins the pieces, the reference
/// pieces and what the tests use.
public struct BrowserSources: Sendable {
    public let sucrase: String
    /// The table of the pocket fonts, generated from CoreText by `tools/browser/fonts.swift`.
    public let fonts: String
    /// The types, text measurement and `render`: what connects the pieces and is not a learner piece.
    public let kernel: String
    /// The twelve reference pieces, cut at the `Checkpoint N` markers.
    public let pieces: String
    /// Pages and what WebKit did with each one, written by `tools/browser/conform.swift --write`.
    public let webkitCases: String
    /// The html5lib tokenizer and tree tests, filtered by `tools/browser/suites.mjs`.
    public let html5lib: String
    /// The WPT URL cases, filtered by the same `suites.mjs`.
    public let urlCases: String
    /// What the piece tests use besides the pieces: the judge that compares with WebKit and the
    /// suite checks.
    public let testkit: String
    /// The list of the pieces the learner swaps, in `__reference`.
    public let reference: String
    /// The script of the pocket Browser page: the two sides, the clicks and the panel state.
    public let page: String
    /// The page's HTML and CSS, with the places where the script and the style go in.
    public let html: String
    public let css: String
    public let harness: String

    public static func load(from resources: URL) throws -> BrowserSources {
        func read(_ path: String) throws -> String {
            try String(contentsOf: resources.appendingPathComponent(path), encoding: .utf8)
        }
        return BrowserSources(
            sucrase: try String(contentsOf: LearnResources.sucrase, encoding: .utf8),
            fonts: try read("js/fonts.ts"),
            kernel: try read("js/kernel.ts"),
            pieces: try read("js/pieces.ts"),
            webkitCases: try read("js/webkitcases.ts"),
            html5lib: try read("js/html5lib.ts"),
            urlCases: try read("js/urlcases.ts"),
            testkit: try read("js/testkit.ts"),
            reference: try read("js/reference.ts"),
            page: try read("web/page.ts"),
            html: try read("web/browser.html"),
            css: try read("web/browser.css"),
            harness: try String(contentsOf: LearnResources.pieceHarness, encoding: .utf8)
        )
    }

    /// `Resources/browser`: `js/`, `web/`, `site/` and one folder per language.
    public static var resourceDirectory: URL { LearnResources.directory(for: .browser) }

    /// The pages of the pocket site in one language, by file name: what the browser opens at
    /// `http://pocket.test/`.
    public static func site(from resources: URL, language: AppLanguage) throws -> [String: String] {
        let folder = resources.appendingPathComponent("site").appendingPathComponent(language.rawValue)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".html") }
        var pages: [String: String] = [:]
        for name in names {
            pages[name] = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        }
        return pages
    }
}

/// The parts of the course, each with `checkpoints/` and `readings/` in `<idioma>/<parte>/`. The
/// pieces of all of them are in the same `pieces.ts`, numbered 1 to 12. Parts are added here as the
/// course gains them.
public enum BrowserPart: String, Sendable, CaseIterable {
    /// From text to tree: the tokenizer and the tree.
    case markup
    /// From CSS to style: the CSS parser, the selectors and the cascade.
    case style
    /// Boxes and lines: the box tree, the blocks, line breaking and inline layout.
    case layout
    /// Pixels and clicks: the display list, hit testing and navigation.
    case pixels

    func folder(_ name: String, in resources: URL, language: AppLanguage) -> URL {
        resources.appendingPathComponent(language.rawValue).appendingPathComponent(rawValue).appendingPathComponent(name)
    }
}

public extension CheckpointBook {
    static func load(from resources: URL, sources: BrowserSources, part: BrowserPart, language: AppLanguage) throws -> CheckpointBook {
        try load(folder: part.folder("checkpoints", in: resources, language: language), part: part.rawValue, badge: "Checkpoint",
                 reference: sources.pieces, language: language)
    }

    static func items(from resources: URL, part: BrowserPart, language: AppLanguage) throws -> [CourseItem] {
        try items(in: part.folder("checkpoints", in: resources, language: language))
    }
}

public extension Reading {
    static func loadAll(from resources: URL, part: BrowserPart, language: AppLanguage) throws -> [Reading] {
        try load(folder: part.folder("readings", in: resources, language: language))
    }
}

/// What the global search looks for in the course: the readings, one section per document, and the
/// checkpoints.
public enum BrowserSearch {
    public static func documents(from resources: URL, language: AppLanguage) -> [SearchDocument] {
        BrowserPart.allCases.flatMap { part in
            Reading.searchDocuments((try? Reading.loadAll(from: resources, part: part, language: language)) ?? [])
                + ((try? CheckpointBook.searchDocuments(in: part.folder("checkpoints", in: resources, language: language))) ?? [])
        }
    }
}

/// What the pocket Browser page receives: the whole HTML, with the script and the style inside.
public struct BrowserPage: Sendable, Hashable {
    public let html: String
    /// A learner piece that did not load: the page goes on with the reference in its place.
    public let refused: CompileError?
}

/// Runs the piece tests and builds the pocket Browser page. The whole engine lives in the sources:
/// the learner's pieces replace the reference ones by name, as in the other piece courses. On the
/// page it runs in WebKit, beside WebKit itself.
public final class BrowserEngine: @unchecked Sendable {
    /// Deadline for a learner file to load, not counting the tests.
    private let loadLimit: TimeInterval = 5

    public let pieces: PieceRunner
    private let sources: BrowserSources
    private let fonts: PieceScript
    private let kernel: PieceScript
    private let piecesScript: PieceScript
    private let testkit: PieceScript
    private let reference: PieceScript
    private let page: PieceScript

    public init(sources: BrowserSources) {
        self.sources = sources
        fonts = PieceScript(name: "fonts", source: sources.fonts)
        kernel = PieceScript(name: "kernel", source: sources.kernel)
        piecesScript = PieceScript(name: "pieces", source: sources.pieces)
        testkit = PieceScript(name: "testkit", source: sources.testkit)
        reference = PieceScript(name: "reference", source: sources.reference)
        page = PieceScript(name: "page", source: sources.page)
        pieces = PieceRunner(sucrase: sources.sucrase,
                             references: [fonts, kernel, piecesScript,
                                          PieceScript(name: "webkitcases", source: sources.webkitCases),
                                          PieceScript(name: "html5lib", source: sources.html5lib),
                                          PieceScript(name: "urlcases", source: sources.urlCases),
                                          testkit, reference],
                             harness: sources.harness)
    }

    /// The page with the reference pieces and, in their place, the learner's ones in `mine`. `site`
    /// holds the pages of `http://pocket.test/`, and `address` is the one that opens first (nil for
    /// the home page).
    public func page(mine: [MinePiece], site: [String: String], address: String?, title: String,
                     language: AppLanguage) async -> Result<BrowserPage, EngineFailure> {
        await pieces.perform { self.build(mine: mine, site: site, address: address, title: title, language: language) }
    }

    private func build(mine: [MinePiece], site: [String: String], address: String?, title: String,
                       language: AppLanguage) -> Result<BrowserPage, EngineFailure> {
        var scripts: [String] = []
        do {
            // The testkit brings the WebKit snapshot and the judge that compares the two sides.
            for script in [fonts, kernel, piecesScript, testkit, reference] { scripts.append(try pieces.compiled(script)) }
        } catch let failure as EngineFailure {
            return .failure(failure)
        } catch {
            return .failure(.message("\(error)"))
        }
        var refused: CompileError?
        if !mine.isEmpty {
            switch pieces.pageScript(installing: mine, after: scripts, loadLimit: loadLimit, language: language) {
            case .success(let user): scripts.append(user)
            case .failure(let error): refused = error
            }
        }
        if mine.isEmpty || refused != nil { scripts.append("var __pieces = __reference;") }
        do {
            scripts.append(try pieces.compiled(page))
        } catch {
            return .failure(.message("\(error)"))
        }
        let pages = (try? JSONSerialization.data(withJSONObject: site, options: [.sortedKeys]))
            .map { String(decoding: $0, as: UTF8.self).replacingOccurrences(of: "</", with: "<\\/") } ?? "{}"
        let start = address.map(PieceRunner.jsString) ?? "null"
        let usesMine = !mine.isEmpty && refused == nil
        scripts.append("__page.start(\(pages), \(PieceRunner.jsString(language.rawValue)), \(start), \(usesMine));")
        let html = sources.html
            .replacingOccurrences(of: "/*TITLE*/", with: PieceRunner.htmlEscaped(title))
            .replacingOccurrences(of: "/*STYLE*/", with: sources.css)
            .replacingOccurrences(of: "/*SCRIPT*/", with: scripts.joined(separator: "\n;\n").replacingOccurrences(of: "</script", with: "<\\/script"))
        return .success(BrowserPage(html: html, refused: refused))
    }
}
