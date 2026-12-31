import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum VolumeFigures: String, FigureGroup {
    case facingSign = "facing-sign"
    case lightAngle = "light-angle"
    case unitLength = "unit-length"

    var body: some View {
        switch self {
        case .facingSign: FacingSignFigure()
        case .lightAngle: LightAngleFigure()
        case .unitLength: UnitLengthFigure()
        }
    }
}

/// A face's three situations: its normal against the eye direction.
enum FacingCase: CaseIterable, Hashable {
    case top, base, edge

    var normal: [Double] {
        switch self {
        case .top: [0, 0, 6]
        case .base: [0, 0, -6]
        case .edge: [1, -1, 0]
        }
    }
}

private struct FacingSignFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var face = FacingCase.top
    private let eye = [1.0, 1, 1]

    private var value: Double { FigureMath.dot(face.normal, eye) }
    private var tint: Color { value > 0 ? Theme.pass : value < 0 ? Theme.fail : Theme.warn }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Face", "Face"), selection: $face, options: [
                (.top, lang.t("top", "tampo")), (.base, lang.t("base", "base")), (.edge, lang.t("edge-on", "de perfil")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) { scene; products.fixedSize() }
                VStack(spacing: 16) { scene; products }
            }
            LiveCode(["dot(\(codeList(face.normal)), [1, 1, 1]); // \(codeNumber(value))"], reserving: [["dot([0, 0, -6], [1, 1, 1]); // -6"]])
            FigureNote(verdict(value), color: tint, reserving: [6, -6, 0].map(verdict), lines: .center)
        }
    }

    private func verdict(_ value: Double) -> String {
        if value > 0 { return lang.t("Positive: the two arrows point to the same side. The face is drawn.", "Positivo: as duas setas apontam para o mesmo lado. A face é desenhada.") }
        if value < 0 { return lang.t("Negative: opposite sides. The face is turned away and is not drawn.", "Negativo: lados opostos. A face está de costas e não é desenhada.") }
        return lang.t("Zero: a right angle. The face would be a scratch.", "Zero: ângulo reto. A face viraria um risco.")
    }

    /// The cut through the plane of the two arrows: the angle drawn is the real one.
    private var scene: some View {
        let cosine = value / FigureMath.length(face.normal) / FigureMath.length(eye)
        let angle = acos(cosine) * 180 / .pi
        return FigureScene(270, 210, label: lang.t("The normal and the direction of the eye, \(Int(angle.rounded()))° apart.", "A normal e a direção do olho, a \(Int(angle.rounded()))° uma da outra.")) { pen in
            let center = CGPoint(x: 105, y: 105), eyeAngle = -20.0
            func at(_ degrees: Double, _ size: Double) -> CGPoint {
                let step = FigureMath.direction(degrees)
                return CGPoint(x: center.x + step[0] * size, y: center.y + step[1] * size)
            }
            let normal = eyeAngle - angle
            pen.line([at(normal + 90, 70), at(normal - 90, 70)], Theme.text, width: 6)
            pen.arc(center, radius: 34, from: eyeAngle, to: normal, Theme.secondary)
            pen.text("\(Int(angle.rounded()))°", at((eyeAngle + normal) / 2, 50), Theme.secondary, strong: true)
            pen.arrow(center, at(eyeAngle, 110), Theme.link, width: 3)
            pen.text(lang.t("eye", "olho"), at(eyeAngle, 118), Theme.link, anchor: .leading, strong: true)
            pen.arrow(center, at(normal, 80), tint, width: 3)
            pen.text("normal", at(normal, 93), tint, strong: true)
            pen.text(lang.t("face", "face"), at(normal - 90, 88), Theme.text, strong: true)
        }
    }

    private var products: some View {
        Grid(horizontalSpacing: 9, verticalSpacing: 7) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text("normal").foregroundStyle(tint).fixedSize()
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text(lang.t("eye", "olho")).foregroundStyle(Theme.link).fixedSize()
            }
            ForEach(0..<3, id: \.self) { i in
                GridRow {
                    Text(["X", "Y", "Z"][i]).fontWeight(.bold).foregroundStyle([AxisPalette.x, AxisPalette.y, AxisPalette.z][i])
                    number(face.normal[i])
                    Text("×").foregroundStyle(Theme.secondary)
                    number(eye[i])
                    Text("=").foregroundStyle(Theme.secondary)
                    number(face.normal[i] * eye[i])
                }
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            GridRow {
                Text(lang.t("sum", "soma")).foregroundStyle(Theme.secondary).gridCellColumns(5).gridColumnAlignment(.trailing)
                number(value).foregroundStyle(tint).fontWeight(.bold)
            }
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
        .foregroundStyle(Theme.text)
    }

    private func number(_ value: Double) -> some View {
        ZStack(alignment: .trailing) {
            Text("−6").hidden()
            Text(lang.number(value))
        }
    }
}

