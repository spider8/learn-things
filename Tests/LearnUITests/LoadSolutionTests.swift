import LearnCore
import SwiftUI
import Testing
@testable import LearnUI

@MainActor @Suite struct LoadSolutionTests {
    @Test func onlyTheStudentsCodeAsksFirst() {
        func asks(_ code: String) -> Bool { LoadSolutionButton.replacesWork(code: code, starter: "a", solution: "b") }
        #expect(asks("meu código"))
        #expect(!asks("a") && !asks("b") && !asks(" \n"))
    }

    @Test func theEditorSaysItsNameToVoiceOver() {
        struct Card: View {
            @State var text = "x"
            let name: String?
            let language: AppLanguage
            var body: some View {
                CodeEditor(text: $text, language: EditorBench.language, palette: EditorBench.palette, name: name)
                    .environment(\.appLanguage, language)
            }
        }
        #expect(EditorBench(Card(name: "ola.rs", language: .pt)).editors[0].accessibilityLabel() == "Editor de código, ola.rs")
        #expect(EditorBench(Card(name: "ola.rs", language: .en)).editors[0].accessibilityLabel() == "Code editor, ola.rs")
        #expect(EditorBench(Card(name: nil, language: .pt)).editors[0].accessibilityLabel() == "Editor de código")
    }
}
