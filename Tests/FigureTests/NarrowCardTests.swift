import AppKit
import LearnCore
import LearnUI
import SwiftUI
import TestWindows
import Testing
@testable import GoUI
@testable import RustUI
@testable import ShellUI
import CodeCore
import GoCore
import RustCore
import ShellCore

/// `everyFigureFitsTheNarrowestColumn` measures the figures as they open. Here, those of the code
/// courses are also measured at more steps and at each picker choice, at normal size, which is as
/// far as the card shrinks their text.
@MainActor @Suite(.serialized) struct NarrowCardTests {
    static let courses: [CourseID: (CourseFigures, any CodeLanguage)] = [
        .rust: (RustFigures.all, RustLanguage()), .go: (GoFigures.all, GoLanguage()), .shell: (ShellFigures.all, ShellLanguage()),
    ]
    /// 460 pt, minus the page and card margins.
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
        let window = OffscreenWindow(NSSize(width: Self.card, height: 1200), styleMask: .borderless)
        window.orderBack(nil)
        defer { window.close() }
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
                #expect(seen.width > 0 && seen.width <= Self.card + 0.5, "\(id), option \(choice): asks for \(seen.width) pt")
            }
        }
    }

    /// Without this, a picker that stopped obeying would let `everyChoiceFits` pass for nothing.
    @Test func theChoiceReachesTheFigure() async throws {
        let host = NSHostingView(rootView: try drawing("glob-match", .shell, .pt).environment(\.figureChoice, 1))
        let window = OffscreenWindow(NSSize(width: 780, height: 900), styleMask: .borderless)
        window.orderBack(nil)
        defer { window.close() }
        window.contentView = host
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(20))
        }
        func field(_ view: NSView) -> String? { (view as? NSTextField)?.stringValue ?? view.subviews.lazy.compactMap(field).first }
        #expect(field(host) == GlobExample.patterns[1])
    }
}
