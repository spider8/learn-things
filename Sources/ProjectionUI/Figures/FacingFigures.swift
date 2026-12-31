import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum FacingFigures: String, FigureGroup {
    case facingOrbit = "facing-orbit"

    var body: some View {
        switch self {
        case .facingOrbit: FacingOrbitFigure()
        }
    }
}

/// The `box(2, 3, 5)` of the text's examples, with what is computed for each face.
enum StudyBox {
    static let vertices = FigureMath.boxVertices(2, 3, 5)
    static let rings = FigureMath.boxFaces.map { $0.map { vertices[$0] } }
    static let normals = rings.map { FigureMath.faceNormal($0[0], $0[1], $0[2]) }

    static func name(_ face: Int, _ lang: AppLanguage) -> String {
        switch face {
        case 0: lang.t("base", "base")
        case 1: lang.t("top", "tampo")
        default: lang.t("wall ", "parede ") + ["y = 0", "x = 2", "y = 3", "x = 0"][face - 2]
        }
    }

    /// The short name, for the drawing.
    static func tag(_ face: Int, _ lang: AppLanguage) -> String {
        face < 2 ? name(face, lang) : ["y = 0", "x = 2", "y = 3", "x = 0"][face - 2]
    }

    /// The middle of the face.
    static func center(_ face: Int) -> [Double] { FigureMath.scale(FigureMath.add(rings[face][0], rings[face][2]), 0.5) }

    /// The signed area of the face in the drawing, on a camera at scale 1.
    static func areaOnScreen(_ face: Int, _ view: OrbitView) -> Double {
        let lens = OrbitLens(view, scale: 1, middle: .zero)
        let area = FigureMath.signedArea(rings[face].map { let p = lens.point($0); return [p.x, p.y] })
        return abs(area) < 1e-9 ? 0 : area
    }

    static func product(_ face: Int, _ view: OrbitView) -> Double {
        OrbitLens(view, scale: 1, middle: .zero).facing(normals[face])
    }
}

/// The box with the six normals: rotating the view flips the sign of each face's product the
/// instant it disappears.
private struct FacingOrbitFigure: View {
    enum Measure { case product, area }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView.isometric
    @State private var measure = Measure.product

    private var values: [Double] {
        (0..<6).map { measure == .product ? StudyBox.product($0, view) : StudyBox.areaOnScreen($0, view) }
    }

