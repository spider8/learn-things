import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

// A paridade entre os idiomas, as sobras de um idioma no outro e o conteúdo dos capítulos e
// exercícios são testados uma vez para Rust, Go e Shell, em Tests/CodeCoursesTests. Aqui fica
// o que só o Shell tem.

/// A mensagem do bash escolhe a mesma entrada do glossário nos dois idiomas.
@Suite struct LanguageChoice {
    @Test func glossaryMatchesInBothLanguages() {
        let message = "syntax error near unexpected token `fi'"
        #expect(ErrorGlossary.match(message, in: .en)?.id == ErrorGlossary.match(message, in: .pt)?.id)
        #expect(ErrorGlossary.match(message, in: .en) != nil)
    }
}
