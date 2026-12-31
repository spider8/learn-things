import Foundation
import Testing
import CodeCore
@testable import GoCore
import LearnCore

// Parity between the languages, leftovers of one language in the other and the content of chapters
// and exercises are tested once for Rust, Go and Shell, in Tests/CodeCoursesTests. What only Go has
// stays here.

/// Every glossary explanation has an English version, and the Go message picks the same entry in
/// both languages.
@Suite struct LanguageChoice {
    @Test func glossaryHasBothLanguages() {
        #expect(ErrorGlossary.all(in: .en).map(\.id) == ErrorGlossary.patterns.map(\.key))
        #expect(ErrorGlossary.all(in: .pt).map(\.id) == ErrorGlossary.patterns.map(\.key))
        let message = "declared and not used: x"
        #expect(ErrorGlossary.match(message, in: .en)?.title == "Variable declared and never used")
        #expect(ErrorGlossary.match(message, in: .pt)?.title == "Variável declarada e nunca usada")
    }
}
