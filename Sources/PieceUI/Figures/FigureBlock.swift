import LearnUI
import SwiftUI

/// Um bloco cercado de um texto: uma figura do curso com a legenda dela, ou código.
struct FencedBlock: View {
    @Environment(\.courseFigures) private var figures
    let info: String
    let text: String
    /// O corpo do texto em volta, já na escala.
    let size: CGFloat
    var padding: CGFloat = 12

    var body: some View {
        if let id = CourseFigures.id(fence: info), let drawing = figures?.draw(id) {
            FigureCard(drawing, caption: text, size: size, margin: (padding * 1.25).rounded())
        } else {
            CodeBox(code: text, language: info, size: size, padding: padding)
        }
    }
}
