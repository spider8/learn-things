import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum BoxFigures: String, FigureGroup {
    case boxCorners = "box-corners"

    var body: some View {
        switch self {
        case .boxCorners: BoxCornersFigure()
        }
    }
}

/// The text's `box(2, 3, 5)`: the eight corners in pairs, or the order in which a face lists them.
private struct BoxCornersFigure: View {
    enum Mode { case pairs, direction }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView.isometric
    @State private var mode = Mode.pairs
    @State private var height = 5.0
    @State private var corner = 1
    @State private var face = 3
    @State private var reversed = false
    private let baseInk = TokenPalette.number, topInk = TokenPalette.identifier

    private var vertices: [[Double]] { FigureMath.boxVertices(2, 3, mode == .pairs ? height : 5) }

    /// The face's list as the learner left it, and its signed area on screen.
    private func ring(_ face: Int) -> [Int] {
        let ring = FigureMath.boxFaces[face]
        return reversed && face == self.face ? ring.reversed() : ring
    }

    private func area(_ face: Int) -> Double { StudyBox.areaOnScreen(face, view) * (reversed && face == self.face ? -1 : 1) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Show", "Mostrar"), selection: $mode, options: [
                (.pairs, lang.t("pairs of corners", "pares de cantos")), (.direction, lang.t("direction of the faces", "sentido das faces")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) { scene.frame(width: 260 * scale.figureScale); panel }
                VStack(spacing: 14) { scene; panel }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    // MARK: The box

    private var scene: some View {
        let label = mode == .pairs
            ? lang.t("The box of width 2, depth 3 and height \(lang.number(height)). Corner \(corner + 4) is above corner \(corner).",
                     "A caixa de largura 2, profundidade 3 e altura \(lang.number(height)). O canto \(corner + 4) fica em cima do canto \(corner).")
            : lang.t("The box with the outline of face \(codeList(ring(face).map(Double.init))) drawn as arrows: \(verdict(area(face))).",
                     "A caixa com o contorno da face \(codeList(ring(face).map(Double.init))) em setas: \(verdict(area(face))).")
        return OrbitScene(260, 290, view: $view, scale: 30, target: [1, 1.5, 2.5], label: label) { pen, lens, _ in draw(pen, lens) }
    }

    private func draw(_ pen: FigurePen, _ lens: OrbitLens) {
        let vertices = vertices, points = vertices.map(lens.point)
        let seen = StudyBox.normals.map { lens.facing($0) > 0 }
        for face in 0..<6 where seen[face] {
            let ink = mode == .pairs ? (face == 1 ? topInk : Theme.text) : Theme.text
            pen.fill(FigureMath.boxFaces[face].map { points[$0] }, ink.opacity(face == 1 && mode == .pairs ? 0.2 : 0.06))
        }
        if mode == .pairs { pen.fill(points[0..<4].map(\.self), baseInk.opacity(0.14)) }
        for a in 0..<8 {
            for b in a..<8 {
                let sides = FigureMath.boxFaces.indices.filter { FigureMath.boxFaces[$0].contains(a) && FigureMath.boxFaces[$0].contains(b) }
                guard a != b, sides.count == 2 else { continue }
                let front = sides.contains { seen[$0] }
                let ink = mode == .direction || (a < 4) != (b < 4) ? Theme.secondary : a < 4 ? baseInk : topInk
                pen.line([points[a], points[b]], front ? ink : Theme.tertiary, width: front ? 1.6 : 1.1, dash: front ? [] : [4, 4])
            }
        }
        if mode == .pairs {
            pen.arrow(points[corner], points[corner + 4], AxisPalette.z, width: 3.5)
        } else {
            let area = area(face), ink = tint(area), ring = ring(face)
            pen.fill(ring.map { points[$0] }, ink.opacity(0.2))
            for i in 0..<4 { pen.track(points[ring[i]], points[ring[(i + 1) % 4]], ink) }
        }
        for (i, p) in points.enumerated() {
            let isTop = i > 3, ink = mode == .direction ? (ring(face).contains(i) ? tint(area(face)) : Theme.secondary) : isTop ? topInk : baseInk
            pen.dot(p, ink, radius: mode == .pairs && i % 4 == corner ? 6 : 4)
            // Corners that land in the same place, at height zero or the top one, share the name,
            // as in the projector.
            let together = points.indices.filter { hypot(points[$0].x - p.x, points[$0].y - p.y) < Self.apart }
            guard together.first == i else { continue }
            let way = freeSide(together, points), shared = together.count > 1
            pen.text(together.map(String.init).joined(separator: "/"), CGPoint(x: p.x + way.x * (shared ? 20 : 15), y: p.y + way.y * 15), shared ? Theme.text : ink, strong: true)
        }
    }

    /// Closer than this, two corners' numbers would overlap.
    private static let apart: CGFloat = 8

    /// The middle of the largest gap between the edges leaving the corners: there the name doesn't
    /// land on any line.
    private func freeSide(_ corners: [Int], _ points: [CGPoint]) -> CGPoint {
        let ends = corners.flatMap { i -> [CGPoint] in
            let base = i / 4 * 4
            return [base + (i + 1) % 4, base + (i + 3) % 4, (i + 4) % 8].map { j in
                CGPoint(x: points[j].x - points[i].x, y: points[j].y - points[i].y)
            }
        }
        let angles = ends.filter { hypot($0.x, $0.y) >= Self.apart }.map { atan2($0.y, $0.x) }.sorted()
        guard let first = angles.first else { return CGPoint(x: 0, y: -1) }
        let gaps = angles.indices.map { ($0 + 1 < angles.count ? angles[$0 + 1] : first + 2 * .pi) - angles[$0] }
        let widest = gaps.indices.max { gaps[$0] < gaps[$1] - 1e-6 } ?? 0
        let middle = angles[widest] + gaps[widest] / 2
        return CGPoint(x: cos(middle), y: sin(middle))
    }

    // MARK: The panel

    @ViewBuilder private var panel: some View {
        // The two panels take the same place, so the box doesn't jump when the subject changes.
        ZStack {
            pairs.opacity(mode == .pairs ? 1 : 0).allowsHitTesting(mode == .pairs).accessibilityHidden(mode != .pairs)
            faces.opacity(mode == .direction ? 1 : 0).allowsHitTesting(mode == .direction).accessibilityHidden(mode != .direction)
        }
    }

    private var pairs: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { i in
                    row(chosen: i == corner, label: lang.t("Corners \(i) and \(i + 4)", "Cantos \(i) e \(i + 4)")) { corner = i } content: {
                        entry(i, baseInk)
                        FigureArrow()
                        entry(i + 4, topInk)
                    }
                }
            }
            FigureSlider(label: lang.t("Height", "Altura"), value: $height, range: 0...5, step: 0.5, text: lang.number(height))
        }
        .fixedSize()
    }

    private func entry(_ i: Int, _ ink: Color) -> some View {
        HStack(spacing: 7) {
            Text("\(i)").fontWeight(.bold).foregroundStyle(ink)
            ZStack(alignment: .leading) {
                Text("[0, 0, 4.5]").hidden()
                Text(codeList(FigureMath.boxVertices(2, 3, height)[i])).foregroundStyle(Theme.text)
            }
        }
    }

    private var faces: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                ForEach([1, 0, 3, 5, 4, 2], id: \.self) { i in
                    let area = area(i)
                    row(chosen: i == face, label: StudyBox.name(i, lang) + ", " + verdict(area)) { face = i; reversed = false } content: {
                        ZStack(alignment: .leading) {
                            ForEach(0..<6, id: \.self) { Text(StudyBox.name($0, lang)).hidden() }
                            Text(StudyBox.name(i, lang)).foregroundStyle(Theme.text)
                        }
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                        Text(codeList(ring(i).map(Double.init))).foregroundStyle(Theme.text)
                        ZStack(alignment: .leading) {
                            ForEach([1.0, -1, 0], id: \.self) { Text(verdict($0)).fontWeight(.semibold).hidden() }
                            Text(verdict(area)).foregroundStyle(tint(area)).fontWeight(.semibold)
                        }
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    }
                }
            }
            Toggle(lang.t("Reverse the list", "Inverter a lista"), isOn: $reversed).toggleStyle(.button).figureControls()
        }
        .fixedSize()
    }

    private func row(chosen: Bool, label: String, action: @escaping () -> Void, @ViewBuilder content: () -> some View) -> some View {
        Button(action: action) {
            HStack(spacing: 12) { content() }
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(accent.opacity(chosen ? 0.24 : 0.05), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func tint(_ area: Double) -> Color { area > 0 ? Theme.pass : area < 0 ? Theme.secondary : Theme.warn }

    private func verdict(_ area: Double) -> String {
        area > 0 ? lang.t("clockwise", "horário") : area < 0 ? lang.t("counterclockwise", "anti-horário") : lang.t("edge-on", "de perfil")
    }

    private var notes: [String] {
        [lang.t("Corner i + 4 is always right above corner i, and the difference between them is only the height.",
                "O canto i + 4 fica sempre bem em cima do canto i, e a diferença entre os dois é só a altura."),
         lang.t("**Clockwise**: you are seeing this face from outside the box.", "**Horário**: você está vendo esta face por fora da caixa."),
         lang.t("**Counterclockwise**: you are seeing this face from inside, through the box. Turn it until it flips.",
                "**Anti-horário**: você está vendo esta face por dentro, através da caixa. Gire até o sentido virar."),
         lang.t("**Edge-on**: the outline has collapsed into a line, right where the direction flips.",
                "**De perfil**: o contorno virou um risco, bem na passagem de um sentido para o outro."),
         lang.t("With the list reversed, the drawing says the opposite of the truth: the face would pass for one turned the other way.",
                "Com a lista invertida, o sentido diz o contrário da verdade: a face passaria por virada para o outro lado."),
         lang.t("With height 0, corner i + 4 is the same point as corner i: the box is a flat sheet.",
                "Com altura 0, o canto i + 4 é o mesmo ponto do canto i: a caixa vira uma folha.")]
    }

    private var note: String {
        guard mode == .direction else { return notes[height == 0 ? 5 : 0] }
        let area = area(face)
        if reversed, area != 0 { return notes[4] }
        return notes[area > 0 ? 1 : area < 0 ? 2 : 3]
    }
}
