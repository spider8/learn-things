import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CameraFigures: String, FigureGroup {
    case similarTriangles = "similar-triangles"
    case isoWeights = "iso-weights"

    var body: some View {
        switch self {
        case .similarTriangles: SimilarTrianglesFigure()
        case .isoWeights: IsoWeightsFigure()
        }
    }

    /// Onde a linha do olho até o ponto fura o vidro, contado a partir do eixo.
    nonisolated static func glassOffset(x: Double, focal: Double, depth: Double) -> Double { focal * x / depth }

    /// As colunas da matriz: para onde vai, na tela, um passo de comprimento 1 em cada eixo.
    nonisolated static let isoColumns: [(axis: String, u: Double, v: Double)] = [
        ("x", 3.0.squareRoot() / 2, 0.5), ("y", -3.0.squareRoot() / 2, 0.5), ("z", 0, -1),
    ]
}

private enum TriangleInk {
    static let small = TokenPalette.number
    static let large = TokenPalette.keyword
}

/// A cena vista de cima: o olho, o vidro e o ponto, com os dois triângulos e a proporção entre eles.
private struct SimilarTrianglesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var depth = 400.0
    private let x = 100.0, focal = 200.0

    private var offset: Double { CameraFigures.glassOffset(x: x, focal: focal, depth: depth) }
    private func whole(_ value: Double) -> String { String(Int(value.rounded())) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Depth of the point", "Profundidade do ponto"), selection: $depth, options: [400, 800].map {
                ($0, lang.t("depth ", "profundidade ") + whole($0))
            })
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { scene; ratios.fixedSize() }
                VStack(spacing: 18) { scene; ratios }
            }
            FigureNote(lang.t("Twice the depth gives half the offset on the glass.", "O dobro da profundidade dá metade do afastamento no vidro."), lines: .center)
        }
    }

    private var scene: some View {
        let natural = CGSize(width: 356, height: 270)
        let full = natural.width * scale.figureScale
        return FitDiagram(natural: natural, upTo: scale.figureScale) { zoom in
            Canvas { context, _ in draw(&context, zoom) }
        }
        .frame(idealWidth: full, maxWidth: full)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t(
            "Seen from above: the eye, the glass at 200 and a point 100 off the axis, at depth \(whole(depth)). The line from the eye to the point pierces the glass \(whole(offset)) off the axis.",
            "Vista de cima: o olho, o vidro a 200 e um ponto a 100 do eixo, na profundidade \(whole(depth)). A linha do olho até o ponto fura o vidro a \(whole(offset)) do eixo."))
    }

    private var ratios: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 14) {
            GridRow {
                heading(lang.t("small triangle", "triângulo pequeno"), TriangleInk.small)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                heading(lang.t("large triangle", "triângulo grande"), TriangleInk.large)
            }
            GridRow {
                Fraction(over: lang.t("offset on the glass", "afastamento no vidro"), under: "f", tint: TriangleInk.small)
                equals
                Fraction(over: "x", under: lang.t("depth", "profundidade"), tint: TriangleInk.large)
            }
            GridRow {
                Fraction(over: whole(offset), under: whole(focal), tint: TriangleInk.small)
                equals
                Fraction(over: whole(x), under: whole(depth), tint: TriangleInk.large)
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

    private func draw(_ context: inout GraphicsContext, _ zoom: CGFloat) {
        // Para os lados a escala é maior que para a frente, senão os triângulos virariam riscos;
        // a proporção entre eles não muda com isso.
        func at(_ side: Double, _ ahead: Double) -> CGPoint {
            CGPoint(x: (174 + side * 1.3) * zoom, y: (248 - ahead * 0.26) * zoom)
        }
        func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ width: CGFloat, dash: [CGFloat] = []) {
            context.stroke(Path { $0.move(to: a); $0.addLine(to: b) }, with: .color(color),
                           style: StrokeStyle(lineWidth: width * zoom, lineCap: .round, dash: dash.map { $0 * zoom }))
        }
        func label(_ text: String, _ point: CGPoint, dx: CGFloat = 0, dy: CGFloat = 0, _ anchor: UnitPoint, _ color: Color, strong: Bool = false) {
            context.draw(Text(text).font(.system(size: 12 * zoom, weight: strong ? .semibold : .regular)).foregroundStyle(color),
                         at: CGPoint(x: point.x + dx * zoom, y: point.y + dy * zoom), anchor: anchor)
        }
        func triangle(_ side: Double, _ ahead: Double, _ color: Color) {
            context.fill(Path { $0.addLines([at(0, 0), at(0, ahead), at(side, ahead)]); $0.closeSubpath() }, with: .color(color.opacity(0.18)))
        }
        func measure(_ ahead: Double, left: CGFloat, _ text: String, _ color: Color) {
            let near = CGPoint(x: at(0, 0).x - left * zoom, y: at(0, 0).y), far = CGPoint(x: near.x, y: at(0, ahead).y)
            line(near, far, color, 1.5)
            for end in [near, far] {
                line(CGPoint(x: end.x - 4 * zoom, y: end.y), CGPoint(x: end.x + 4 * zoom, y: end.y), color, 1.5)
            }
            label(text, CGPoint(x: near.x, y: (near.y + far.y) / 2), dx: -7, .trailing, color, strong: true)
        }

        let hole = at(offset, focal), point = at(x, depth)
        triangle(x, depth, TriangleInk.large)
        triangle(offset, focal, TriangleInk.small)
        line(at(0, 0), at(0, 870), Theme.tertiary, 1, dash: [4, 4])
        label(lang.t("camera axis", "eixo da câmera"), at(0, 870), dy: -4, .bottom, Theme.secondary)
        line(at(-12, focal), at(136, focal), Theme.secondary, 2)
        label(lang.t("glass", "vidro"), at(136, focal), dy: -4, .bottomTrailing, Theme.secondary)
        line(at(0, 0), point, Theme.text, 1.5)
        line(at(0, depth), point, TriangleInk.large, 3)
        line(at(0, focal), hole, TriangleInk.small, 4)
        for (spot, color) in [(at(0, 0), Theme.text), (hole, TriangleInk.small), (point, TriangleInk.large)] {
            context.fill(Path(ellipseIn: CGRect(x: spot.x - 4.5 * zoom, y: spot.y - 4.5 * zoom, width: 9 * zoom, height: 9 * zoom)), with: .color(color))
        }
        label(lang.t("eye", "olho"), at(0, 0), dy: 6, .top, Theme.text)
        label(lang.t("point", "ponto"), point, dx: 9, .leading, Theme.text)
        label("x = " + whole(x), at(x / 2, depth), dy: -5, .bottom, TriangleInk.large, strong: true)
        label(lang.t("offset", "afastamento"), hole, dx: 10, dy: 5, .topLeading, TriangleInk.small, strong: true)
        label("= " + whole(offset), hole, dx: 10, dy: 20, .topLeading, TriangleInk.small, strong: true)
        measure(focal, left: 14, "f = " + whole(focal), TriangleInk.small)
        measure(depth, left: 78, lang.t("depth\n", "profundidade\n") + "= " + whole(depth), TriangleInk.large)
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

/// A matriz da isométrica: em cima de cada coluna, a seta que ela descreve.
private struct IsoWeightsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    private let tints = [AxisPalette.x, AxisPalette.y, AxisPalette.z]

    var body: some View {
        let s = scale.figureScale
        HStack(spacing: 8) {
            VStack(spacing: 0) {
                Color.clear.frame(width: 1, height: 124 * s)
                rowName("u", "arrow.right")
                rowName("v", "arrow.down")
            }
            .fixedSize(horizontal: true, vertical: false)
            ForEach(CameraFigures.isoColumns.indices, id: \.self) { i in
                column(CameraFigures.isoColumns[i], tints[i])
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func rowName(_ name: String, _ symbol: String) -> some View {
        HStack(spacing: 4) {
            Text(name).font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
            FigureArrow(symbol: symbol)
        }
        .frame(height: 36 * scale.figureScale)
        .accessibilityHidden(true)
    }

    private func column(_ column: (axis: String, u: Double, v: Double), _ tint: Color) -> some View {
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 0) {
            Text(column.axis)
                .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
                .frame(height: 32 * s)
            Canvas { context, size in draw(&context, size, column, tint) }
                .frame(height: 91 * s)
            Rectangle().fill(tint.opacity(0.4)).frame(height: 1)
            ForEach([column.u, column.v].indices, id: \.self) { row in
                Text(weight([column.u, column.v][row]))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .frame(height: 36 * s)
            }
        }
        .frame(minWidth: 70, idealWidth: 118 * s, maxWidth: 118 * s)
        .background(tint.opacity(0.1), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.45)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Column \(column.axis): \(weight(column.u)) in u, \(weight(column.v)) in v",
                                   "Coluna \(column.axis): \(weight(column.u)) em u, \(weight(column.v)) em v"))
    }

    private func weight(_ value: Double) -> String {
        let size = switch abs(value) {
        case 0: "0"
        case 0.5: "1/2"
        case 1: "1"
        default: "√3/2"
        }
        return (value < 0 ? "−" : "") + size
    }

    /// A seta de comprimento 1 e, tracejado, quanto dela vai para o lado e quanto vai para baixo.
    private func draw(_ context: inout GraphicsContext, _ size: CGSize, _ column: (axis: String, u: Double, v: Double), _ tint: Color) {
        let s = scale.figureScale
        let length = min(60 * s, size.width * 0.62)
        let step = CGSize(width: column.u * length, height: column.v * length)
        let from = CGPoint(x: (size.width - step.width) / 2, y: (size.height - step.height) / 2)
        let to = CGPoint(x: from.x + step.width, y: from.y + step.height)
        let font = Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced)
        func letter(_ text: String, _ point: CGPoint) {
            context.draw(Text(text).font(font).foregroundStyle(Theme.secondary), at: point)
        }
        if step.width != 0 {
            let corner = CGPoint(x: to.x, y: from.y)
            context.stroke(Path { $0.addLines([from, corner, to]) }, with: .color(Theme.secondary), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            letter("u", CGPoint(x: (from.x + to.x) / 2, y: from.y - 9 * s))
        }
        letter("v", CGPoint(x: to.x + (step.width < 0 ? -9 : 9) * s, y: (from.y + to.y) / 2))
        let angle = atan2(step.height, step.width), head = 10 * s
        let neck = CGPoint(x: to.x - head * 0.8 * cos(angle), y: to.y - head * 0.8 * sin(angle))
        context.stroke(Path { $0.move(to: from); $0.addLine(to: neck) }, with: .color(tint), style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
        context.fill(Path {
            $0.move(to: to)
            for side in [-0.45, 0.45] { $0.addLine(to: CGPoint(x: to.x - head * cos(angle + side), y: to.y - head * sin(angle + side))) }
            $0.closeSubpath()
        }, with: .color(tint))
        context.fill(Path(ellipseIn: CGRect(x: from.x - 3 * s, y: from.y - 3 * s, width: 6 * s, height: 6 * s)), with: .color(Theme.secondary))
    }
}
