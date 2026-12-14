import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

// A paridade entre os idiomas, as sobras de um idioma no outro e o conteúdo dos capítulos e
// exercícios são testados uma vez para Rust, Go e Shell, em Tests/CodeCoursesTests. Aqui fica
// o que só o Go tem.

/// Toda explicação do glossário tem a versão inglesa, e a mensagem do Go escolhe a mesma
/// entrada nos dois idiomas.
@Suite struct LanguageChoice {
    @Test func glossaryHasBothLanguages() {
        #expect(ErrorGlossary.all(in: .en).map(\.id) == ErrorGlossary.patterns.map(\.key))
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.patterns.map(\.key))
        let message = "declared and not used: x"
        #expect(ErrorGlossary.match(message, in: .en)?.title == "Variable declared and never used")
        #expect(ErrorGlossary.match(message, in: .pt)?.title == "Variável declarada e nunca usada")
    }
}
