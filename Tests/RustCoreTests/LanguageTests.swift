import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

// A paridade entre os idiomas, as sobras de um idioma no outro e o conteúdo dos capítulos e
// exercícios são testados uma vez para Rust, Go e Shell, em Tests/CodeCoursesTests. Aqui fica
// o que só o Rust tem.

@Suite struct Playground {
    /// Os experimentos do Rascunho têm a mesma forma nos dois idiomas.
    @Test func experimentsHaveParity() {
        let ptExp = PlaygroundExperiment.library(.pt)
        let enExp = PlaygroundExperiment.library(.en)
        #expect(ptExp.map(\.id) == enExp.map(\.id))
        #expect(ptExp.map(\.category) == enExp.map(\.category))
        #expect(ptExp.map(\.expectPanic) == enExp.map(\.expectPanic))
        for (a, b) in zip(ptExp, enExp) {
            #expect(a.workspace.engine == b.workspace.engine, "\(a.id): engine")
            #expect(a.workspace.profile == b.workspace.profile, "\(a.id): profile")
            #expect(a.workspace.files.count == b.workspace.files.count, "\(a.id): files")
            #expect(a.workspace.stdin.isEmpty == b.workspace.stdin.isEmpty, "\(a.id): stdin")
        }
    }
}

@Suite struct LanguageChoice {
    @Test func glossaryTitlesAreTranslated() {
        #expect(ErrorGlossary.entry("E0382", in: .en)?.title == "Use after move")
        #expect(ErrorGlossary.entry("E0382", in: .pt)?.title == "Uso depois de mover")
    }
}
