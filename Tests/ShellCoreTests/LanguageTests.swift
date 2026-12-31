import Foundation
import Testing
import CodeCore
@testable import ShellCore
import LearnCore

// Parity between the languages, leftovers of one language in the other and the contents of chapters
// and exercises are tested once for Rust, Go and Shell, in Tests/CodeCoursesTests. Only what is
// specific to Shell stays here.

/// The bash message picks the same glossary entry in both languages.
@Suite struct LanguageChoice {
    @Test func glossaryMatchesInBothLanguages() {
        let message = "syntax error near unexpected token `fi'"
        #expect(ErrorGlossary.match(message, in: .en)?.id == ErrorGlossary.match(message, in: .pt)?.id)
        #expect(ErrorGlossary.match(message, in: .en) != nil)
    }
}
