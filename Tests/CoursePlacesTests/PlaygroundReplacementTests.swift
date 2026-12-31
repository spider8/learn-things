import CodeCore
import Foundation
import LearnCore
import RustCore
import Testing
@testable import CodeUI
@testable import GoUI
@testable import RustUI
@testable import ShellUI

/// "Open in Playground", in the chapters, only replaces the code without asking when there is
/// nothing to lose.
@MainActor @Suite(.serialized) struct PlaygroundReplacementTests {
    private func model(_ spec: CourseSpec) throws -> CodeUI.CourseModel {
        var launch = LaunchOptions(defaults: UserDefaults())
        launch.test = "nenhum"
        let app = try CodeUI.CourseModel(spec: spec, language: .pt, route: nil, launch: launch, study: .none(spec.id))
        app.playground.reset()
        return app
    }

    @Test func examplesAsTheyCameAreNoLoss() throws {
        for spec in [CourseSpec.go, .shell, .rust] {
            let app = try model(spec)
            #expect(app.playground.holdsOnlyAnExample, "\(spec.id): código inicial")
            app.playground.open("")
            #expect(app.playground.holdsOnlyAnExample, "\(spec.id): vazio")
            for chapter in app.course.chapters {
                for example in spec.language.examples(in: chapter.text).filter(\.runnable).prefix(2) {
                    app.playground.open(example.editable)
                    #expect(app.playground.holdsOnlyAnExample, "\(spec.id): \(chapter.id)")
                }
                if let sample = chapter.sample {
                    app.playground.open(sample)
                    #expect(app.playground.holdsOnlyAnExample, "\(spec.id): exemplo de \(chapter.id)")
                }
            }
            app.playground.open("o meu código")
            #expect(!app.playground.holdsOnlyAnExample, "\(spec.id): código do aluno")
            app.playground.reset()
        }
    }

    /// Without the trailing newline, bash's `while read` silently drops the last line.
    @Test func theLastInputLineEndsWithABreak() throws {
        let app = try model(.shell)
        let playground = try #require(app.playground as? SingleFilePlayground)
        for (typed, sent) in [("um\ndois", "um\ndois\n"), ("um\n", "um\n"), ("", nil)] as [(String, String?)] {
            playground.input = typed
            #expect(playground.stdin == sent)
        }
        playground.reset()
    }

    @Test func theInputIsWorkToo() throws {
        let app = try model(.shell)
        let playground = try #require(app.playground as? SingleFilePlayground)
        playground.input = "um\ndois"
        #expect(!playground.holdsOnlyAnExample)
        playground.reset()
    }

    @Test func anotherRustModuleIsWorkToo() throws {
        let app = try model(.rust)
        let playground = try #require(app.playground as? Playground)
        #expect(playground.addFile(named: "contas"))
        #expect(!playground.holdsOnlyAnExample)
        playground.reset()
    }
}