private struct LightAngleFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var angle = 60.0

    var body: some View {
        let light = [0, sin(FigureMath.radians(angle)), cos(FigureMath.radians(angle))]
        let cosine = FigureMath.dot([0, 0, 1], light)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Light", "Luz"), selection: $angle, options: [
                (0, lang.t("straight on", "de frente")), (60, lang.t("at 60°", "a 60°")), (90, lang.t("grazing", "de raspão")), (120, lang.t("behind", "por trás")),
            ])
            FigureScene(330, 248, label: lang.t(
                "A beam of width 1, \(Int(angle))° off the normal of the face. \(share(cosine))",
                "Um feixe de largura 1 a \(Int(angle))° da normal da face. \(share(cosine))")) { draw($0, cosine) }
            FigureSlider(label: lang.t("Angle", "Ângulo"), value: $angle, range: 0...140, step: 1, text: "\(Int(angle))°")
            LiveCode(["dot([0, 0, 1], \(codeList(light))); // \(codeNumber(cosine, 4))"], reserving: [["dot([0, 0, 1], [0, 0.866025, -0.866025]); // -0.7071"]])
        }
    }

    /// How much of the face a beam of width 1 covers, and what's left for each of its points.
    private func share(_ cosine: Double) -> String {
        guard cosine > 0.001 else { return lang.t("The beam covers nothing.", "O feixe não cobre nada.") }
        return lang.t("It covers \(lang.fixed(1 / cosine, 2)), and each point gets \(Int((cosine * 100).rounded()))%.",
                      "Ele cobre \(lang.fixed(1 / cosine, 2)), e cada ponto recebe \(Int((cosine * 100).rounded()))%.")
    }

    private func draw(_ pen: FigurePen, _ cosine: Double) {
        let center = CGPoint(x: 160, y: 146), half = 14.0, wide = 90.0
        let away = FigureMath.direction(angle - 90), across = FigureMath.direction(angle)
        func at(_ along: Double, _ side: Double = 0) -> CGPoint {
            CGPoint(x: center.x + away[0] * along + across[0] * side, y: center.y + away[1] * along + across[1] * side)
        }
        let lamp = at(112), reach = cosine > 0.001 ? half / cosine : .infinity
        // The beam always has the same width: tilted, its footprint grows until it leaves the face.
        if reach.isFinite {
            pen.inside([CGPoint(x: center.x - wide, y: 0), CGPoint(x: 330, y: 0), CGPoint(x: 330, y: center.y), CGPoint(x: center.x - wide, y: center.y)])
                .fill([CGPoint(x: center.x - reach, y: center.y), CGPoint(x: center.x + reach, y: center.y), at(112, half), at(112, -half)], TokenPalette.number.opacity(0.2))
        }
        let face = [CGPoint(x: center.x - wide, y: 146), CGPoint(x: center.x + wide, y: 146), CGPoint(x: center.x + wide, y: 160), CGPoint(x: center.x - wide, y: 160)]
        pen.fill(face, Color(hue: 0.63, saturation: 0.45, brightness: max(cosine, 0) * 0.97))
        pen.line(face, Theme.secondary, width: 1, closed: true)
        pen.text(lang.t("gets", "recebe"), CGPoint(x: 62, y: 144), Theme.secondary, anchor: .trailing)
        pen.text(cosine > 0.001 ? "\(Int((cosine * 100).rounded()))%" : "0%", CGPoint(x: 62, y: 160), Theme.text, anchor: .trailing, strong: true)
        if angle > 12 {
            pen.arc(center, radius: 30, from: -90, to: angle - 90, Theme.secondary)
            let middle = FigureMath.direction(angle / 2 - 90)
            pen.text("θ", CGPoint(x: center.x + middle[0] * 41, y: center.y + middle[1] * 41), Theme.secondary, strong: true)
        }
        pen.arrow(center, CGPoint(x: 160, y: 64), Theme.pass, width: 3)
        pen.text("normal", CGPoint(x: angle < 40 ? 142 : 168, y: 70), Theme.pass, anchor: angle < 40 ? .trailing : .leading, strong: true)
        pen.arrow(center, at(96), TokenPalette.number, width: 3)
        pen.dot(lamp, TokenPalette.number, radius: 9)
        pen.text(lang.t("light", "luz"), CGPoint(x: lamp.x + 15, y: lamp.y), TokenPalette.number, anchor: .leading, strong: true)
        guard reach.isFinite else { return }
        span(pen, at(70, -half), at(70, half), TokenPalette.number)
        pen.text("1", at(70, angle < 40 ? half + 9 : -half - 9), TokenPalette.number, strong: true)
        if reach <= wide {
            span(pen, CGPoint(x: center.x - reach, y: 170), CGPoint(x: center.x + reach, y: 170), Theme.text)
            pen.text("1/cos θ = \(lang.fixed(1 / cosine, 2))", CGPoint(x: center.x, y: 186), Theme.text, strong: true)
        } else {
            pen.text(lang.t("1/cos θ = \(lang.fixed(1 / cosine, 2)): wider than the face", "1/cos θ = \(lang.fixed(1 / cosine, 2)): sai da face"), CGPoint(x: center.x, y: 186), Theme.warn, strong: true)
        }
        pen.text("1 / \(lang.fixed(1 / cosine, 2)) = \(Int((cosine * 100).rounded()))%", CGPoint(x: center.x, y: 204), Theme.secondary)
    }

    /// A dimension line: the measurement between two points, with a tick at each end.
    private func span(_ pen: FigurePen, _ a: CGPoint, _ b: CGPoint, _ ink: Color) {
        let length = hypot(b.x - a.x, b.y - a.y), side = CGPoint(x: -(b.y - a.y) / length * 4, y: (b.x - a.x) / length * 4)
        pen.line([a, b], ink, width: 1.5)
        for p in [a, b] { pen.line([CGPoint(x: p.x - side.x, y: p.y - side.y), CGPoint(x: p.x + side.x, y: p.y + side.y)], ink, width: 1.5) }
    }
}

