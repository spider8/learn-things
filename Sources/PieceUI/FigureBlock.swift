import LearnCore
import LearnUI
import SwiftUI

/// Os desenhos de um curso, pelo id que o Markdown cita num bloco ```` ```figure <id> ````. Dois são
/// iguais se são do mesmo curso: assim o ambiente não refaz as telas a cada atualização da raiz.
package struct PieceFigures: Equatable, Sendable {
    let course: CourseID
    let draw: @MainActor @Sendable (String) -> AnyView?

    package init(course: CourseID, draw: @escaping @MainActor @Sendable (String) -> AnyView?) {
        self.course = course
        self.draw = draw
    }

    package static func == (a: PieceFigures, b: PieceFigures) -> Bool { a.course == b.course }
}

extension EnvironmentValues {
    /// O curso que tem figuras as põe na raiz dele.
    @Entry package var pieceFigures: PieceFigures?
}

/// Um bloco cercado de um texto: uma figura do curso com a legenda dela, ou código.
struct FencedBlock: View {
    @Environment(\.pieceFigures) private var figures
    @Environment(\.searchHighlight) private var highlight
    let info: String
    let text: String
    /// O corpo do texto em volta, já na escala.
    let size: CGFloat
    var padding: CGFloat = 12

    static func figureID(_ info: String) -> String? {
        info.hasPrefix("figure ") ? String(info.dropFirst("figure ".count)) : nil
    }

    var body: some View {
        let margin = (padding * 1.25).rounded()
        if let id = Self.figureID(info), let drawing = figures?.draw(id) {
            VStack(alignment: .leading, spacing: 10) {
                drawing
                    .padding(margin)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                Text(MarkdownText.attributed(text, size: max(size * 0.78, 11.5)).highlighting(highlight))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, margin)
            }
            .accessibilityElement(children: .contain)
        } else {
            CodeBox(code: text, size: size, padding: padding)
        }
    }
}
