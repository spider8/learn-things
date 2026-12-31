import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CameraFigures: String, FigureGroup {
    case similarTriangles = "similar-triangles"

    var body: some View {
        switch self {
        case .similarTriangles: SimilarTrianglesFigure()
        }
    }

    /// Where the line from the eye to the point pierces the glass, counted from the axis.
    nonisolated static func glassOffset(x: Double, focal: Double, depth: Double) -> Double { focal * x / depth }
}

private enum TriangleInk {
    static let small = TokenPalette.number
    static let large = TokenPalette.keyword
}

/// The scene seen from above: the eye, the glass and the point, with the two triangles and the
/// ratio between them.
private struct SimilarTrianglesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var depth = 400.0
    @State private var x = 100.0
    @State private var grabbed = false
    private let focal = 200.0, reach = 150.0

    private var offset: Double { CameraFigures.glassOffset(x: x, focal: focal, depth: depth) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach([400.0, 800, 100], id: \.self) { value in
                    Toggle(value < focal ? lang.t("before the glass", "antes do vidro") : lang.t("depth ", "profundidade ") + lang.number(value),
                           isOn: Binding(get: { depth == value }, set: { _ in
                               withAnimation(still ? nil : .smooth(duration: 0.6)) {
                                   depth = value
                                   x = value < focal ? 50 : 100
                               }
                           }))
                        .toggleStyle(.button)
                        .fixedSize()
                }
            }
            .figureControls()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { scene; ratios.fixedSize() }
                VStack(spacing: 18) { scene; ratios }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private var notes: [String] {
        [lang.t("Drag the point: the two fractions stay equal wherever it goes.", "Arraste o ponto: as duas frações continuam iguais onde quer que ele esteja."),
         lang.t("Twice the depth gives half the offset on the glass.", "O dobro da profundidade dá metade do afastamento no vidro."),
         lang.t("The point is between the eye and the glass. The line goes on to the glass, and the drawing comes out larger.",
                "O ponto está entre o olho e o vidro. A linha segue até o vidro, e o desenho sai maior.")]
    }

    private var note: String { notes[depth < focal ? 2 : depth == 800 ? 1 : 0] }

    private var scene: some View {
        MovingScene([x, depth]) { values in
            FigureScene(364, 270, label: lang.t(
                "Seen from above: the eye, the glass at 200 and a point \(lang.number(x)) off the axis, at depth \(lang.number(depth)). The line from the eye to the point pierces the glass \(lang.number(offset, 1)) off the axis.",
                "Vista de cima: o olho, o vidro a 200 e um ponto a \(lang.number(x)) do eixo, na profundidade \(lang.number(depth)). A linha do olho até o ponto fura o vidro a \(lang.number(offset, 1)) do eixo."),
                onDrag: drag, onRelease: { grabbed = false }) { draw($0, values[0], values[1]) }
        }
        .pointerStyle(grabbed ? .grabActive : .grabIdle)
    }

    // Sideways the scale is larger than forward, otherwise the triangles would turn into slivers;
    // the ratio between them doesn't change with it.
    private func at(_ side: Double, _ ahead: Double) -> CGPoint { CGPoint(x: 182 + side * 1.1, y: 248 - ahead * 0.26) }

    /// The point doesn't go where the pierce point would leave the drawing.
    private func drag(_ spot: CGPoint) {
        grabbed = true
        depth = min(800, max(50, ((248 - spot.y) / 0.26 / 50).rounded() * 50))
        let limit = min(reach, reach * depth / focal)
        x = min(limit, max(-limit, ((spot.x - 182) / 1.1 / 10).rounded() * 10))
    }

    private var ratios: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 14) {
            GridRow {
                heading(lang.t("triangle of the glass", "triângulo do vidro"), TriangleInk.small)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                heading(lang.t("triangle of the point", "triângulo do ponto"), TriangleInk.large)
            }
            GridRow {
                Fraction(over: lang.t("offset on the glass", "afastamento no vidro"), under: "f", tint: TriangleInk.small)
                equals
                Fraction(over: "x", under: lang.t("depth", "profundidade"), tint: TriangleInk.large)
            }
            GridRow {
                Fraction(over: lang.number(offset, 1), under: lang.number(focal), tint: TriangleInk.small)
                equals
                Fraction(over: lang.number(x), under: lang.number(depth), tint: TriangleInk.large)
            }
        }
    }

    private var equals: some View {
        Text("=").font(Theme.scaled(16, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
    }

    private func heading(_ text: String, _ tint: Color) -> some View {
        Text(text)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
            .foregroundStyle(tint)
            .multilineTextAlignment(.center)
    }

    private func draw(_ pen: FigurePen, _ x: Double, _ depth: Double) {
        let offset = CameraFigures.glassOffset(x: x, focal: focal, depth: depth)
        // The axis measurements sit on the side opposite the point's.
        let side = x < 0 ? -1.0 : 1.0
        let hole = at(offset, focal), point = at(x, depth), eye = at(0, 0)
        func triangle(_ across: Double, _ ahead: Double, _ ink: Color) { pen.fill([eye, at(0, ahead), at(across, ahead)], ink.opacity(0.18)) }
        func measure(_ ahead: Double, away: Double, _ lines: [String], _ ink: Color) {
            let near = CGPoint(x: eye.x - away * side, y: eye.y), far = CGPoint(x: near.x, y: at(0, ahead).y)
            pen.line([near, far], ink)
            for end in [near, far] { pen.line([CGPoint(x: end.x - 4, y: end.y), CGPoint(x: end.x + 4, y: end.y)], ink) }
            // The glass line would run through the text.
            let glass = at(0, focal).y, middle = (near.y + far.y) / 2, height = lines.count > 1 && abs(middle - glass) < 22 ? glass - 24 : middle
            for (i, line) in lines.enumerated() {
                pen.text(line, CGPoint(x: near.x - 7 * side, y: height + (Double(i) - Double(lines.count - 1) / 2) * 15), ink, anchor: side > 0 ? .trailing : .leading, strong: true)
            }
        }
        triangle(x, depth, TriangleInk.large)
        triangle(offset, focal, TriangleInk.small)
        pen.line([eye, at(0, 870)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.text(lang.t("camera axis", "eixo da câmera"), CGPoint(x: eye.x, y: at(0, 870).y - 4), anchor: .bottom)
        pen.line([at(-reach, focal), at(reach, focal)], Theme.secondary, width: 2)
        pen.text(lang.t("glass", "vidro"), CGPoint(x: at(reach * side * (depth < focal ? -1 : 1), focal).x, y: at(0, focal).y - 4), anchor: (side > 0) == (depth < focal) ? .bottomLeading : .bottomTrailing)
        pen.line([eye, depth < focal ? hole : point], Theme.text)
        pen.line([at(0, depth), point], TriangleInk.large, width: 3)
        pen.line([at(0, focal), hole], TriangleInk.small, width: 4)
        pen.dot(eye, Theme.text)
        pen.dot(hole, TriangleInk.small)
        pen.dot(point, TriangleInk.large, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x, y: eye.y + 6), Theme.text, anchor: .top)
        pen.text(lang.t("point", "ponto"), CGPoint(x: point.x + 10 * side, y: point.y), Theme.text, anchor: side > 0 ? .leading : .trailing)
        // At the glass the two lines of text would meet: there only the glass one stays.
        if abs(x) >= 40, abs(depth - focal) > 60 { pen.text("x = " + lang.number(x, 0), CGPoint(x: at(x / 2, 0).x, y: point.y - 5), TriangleInk.large, anchor: .bottom, strong: true) }
        // With the point before the glass, the triangle is below it: the text moves up and runs inward.
        let before = depth < focal, label = CGPoint(x: before ? hole.x : hole.x + 10 * side, y: hole.y + (before ? -36 : 5))
        let anchor = (side > 0) == before ? UnitPoint.topTrailing : .topLeading
        pen.text(lang.t("offset", "afastamento"), label, TriangleInk.small, anchor: anchor, strong: true)
        pen.text("= " + lang.number(offset, 1), CGPoint(x: label.x, y: label.y + 14), TriangleInk.small, anchor: anchor, strong: true)
        measure(focal, away: 14, ["f = 200"], TriangleInk.small)
        measure(depth, away: 78, [lang.t("depth", "profundidade"), "= " + lang.number(depth, 0)], TriangleInk.large)
    }
}

private struct Fraction: View {
    @Environment(\.textScale) private var scale
    let over: String
    let under: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(over)
            Rectangle().frame(height: 1.5)
            Text(under)
        }
        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
        .foregroundStyle(tint)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(over) / \(under)")
    }
}
