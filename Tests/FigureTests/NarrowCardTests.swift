import AppKit
import LearnCore
import LearnUI
import SwiftUI
import Testing
@testable import GoUI
@testable import RustUI
@testable import ShellUI
import CodeCore
import GoCore
import RustCore
import ShellCore

/// `everyFigureFitsTheNarrowestColumn` mede as figuras como elas abrem. Aqui, as dos cursos de código também são medidas
/// em mais passos e em cada escolha dos seletores, no tamanho normal, que é até onde o cartão encolhe a letra delas.
@MainActor @Suite(.serialized) struct NarrowCardTests {
    static let courses: [CourseID: (CourseFigures, any CodeLanguage)] = [
        .rust: (RustFigures.all, RustLanguage()), .go: (GoFigures.all, GoLanguage()), .shell: (ShellFigures.all, ShellLanguage()),
    ]
    /// 460 pt, menos as margens da página e as do cartão.
    static let card: CGFloat = 382

    private func drawing(_ id: String, _ course: CourseID, _ language: AppLanguage) throws -> some View {
        let (figures, engine) = try #require(Self.courses[course])
        return try #require(figures.draw(id))
            .environment(\.courseFigures, figures)
            .environment(\.codeLanguage, engine)
            .environment(\.appLanguage, language)
    }

    @Test(arguments: [CourseID.shell, .rust, .go], AppLanguage.allCases)
    func everyStepFits(_ course: CourseID, _ language: AppLanguage) throws {
        for id in try #require(Self.courses[course]).0.ids {
            for step in [1, 2, 3, 5, 8] {
                let view = try drawing(id, course, language).environment(\.figureStep, step)
                let width = NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: Self.card, height: 100_000)).width
                #expect(width <= Self.card + 0.5, "\(id), passo \(step): pede \(width) pt")
            }
        }
    }

    @Test(.timeLimit(.minutes(5)), arguments: [CourseID.shell, .rust, .go], AppLanguage.allCases)
    func everyChoiceFits(_ course: CourseID, _ language: AppLanguage) async throws {
        final class Seen { var width: CGFloat = 0 }
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: Self.card, height: 1200), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
        for id in try #require(Self.courses[course]).0.ids {
            for choice in 1...5 {
                let seen = Seen()
                let host = NSHostingView(rootView: try drawing(id, course, language)
                    .environment(\.figureChoice, choice)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { seen.width = $0 }
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .top))
                window.contentView = host
                window.setContentSize(NSSize(width: Self.card, height: 1200))
                for _ in 0..<3 {
                    host.layoutSubtreeIfNeeded()
                    try await Task.sleep(for: .milliseconds(10))
                }
                #expect(seen.width > 0 && seen.width <= Self.card + 0.5, "\(id), opção \(choice): pede \(seen.width) pt")
            }
        }
    }

    /// Sem isto, um seletor que deixasse de obedecer faria `everyChoiceFits` passar à toa.
    @Test func theChoiceReachesTheFigure() async throws {
        let host = NSHostingView(rootView: try drawing("glob-match", .shell, .pt).environment(\.figureChoice, 1))
        let window = NSWindow(contentRect: NSRect(x: -6000, y: 0, width: 780, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.orderBack(nil)
        defer { window.contentView = nil; window.close() }
        window.contentView = host
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        func field(_ view: NSView) -> String? { (view as? NSTextField)?.stringValue ?? view.subviews.lazy.compactMap(field).first }
        #expect(field(host) == GlobExample.patterns[1])
    }
}
