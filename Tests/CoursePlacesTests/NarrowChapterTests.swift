import AppKit
import CodeCore
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import CodeUI
@testable import GoUI
@testable import RustUI
@testable import ShellUI

/// A janela mínima com a barra lateral e o painel abertos deixa 460 pt para o capítulo. Um bloco que pede mais do que a
/// coluna não é cortado sozinho: ele alarga a página inteira, e o texto perde letras nas duas pontas.
@MainActor @Suite(.serialized) struct NarrowChapterTests {
    static let width: CGFloat = 460
    static let specs: [CourseID: CourseSpec] = [.shell: .shell, .rust: .rust, .go: .go]

    @Test(.timeLimit(.minutes(15)), arguments: [CourseID.shell, .rust, .go], AppLanguage.allCases)
    func everyChapterFitsTheSmallestWindow(_ course: CourseID, _ language: AppLanguage) async throws {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: try #require(Self.specs[course]), language: language, route: nil, launch: launch, study: .none(course))
        defer { withExtendedLifetime(app) {} }
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: Self.width, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }

        for scale in [1.25, 1.5, 2] as [CGFloat] {
            for chapter in app.course.chapters {
                let page = ChapterView(chapter: chapter, language: language)
                    .measuresPane()
                    .environment(app)
                    .environment(\.codeLanguage, app.engine)
                    .environment(\.courseFigures, app.spec.figures)
                    .environment(\.appLanguage, language)
                    .environment(\.textScale, scale)
                window.contentView = NSHostingView(rootView: page)
                window.setContentSize(NSSize(width: Self.width, height: 700))
                for _ in 0..<4 {
                    window.contentView?.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(15))
                }
                let wide = try #require(window.contentView.flatMap(tallest)?.documentView).frame.width
                #expect(wide <= Self.width + 0.5, "\(chapter.id), letra \(scale)×: a página pede \(wide) pt")
            }
        }
    }

    private func tallest(_ view: NSView) -> NSScrollView? {
        func all(_ view: NSView) -> [NSScrollView] { (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(all) }
        return all(view).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }
    }
}