    var body: some View {
        let values = values
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Column", "Coluna"), selection: $measure, options: [
                (.product, lang.t("dot product with the eye", "produto escalar com o olho")), (.area, lang.t("area on screen", "área na tela")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { scene(values).frame(width: 290 * scale.figureScale); table(values) }
                VStack(spacing: 14) { scene(values); table(values) }
            }
            FigureNote(note(values), reserving: [[1, -1, 1, 1, -1, -1], [1, -1, 1, -1, 0, 0], [1, -1, 0, 0, 0, 0]].map(note), lines: .center)
                .frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    private func scene(_ values: [Double]) -> some View {
        let seen = values.indices.filter { values[$0] > 0 }.map { StudyBox.name($0, lang) }.joined(separator: ", ")
        return OrbitScene(290, 288, view: $view, scale: 28, target: [1, 1.5, 2.5], label: lang.t(
            "The box from azimuth \(Int(view.azimuth)), elevation \(Int(view.elevation)). Facing you: \(seen).",
            "A caixa vista do azimute \(Int(view.azimuth)), elevação \(Int(view.elevation)). De frente: \(seen).")) { pen, lens, _ in draw(pen, lens) }
    }

    private func draw(_ pen: FigurePen, _ lens: OrbitLens) {
        let products = StudyBox.normals.map(lens.facing)
        func normal(_ face: Int, _ ink: Color) {
            let from = StudyBox.center(face), step = FigureMath.scale(FigureMath.normalize(StudyBox.normals[face]), 1.8)
            let a = lens.point(from), b = lens.point(FigureMath.add(from, step)), length = hypot(b.x - a.x, b.y - a.y)
            pen.arrow(a, b, ink, width: 2.5)
            pen.dot(a, ink, radius: 2.5)
            guard length > 9 else { return }
            let away = CGPoint(x: (b.x - a.x) / length, y: (b.y - a.y) / length)
            pen.text(StudyBox.tag(face, lang), CGPoint(x: b.x + away.x * 8, y: b.y + away.y * 9), ink,
                     anchor: UnitPoint(x: 0.5 - away.x * 0.5, y: 0.5 - away.y * 0.5), strong: true)
        }
        for face in products.indices where products[face] < 0 { normal(face, Theme.tertiary) }
        for face in products.indices where products[face] > 0 { pen.face(StudyBox.rings[face], lens, accent) }
        for face in products.indices where products[face] <= 0 {
            pen.line(StudyBox.rings[face].map(lens.point), Theme.text.opacity(0.35), width: 1, dash: [3, 4], closed: true)
        }
        for face in products.indices where products[face] == 0 { normal(face, Theme.warn) }
        for face in products.indices where products[face] > 0 { normal(face, Theme.pass) }
    }

    private func table(_ values: [Double]) -> some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                head(lang.t("face", "face"), .leading)
                head("normal", .leading)
                head(measure == .product ? lang.t("product", "produto") : lang.t("area", "área"), .trailing)
                head("", .leading)
            }
            ForEach([1, 0, 3, 5, 4, 2], id: \.self) { face in
                let value = values[face], ink = value > 0 ? Theme.pass : value < 0 ? Theme.secondary : Theme.warn
                GridRow {
                    Text(StudyBox.name(face, lang)).foregroundStyle(value > 0 ? Theme.text : Theme.secondary).fontWeight(.medium)
                        .pad(.leading)
                    Text(codeList(StudyBox.normals[face])).font(mono).foregroundStyle(value > 0 ? Theme.text : Theme.secondary).pad(.leading)
                    ZStack(alignment: .trailing) {
                        Text("−8,888").hidden()
                        Text(lang.fixed(value, 3)).foregroundStyle(ink).fontWeight(.semibold)
                    }
                    .font(mono)
                    .pad(.trailing)
                    ZStack(alignment: .leading) {
                        ForEach([1.0, -1, 0], id: \.self) { Text(verdict($0)).hidden() }
                        Text(verdict(value)).foregroundStyle(ink)
                    }
                    .pad(.leading)
                }
                .background(value > 0 ? Theme.pass.opacity(0.13) : .clear)
                .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .fixedSize()
        .clipShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    private var mono: Font { Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced) }

    private func head(_ text: String, _ side: Alignment) -> some View {
        Text(text).foregroundStyle(Theme.secondary).fontWeight(.semibold).pad(side)
    }

    private func verdict(_ value: Double) -> String {
        value > 0 ? lang.t("facing", "de frente") : value < 0 ? lang.t("turned away", "de costas") : lang.t("edge-on", "de perfil")
    }

    private func note(_ values: [Double]) -> String {
        let facing = values.filter { $0 > 0 }.count, edge = values.filter { $0 == 0 }.count
        let count = lang.t("**\(facing) of 6** faces turned toward you.", facing == 1 ? "**1 de 6** faces de frente." : "**\(facing) de 6** faces de frente.")
        let rest = edge == 0
            ? lang.t("Opposite faces always have opposite signs, so there are never more than three.", "Faces opostas têm sempre sinais opostos, por isso nunca passam de três.")
            : lang.t("\(edge) are edge-on: the product is zero, and none of them is drawn.", "\(edge) estão de perfil: o produto é zero, e nenhuma delas é desenhada.")
        return count + " " + rest
    }
}

private extension View {
    func pad(_ side: Alignment) -> some View {
        padding(.horizontal, 7).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: side)
    }
}
