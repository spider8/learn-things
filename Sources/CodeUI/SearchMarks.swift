import LearnUI
import SwiftUI

extension View {
    /// O grifo da busca que abriu o exercício some quando o aluno começa a trabalhar nele: daí em diante
    /// o texto novo é resposta ao código, e não o que a busca achou.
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
            // Outra busca que chega ao mesmo exercício grifa de novo.
            .onChange(of: highlight) { dropped = false }
    }
}