private struct UnitLengthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var vector = [3.0, 0, 4]
    @State private var grabbed = false

    var body: some View {
        let unit = FigureMath.normalize(vector), size = FigureMath.length(vector)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Arrow", "Seta"), selection: $vector, options: [[3, 0, 4], [1.5, 0, 2], [0, 0, 0]].map { ($0, codeList($0)) })
            FigureScene(280, 218, label: lang.t(
                "The arrow \(codeList(vector)), length \(lang.number(size, 3)), and its unit version \(codeList(unit, 3)).",
                "A seta \(codeList(vector)), de comprimento \(lang.number(size, 3)), e a versão unitária \(codeList(unit, 3))."), onDrag: drag, onRelease: { grabbed = false }) { pen in
                func at(_ v: [Double]) -> CGPoint { CGPoint(x: 90 + v[0] * 38, y: 160 - v[2] * 38) }
                pen.line([CGPoint(x: 90, y: 160), CGPoint(x: 250, y: 160)], AxisPalette.x, width: 1)
                pen.line([CGPoint(x: 90, y: 160), CGPoint(x: 90, y: 6)], AxisPalette.z, width: 1)
                pen.text("X", CGPoint(x: 256, y: 160), AxisPalette.x, anchor: .leading, strong: true)
                pen.text("Z", CGPoint(x: 82, y: 12), AxisPalette.z, anchor: .trailing, strong: true)
                pen.circle(at([0, 0, 0]), radius: 38, accent.opacity(0.6), width: 1, dash: [3, 3])
                pen.text(lang.t("length 1", "comprimento 1"), CGPoint(x: 90, y: 202), accent, anchor: .top)
                if size > 0 {
                    pen.arrow(at([0, 0, 0]), at(vector), Theme.secondary, width: 2)
                    let tip = at(vector), low = vector[2] < 0
                    if vector[0] >= 0 {
                        pen.text(lang.number(size, 3), CGPoint(x: tip.x + 9, y: tip.y), Theme.secondary, anchor: .leading, strong: true)
                    } else if size > 1 {
                        pen.text(lang.number(size, 3), CGPoint(x: max(tip.x, 18), y: tip.y + (low ? 8 : -9)), Theme.secondary, anchor: low ? .top : .bottom, strong: true)
                    }
                    pen.arrow(at([0, 0, 0]), at(unit), accent, width: 4)
                    pen.dot(at(vector), Theme.secondary, radius: 6)
                    pen.dot(at(vector), Theme.panel, radius: 2.5)
                } else {
                    pen.dot(at([0, 0, 0]), Theme.warn, radius: 6)
                }
            }
            .pointerStyle(grabbed ? .grabActive : .grabIdle)
            LiveCode(["normalize(\(codeList(vector))); // \(codeList(unit, 3))"], reserving: [["normalize([-1.5, 0, -0.5]); // [-0.949, 0, -0.316]"]])
            FigureNote(note(size), reserving: [5.385, 0.5, 0].map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    /// In halves, so the calculation's numbers stay short.
    private func drag(_ spot: CGPoint) {
        grabbed = true
        func snap(_ value: Double) -> Double { (value * 2).rounded() / 2 }
        vector = [min(4, max(-2, snap((spot.x - 90) / 38))), 0, min(4, max(-1, snap((160 - spot.y) / 38)))]
    }

    private func note(_ size: Double) -> String {
        if size > 0, size < 1 {
            return lang.t("Divided by \(lang.number(size, 3)), the arrow grows to length 1. This close to the origin, a small step turns it a lot.",
                          "Dividida por \(lang.number(size, 3)), a seta cresce até o comprimento 1. Tão perto da origem, um passo pequeno a gira muito.")
        }
        return size > 0
            ? lang.t("Each component divided by \(lang.number(size, 3)): same direction, length 1.", "Cada componente dividido por \(lang.number(size, 3)): mesma direção, comprimento 1.")
            : lang.t("No direction to keep: the arrow comes back as it was.", "Não há direção para guardar: a seta volta como veio.")
    }
}
