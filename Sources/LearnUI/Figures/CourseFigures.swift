import LearnCore
import SwiftUI

/// A group of figures: an enum where each case is the id the text cites in a ```` ```figure <id>
/// ```` block and draws itself.
package protocol FigureGroup: View, RawRepresentable, CaseIterable, Sendable where RawValue == String {}

/// A course's drawings. Two are equal if they belong to the same course: that way the environment
/// doesn't rebuild the screens on every root update.
package struct CourseFigures: Equatable, Sendable {
    package let course: CourseID
    let groups: [any FigureGroup.Type]
    let line: Color?

    /// - line: the color of the current line in the code. Without it, the course color.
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

    /// The id of a fenced block that is a figure.
    package static func id(fence info: String) -> String? {
        info.hasPrefix("figure ") ? String(info.dropFirst("figure ".count)) : nil
    }

    private static func ids<G: FigureGroup>(_ group: G.Type) -> [String] { group.allCases.map(\.rawValue) }
    @MainActor private static func view<G: FigureGroup>(_ group: G.Type, _ id: String) -> AnyView? { G(rawValue: id).map { AnyView($0) } }

    package static func == (a: CourseFigures, b: CourseFigures) -> Bool { a.course == b.course }
}

extension EnvironmentValues {
    /// A course that has figures sets them at its root.
    @Entry package var courseFigures: CourseFigures?
}

/// A course figure in its card, with the legend below.
package struct FigureCard: View {
    @Environment(\.courseFigures) private var figures
    @Environment(\.searchHighlight) private var highlight
    let drawing: AnyView
    let caption: String
    /// The font size of the surrounding text, already scaled.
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
    /// A drawing narrower than the card sits in its center. A wider one doesn't widen the page,
    /// which would cut off both ends of all the text: its lettering shrinks until it fits.
    package func fittingFigure(margin: CGFloat = 0) -> some View { modifier(FittingFigure(margin: margin)) }
}

private struct FittingFigure: ViewModifier {
    @Environment(\.textScale) private var scale
    let margin: CGFloat
    /// The room the card gives the drawing, the width it asked for, and the cap on its lettering
    /// when it asks for too much.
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

    /// Only with large text: at 100% every figure fits in the narrowest column, and a test checks that.
    private func fit() {
        guard drawn > room + 0.5 else { return }
        ceiling = max(min(scale, ceiling).figureScale * room / drawn, 1)
    }
}
