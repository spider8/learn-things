import LearnUI
import SwiftUI

extension View {
    /// The highlight from the search that opened the exercise goes away when the learner starts
    /// working on it: from then on the new text is a response to the code, not what the search
    /// found.
    func dropsSearchMarks(_ session: ExerciseSession) -> some View { modifier(SearchMarks(session: session)) }
}

private struct SearchMarks: ViewModifier {
    @Environment(\.searchHighlight) private var highlight
    @State private var dropped = false
    let session: ExerciseSession

    func body(content: Content) -> some View {
        content
            .environment(\.searchHighlight, dropped ? [] : highlight)
            .onChange(of: session.code) { dropped = true }
            .onChange(of: session.running) { dropped = true }
            .onChange(of: session.answered) { dropped = true }
            // Another search arriving at the same exercise highlights again.
            .onChange(of: highlight) { dropped = false }
    }
}
