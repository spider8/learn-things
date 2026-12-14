import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

// A paridade entre os idiomas, as sobras de um idioma no outro e o conteúdo dos capítulos e
// exercícios são testados uma vez para Rust, Go e Shell, em Tests/CodeCoursesTests. Aqui fica
// o que só o Rust tem.

@Suite struct LanguageChoice {
    @Test func glossaryTitlesAreTranslated() {
        #expect(ErrorGlossary.entry("E0382", in: .en)?.title == "Use after move")
        #expect(ErrorGlossary.entry("E0382", in: .pt)?.title == "Uso depois de mover")
    }
}
