import LearnCore
import LearnUI
import SwiftUI

/// Um grupo de figuras: um enum em que cada caso é o id que o Markdown cita num bloco
/// ```` ```figure <id> ```` e que se desenha a si mesmo.
package protocol FigureGroup: View, RawRepresentable, CaseIterable, Sendable where RawValue == String {}

/// Os desenhos de um curso. Dois são iguais se são do mesmo curso: assim o ambiente não refaz as
/// telas a cada atualização da raiz.
package struct PieceFigures: Equatable, Sendable {
    let course: CourseID
    let groups: [any FigureGroup.Type]

    package init(course: CourseID, groups: [any FigureGroup.Type]) {
        self.course = course
        self.groups = groups
    }

    package var ids: [String] { groups.flatMap { Self.ids($0) } }

    @MainActor package func draw(_ id: String) -> AnyView? {
        for group in groups {
            if let view = Self.view(group, id) { return view }
        }
        return nil
    }

    private static func ids<G: FigureGroup>(_ group: G.Type) -> [String] { group.allCases.map(\.rawValue) }
    @MainActor private static func view<G: FigureGroup>(_ group: G.Type, _ id: String) -> AnyView? { G(rawValue: id).map { AnyView($0) } }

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
                    .environment(\.figureAccent, figures?.course.accessibleColor ?? TokenPalette.identifier)
                    .padding(margin)
                    // Um desenho mais estreito que o cartão fica no centro dele.
                    .frame(maxWidth: .infinity)
                    .card()
                Text(MarkdownText.attributed(text, size: max(size * 0.78, 11.5)).highlighting(highlight))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, margin)
            }
            .accessibilityElement(children: .contain)
        } else {
            CodeBox(code: text, language: info, size: size, padding: padding)
        }
    }
}
