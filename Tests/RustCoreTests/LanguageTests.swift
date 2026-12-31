import Foundation
import Testing
import CodeCore
@testable import RustCore
import LearnCore

// Parity between the languages, leftovers of one language in the other and the contents of chapters
// and exercises are tested once for Rust, Go and Shell, in Tests/CodeCoursesTests. Only what is
// specific to Rust stays here.

@Suite struct LanguageChoice {
    @Test func glossaryTitlesAreTranslated() {
        #expect(ErrorGlossary.entry("E0382", in: .en)?.title == "Use after move")
        #expect(ErrorGlossary.entry("E0382", in: .pt)?.title == "Uso depois de mover")
    }
}
