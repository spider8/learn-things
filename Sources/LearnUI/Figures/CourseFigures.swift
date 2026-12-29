import LearnCore
import SwiftUI

/// Um grupo de figuras: um enum em que cada caso é o id que o texto cita num bloco
/// ```` ```figure <id> ```` e que se desenha a si mesmo.
package protocol FigureGroup: View, RawRepresentable, CaseIterable, Sendable where RawValue == String {}

/// Os desenhos de um curso. Dois são iguais se são do mesmo curso: assim o ambiente não refaz as
/// telas a cada atualização da raiz.
package struct CourseFigures: Equatable, Sendable {
    package let course: CourseID
    let groups: [any FigureGroup.Type]
    let line: Color?

    /// - line: a cor da linha da vez no código. Sem ela, é a do curso.
    package init(course: CourseID, line: Color? = nil, groups: [any FigureGroup.Type]) {
        self.course = course
        self.line = line
        self.groups = groups
    }

    package var ids: [String] { groups.flatMap { Self.ids($0) } }

    @MainActor package func draw(_ id: String) -> AnyView? {
        for group in groups {
            if let view = Self.view(group, id) { return view }
        }
        return nil
    }

    /// O id de um bloco cercado que é uma figura.
    package static func id(fence info: String) -> String? {
        info.hasPrefix("figure ") ? String(info.dropFirst("figure ".count)) : nil
    }

    private static func ids<G: FigureGroup>(_ group: G.Type) -> [String] { group.allCases.map(\.rawValue) }
    @MainActor private static func view<G: FigureGroup>(_ group: G.Type, _ id: String) -> AnyView? { G(rawValue: id).map { AnyView($0) } }

    package static func == (a: CourseFigures, b: CourseFigures) -> Bool { a.course == b.course }
}

extension EnvironmentValues {
    /// O curso que tem figuras as põe na raiz dele.
    @Entry package var courseFigures: CourseFigures?
}

/// Uma figura do curso no cartão dela, com a legenda embaixo.
package struct FigureCard: View {
    @Environment(\.courseFigures) private var figures
    @Environment(\.searchHighlight) private var highlight
    let drawing: AnyView
    let caption: String
    /// O corpo do texto em volta, já na escala.
    let size: CGFloat
    let margin: CGFloat

    package init(_ drawing: AnyView, caption: String, size: CGFloat, margin: CGFloat = 15) {
        self.drawing = drawing
        self.caption = caption
        self.size = size
        self.margin = margin
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            drawing
                .environment(\.figureAccent, figures?.course.accessibleColor ?? TokenPalette.identifier)
                .environment(\.figureLine, figures?.line)
                .fittingFigure(margin: margin)
                .card()
            Text(MarkdownText.attributed(caption, size: max(size * 0.78, 11.5)).highlighting(highlight))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, margin)
        }
        .accessibilityElement(children: .contain)
    }
}

extension View {
    /// Um desenho mais estreito que o cartão fica no centro dele. Um mais largo não alarga a página, que perderia
    /// as duas pontas do texto inteiro: a letra dele encolhe até caber.
    package func fittingFigure(margin: CGFloat = 0) -> some View { modifier(FittingFigure(margin: margin)) }
}

private struct FittingFigure: ViewModifier {
    @Environment(\.textScale) private var scale
    let margin: CGFloat
    /// O lugar que o cartão dá ao desenho, a largura que ele pediu, e o teto da letra dele quando pede demais.
    @State private var room = CGFloat.infinity
    @State private var drawn: CGFloat = 0
    @State private var ceiling = CGFloat.infinity

    func body(content: Content) -> some View {
        content
            .environment(\.textScale, min(scale, ceiling))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { drawn = $0; fit() }
            .padding(margin)
            .frame(minWidth: 0, maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width - margin * 2 } action: { now in
                let grew = now > room
                room = now
                if grew, ceiling < .infinity { ceiling = .infinity } else { fit() }
            }
    }

    /// Só com letra grande: em 100% toda figura cabe na coluna mais estreita, e há teste para isso.
    private func fit() {
        guard drawn > room + 0.5 else { return }
        ceiling = max(min(scale, ceiling).figureScale * room / drawn, 1)
    }
}
