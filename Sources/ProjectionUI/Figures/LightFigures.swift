import LearnCore
import LearnUI
import SwiftUI

enum LightFigures: String, FigureGroup {
    case lambertOrbit = "lambert-orbit"

    var body: some View {
        switch self {
        case .lambertOrbit: LambertOrbitFigure()
        }
    }
}

/// A cube and the five faces of it that a camera above the floor can see.
enum LitBox {
    static let vertices = FigureMath.boxVertices(60, 60, 60)
    static let rings = FigureMath.boxFaces.dropFirst().map { $0.map { vertices[$0] } }
    static let normals = rings.map { FigureMath.faceNormal($0[0], $0[1], $0[2]) }
    /// The faces in table order: the lid and the walls facing X, Y, −X and −Y.
    static let order = [0, 2, 3, 4, 1]
    static let paint = [126.0, 151, 242]

    /// The light's direction for a lamp at that orbit and height: that of the eye of a camera in
    /// the same place.
    static func toLight(_ lamp: OrbitView) -> [Double] { FigureMath.scale(FigureMath.cameraBasis(lamp.azimuth, lamp.elevation).forward, -1) }

    static func cosine(_ face: Int, _ lamp: OrbitView) -> Double {
        let value = FigureMath.dot(FigureMath.normalize(normals[face]), toLight(lamp))
        return abs(value) < 1e-9 ? 0 : value
    }

    static func tone(_ face: Int, _ lamp: OrbitView, ambient: Double) -> Double {
        FigureMath.shade(normals[face], toLight: toLight(lamp), ambient: ambient)
    }

    static func color(_ tone: Double) -> Color { Color(red: paint[0] * tone / 255, green: paint[1] * tone / 255, blue: paint[2] * tone / 255) }
}

