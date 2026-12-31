import AppKit
import Foundation
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import SQLCore
@testable import SQLUI

/// The SQL content against what the screens draw. Doesn't start PostgreSQL.
struct GuideMarkupTests {
    /// The fields a screen draws with `GuideText`, `GuideText.line` or `RichText.plain`. The others
    /// go raw into a `Text`: a new field with HTML gets added here and on the screen.
    private static let rich: Set<String> = [
        "chapters.lede", "prose.html", "quote.html", "definitions.items.term", "definitions.items.html",
        "table.head", "table.rows", "figure.caption", "drawing.caption", "exercise.task", "exercise.hints",
        "quiz.question", "quiz.options.html", "quiz.why",
        "exercises.summary", "exercises.hints", "exercises.traps.message",
        "free.help", "scenarios.explanation",
    ]
    /// Code and drawings, where `Set<string>` is what is written.
    private static let code: Set<String> = [
        "code.text", "example.sql", "figure.svg", "exercise.solution", "exercise.starter", "exercise.verify", "exercise.target",
        "exercises.solution", "exercises.starter", "exercises.prep", "exercises.traps.pattern", "exercises.forbid.pattern",
        "exercises.tests.setup", "exercises.tests.sql", "exercises.tests.verify", "exercises.tests.target",
    ]

    private static func fields(_ value: Any, _ path: String = "", _ visit: (String, String) -> Void) {
        if let object = value as? [String: Any] {
            let owner = object["type"] as? String ?? path
            for (key, inner) in object { fields(inner, owner.isEmpty ? key : owner + "." + key, visit) }
        } else if let list = value as? [Any] {
            for inner in list { fields(inner, path, visit) }
        } else if let text = value as? String {
            visit(path, text)
        }
    }

    private static func hasMarkup(_ text: String) -> Bool {
        text.range(of: #"</?[A-Za-z][^<>]*>|&#?\w+;"#, options: .regularExpression) != nil
    }

    @Test(arguments: AppLanguage.allCases, ["guide", "exercises", "concurrency", "labs"])
    func everyTagIsDrawn(_ language: AppLanguage, _ file: String) throws {
        let data = try Data(contentsOf: ResourceLocator.content(language).appendingPathComponent(file + ".json"))
        var seen: Set<String> = []
        Self.fields(try JSONSerialization.jsonObject(with: data)) { field, text in
            seen.insert(field)
            if Self.rich.contains(field) {
                #expect(RichText.unknownTags(text).isEmpty, "\(field): \(text.prefix(120))")
            } else if !Self.code.contains(field) {
                #expect(!Self.hasMarkup(text), "\(field) is shown as is: \(text.prefix(120))")
            }
        }
        #expect(seen.count > 10)
    }

    @Test(arguments: AppLanguage.allCases)
    @MainActor func definitionTermsAndSearchHaveNoTags(_ language: AppLanguage) throws {
        let guide = try Guide.load(from: ResourceLocator.content(language))
        let terms = guide.chapters.flatMap(\.sections).flatMap(\.blocks).flatMap { block -> [String] in
            if case .definitions(let items) = block { items.map(\.term) } else { [] }
        }
        #expect(terms.contains { $0.contains("<code>") })
        for term in terms { #expect(!Self.hasMarkup(String(GuideText.line(term, size: 16).characters)), "\(term)") }
        for document in SQLSearch.documents(language) {
            #expect(document.text.range(of: "</?(code|em|strong|su[bp])>", options: .regularExpression) == nil, "\(document.title)")
        }
    }
}

/// The verdict of a guide exercise, measured on a picture of the screen: its color has to be in view.
@MainActor struct GuideVerdictPlaceTests {
    private final class Trigger: ObservableObject { @Published var attempt = 0 }

    private struct Page: View {
        @ObservedObject var trigger: Trigger
        let exercise: GuideExercise
        let above: CGFloat

        var body: some View {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 20) {
                        VStack(alignment: .leading, spacing: 14) {
                            Color.clear.frame(height: above)
                            GuideExerciseOutcome(exercise: exercise, verdict: trigger.attempt > 0 ? GuideVerdict(ok: false, reason: "Faltam linhas.") : nil,
                                                 failure: nil, output: trigger.attempt > 0 ? GuideVerdictPlaceTests.output : nil, attempt: trigger.attempt) {
                                .sql($0, exercise: exercise, code: "", line: nil, language: .pt)
                            } hints: {}
                        }
                        Color.clear.frame(height: 900)
                    }
                    .scrollTargetLayout()
                }
                // No animation: with the Mac's display off it doesn't move, and the scroll would
                // stay at zero.
                .environment(\.pageScroll, PageScroll(proxy: proxy, animation: nil))
            }
            .environment(\.colorScheme, .light)
            .frame(width: 800, height: 600)
        }
    }

    private static let output: ScriptRun = {
        var run = ScriptRun()
        var statement = StatementRun(index: 0, sql: "SELECT 1", start: 0, words: "SELECT")
        statement.result = PGResult(fields: [PGField(name: "id", type: 23)], rows: (1...34).map { ["\($0)"] }, command: "SELECT 34")
        statement.total = 34
        run.statements = [statement]
        return run
    }()

    /// Where the scroll stops after Check, and where the verdict is in the window.
    private func check(above: CGFloat, moves: Bool) async throws -> (offset: CGFloat, verdict: ClosedRange<CGFloat>?) {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let exercise = try #require(guide.chapters.flatMap(\.exercises).first { $0.id == "c03-e1" })
        let trigger = Trigger()
        let host = NSHostingView(rootView: Page(trigger: trigger, exercise: exercise, above: above))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        trigger.attempt = 1
        let scroll = try #require(Self.scrollView(in: host))
        // With the full suite the main thread lags: waits for the scroll to stop, not for a fixed time.
        var last = scroll.documentVisibleRect.minY, still = 0
        for _ in 0..<100 where still < 10 || (moves && last == 0) {
            try await Task.sleep(for: .milliseconds(100))
            host.layoutSubtreeIfNeeded()
            let now = scroll.documentVisibleRect.minY
            still = now == last ? still + 1 : 0
            last = now
        }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return (scroll.documentVisibleRect.minY, Self.red(in: bitmap))
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap(scrollView).first
    }

    private static func red(in bitmap: NSBitmapImageRep) -> ClosedRange<CGFloat>? {
        let scale = CGFloat(bitmap.pixelsHigh) / 600
        let rows = (0..<bitmap.pixelsHigh).filter { y in
            (0..<Int(60 * scale)).contains { x in
                guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                return c.alphaComponent > 0.5 && c.redComponent > 0.6 && c.greenComponent < 0.35 && c.blueComponent < 0.35
            }
        }
        guard let first = rows.first, let last = rows.last else { return nil }
        return CGFloat(first) / scale...CGFloat(last) / scale
    }

    @Test func theVerdictComesBeforeALongResult() async throws {
        let (offset, verdict) = try await check(above: 200, moves: false)
        #expect(offset == 0, "the page moved with the verdict already in view")
        let place = try #require(verdict)
        #expect(place.lowerBound > 200 && place.upperBound < 260)
    }

    @Test func aCardAtTheFootOfTheWindowBringsTheVerdictUp() async throws {
        let (offset, verdict) = try await check(above: 580, moves: true)
        #expect(offset > 20 && offset < 120)
        let place = try #require(verdict)
        #expect(place.upperBound < 580)
    }
}