/// A box painted by the chapter's calculation. Dragging rotates the view or the light, and the
/// table shows which of the two changes the tones.
private struct LambertOrbitFigure: View {
    enum Hold { case view, lamp }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hold = Hold.view
    @State private var view = OrbitView.isometric
    @State private var lamp = OrbitView(azimuth: 0, elevation: 50)
    @State private var ambient = 0.35
    @State private var grabbed: (spot: CGPoint, view: OrbitView, lamp: OrbitView)?

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Dragging turns", "O arrasto gira"), selection: $hold, options: [
                (.view, lang.t("turn the view", "girar a vista")), (.lamp, lang.t("turn the light", "girar a luz")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { scene.frame(width: 226 * scale.figureScale); table }
                VStack(spacing: 14) { scene; table }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                pair(FigureSlider(label: lang.t("View, orbit", "Vista, órbita"), value: $view.azimuth, range: -180...180, step: 5, text: lang.number(view.azimuth, 0) + "°"),
                     FigureSlider(label: lang.t("elevation", "elevação"), value: $view.elevation, range: 0...90, step: 5, text: lang.number(view.elevation, 1) + "°"))
                pair(FigureSlider(label: lang.t("Light, orbit", "Luz, órbita"), value: $lamp.azimuth, range: -180...180, step: 5, text: lang.number(lamp.azimuth, 0) + "°"),
                     FigureSlider(label: lang.t("elevation", "elevação"), value: $lamp.elevation, range: 0...90, step: 5, text: lang.number(lamp.elevation, 1) + "°"))
                FigureSlider(label: lang.t("Ambient", "Ambiente"), value: $ambient, range: 0...1, step: 0.05, text: lang.number(ambient))
            }
        }
    }

    private func pair(_ a: some View, _ b: some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { a; b }
            VStack(spacing: 6) { a; b }
        }
    }

    private var scene: some View {
        FigureScene(226, 226, label: lang.t(
            "A box lit from orbit \(lang.number(lamp.azimuth, 0))°, elevation \(lang.number(lamp.elevation, 0))°. Tone of the top: \(lang.fixed(LitBox.tone(0, lamp, ambient: ambient), 3)).",
            "Uma caixa com a luz na órbita \(lang.number(lamp.azimuth, 0))°, elevação \(lang.number(lamp.elevation, 0))°. Tom do tampo: \(lang.fixed(LitBox.tone(0, lamp, ambient: ambient), 3))."),
            onDrag: drag, onRelease: { grabbed = nil }, draw: draw)
            .pointerStyle(grabbed == nil ? .grabIdle : .grabActive)
    }

    /// The box follows the hand; so does the lamp, which is on this side of the box.
    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, view, lamp)
        grabbed = start
        let way = CGSize(width: spot.x - start.spot.x, height: spot.y - start.spot.y)
        switch hold {
        case .view: view = start.view.turned(by: way)
        case .lamp: lamp = start.lamp.turned(by: CGSize(width: -way.width, height: -way.height))
        }
    }

    private func draw(_ pen: FigurePen) {
        let lens = OrbitLens(view, target: [30, 30, 30], scale: 1.35, middle: CGPoint(x: 113, y: 138))
        let from = [30.0, 30, 60], sun = lens.point(FigureMath.add(from, FigureMath.scale(LitBox.toLight(lamp), 58))), base = lens.point(from)
        for face in LitBox.normals.indices where lens.facing(LitBox.normals[face]) > 0 {
            let ring = LitBox.rings[face].map(lens.point)
            pen.fill(ring, LitBox.color(LitBox.tone(face, lamp, ambient: ambient)))
            pen.line(ring, Theme.text.opacity(0.45), width: 1, closed: true)
        }
        pen.arrow(base, sun, TokenPalette.number, width: 3)
        pen.dot(base, TokenPalette.number, radius: 3)
        pen.dot(sun, TokenPalette.number, radius: 8)
        let left = sun.x < base.x
        pen.text(lang.t("light", "luz"), CGPoint(x: sun.x + (left ? -13 : 13), y: sun.y), TokenPalette.number, anchor: left ? .trailing : .leading, strong: true)
    }

    private var table: some View {
        let toEye = OrbitLens(view, scale: 1, middle: .zero)
        return Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                cell("", .leading)
                cell(lang.t("face", "face"), .leading)
                cell(lang.t("cosine", "cosseno"), .trailing)
                cell(lang.t("tone", "tom"), .trailing)
                cell("", .leading)
            }
            .foregroundStyle(Theme.secondary)
            .fontWeight(.medium)
            ForEach(LitBox.order, id: \.self) { face in
                let seen = toEye.facing(LitBox.normals[face]) > 0, tone = LitBox.tone(face, lamp, ambient: ambient)
                GridRow {
                    Image(systemName: seen ? "eye" : "eye.slash").foregroundStyle(seen ? Theme.text : Theme.tertiary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 7)
                    cell(name(face), .leading).fontWeight(.medium)
                    cell(lang.fixed(LitBox.cosine(face, lamp), 3), .trailing, reserving: "−0,888").monospacedDigit()
                    cell(lang.fixed(tone, 3), .trailing, reserving: "0,888").monospacedDigit().fontWeight(.semibold)
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(LitBox.color(tone))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.hairline))
                        .frame(width: 24 * scale.figureScale, height: 16 * scale.figureScale)
                        .padding(.horizontal, 7)
                        .frame(maxHeight: .infinity)
                }
                .foregroundStyle(seen ? Theme.text : Theme.secondary)
                .background(seen ? TokenPalette.identifier.opacity(0.14) : .clear)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(name(face)), \(lang.fixed(LitBox.cosine(face, lamp), 3)), \(lang.fixed(tone, 3)), " + (seen ? lang.t("in view", "à vista") : lang.t("out of view", "fora da vista")))
            }
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .fixedSize()
        .clipShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    private func cell(_ text: String, _ side: Alignment, reserving longest: String = "") -> some View {
        ZStack(alignment: side) {
            Text(longest).hidden()
            Text(text)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: side)
    }

    private func name(_ face: Int) -> String {
        [lang.t("top", "tampo"), lang.t("wall −Y", "parede −Y"), lang.t("wall X", "parede X"), lang.t("wall Y", "parede Y"), lang.t("wall −X", "parede −X")][face]
    }

    private var notes: [String] {
        let top = "\(lang.number(ambient)) + \(lang.number(1 - ambient)) × \(lang.fixed(LitBox.cosine(0, lamp), 3)) = \(lang.fixed(LitBox.tone(0, lamp, ambient: ambient), 3))"
        return [lang.t("Turn the view: the lit rows change, and no number does. The eye is not part of the calculation.",
                       "Gire a vista: as linhas acesas trocam, e nenhum número muda. O olho não entra na conta."),
                lang.t("The top only depends on the elevation of the light: \(top).",
                       "O tampo só depende da elevação da luz: \(top)."),
                lang.t("With ambient 1 every face has the same tone: the silhouette again.",
                       "Com ambiente 1 toda face tem o mesmo tom: a silhueta de novo."),
                lang.t("Light straight above: the walls get only the ambient share.",
                       "Luz a pino: as paredes ficam só com a parcela ambiente.")]
    }

    private var note: String { notes[ambient == 1 ? 2 : lamp.elevation == 90 ? 3 : hold == .view ? 0 : 1] }
}
