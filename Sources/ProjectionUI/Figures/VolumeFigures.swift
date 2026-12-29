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

/// As três situações de uma face: a normal dela contra a direção do olho.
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

    /// O corte pelo plano das duas setas: o ângulo desenhado é o de verdade.
    private var scene: some View {
        let cosine = value / FigureMath.length(face.normal) / FigureMath.length(eye)
        let angle = acos(cosine) * 180 / .pi
        return FigureScene(270, 210, label: lang.t("The normal and the direction of the eye, \(Int(angle.rounded())) degrees apart.", "A normal e a direção do olho, a \(Int(angle.rounded())) graus uma da outra.")) { pen in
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
                Text("normal").foregroundStyle(tint)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text(lang.t("eye", "olho")).foregroundStyle(Theme.link)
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
            FigureScene(380, 226, label: lang.t(
                "A face lit from \(Int(angle)) degrees off its normal: cosine \(lang.number(cosine, 2)).",
                "Uma face iluminada a \(Int(angle)) graus da normal: cosseno \(lang.number(cosine, 2)).")) { draw($0, cosine) }
            FigureSlider(label: lang.t("Angle", "Ângulo"), value: $angle, range: 0...140, step: 1, text: "\(Int(angle))°")
            LiveCode(["dot([0, 0, 1], \(codeList(light))); // \(codeNumber(cosine, 4))"], reserving: [["dot([0, 0, 1], [0, 0.866025, -0.866025]); // -0.7071"]])
        }
    }

    private func draw(_ pen: FigurePen, _ cosine: Double) {
        let center = CGPoint(x: 160, y: 142), lit = max(cosine, 0)
        let away = FigureMath.direction(angle - 90)
        func toward(_ size: Double, from p: CGPoint = CGPoint(x: 160, y: 142)) -> CGPoint { CGPoint(x: p.x + away[0] * size, y: p.y + away[1] * size) }
        let lamp = toward(112)
        // O feixe tem sempre a mesma largura: inclinado, ele se espalha por mais face.
        if cosine > 0.05 {
            let reach = min(14 / cosine, 85)
            pen.fill([CGPoint(x: center.x - reach, y: center.y), CGPoint(x: center.x + reach, y: center.y),
                      CGPoint(x: lamp.x + 14 * cos(FigureMath.radians(angle)), y: lamp.y + 14 * sin(FigureMath.radians(angle))),
                      CGPoint(x: lamp.x - 14 * cos(FigureMath.radians(angle)), y: lamp.y - 14 * sin(FigureMath.radians(angle)))], TokenPalette.number.opacity(0.2))
        }
        let face = [CGPoint(x: 70, y: 142), CGPoint(x: 250, y: 142), CGPoint(x: 250, y: 156), CGPoint(x: 70, y: 156)]
        pen.fill(face, Color(hue: 0.63, saturation: 0.45, brightness: lit * 0.97))
        pen.line(face, Theme.secondary, width: 1, closed: true)
        pen.arrow(center, CGPoint(x: 160, y: 60), Theme.pass, width: 3)
        pen.text("normal", CGPoint(x: angle < 40 ? 152 : 168, y: 66), Theme.pass, anchor: angle < 40 ? .trailing : .leading, strong: true)
        pen.arrow(center, toward(96), TokenPalette.number, width: 3)
        pen.dot(lamp, TokenPalette.number, radius: 9)
        pen.text(lang.t("light", "luz"), CGPoint(x: lamp.x + 15, y: lamp.y), TokenPalette.number, anchor: .leading, strong: true)
        if angle > 12 {
            pen.arc(center, radius: 30, from: -90, to: angle - 90, Theme.secondary)
        }
        pen.text(lang.t("face: ", "face: ") + (lit == 0 ? lang.t("no light", "sem luz") : "\(Int((lit * 100).rounded()))%"), CGPoint(x: 72, y: 162), Theme.text, anchor: .topLeading, strong: true)
    }
}

private struct UnitLengthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var vector = [3.0, 0, 4]

    var body: some View {
        let unit = FigureMath.normalize(vector), size = FigureMath.length(vector)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Arrow", "Seta"), selection: $vector, options: [[3, 0, 4], [1.5, 0, 2], [0, 0, 0]].map { ($0, codeList($0)) })
            FigureScene(280, 218, label: lang.t(
                "The arrow \(codeList(vector)), length \(lang.number(size)), and its unit version \(codeList(unit)).",
                "A seta \(codeList(vector)), de comprimento \(lang.number(size)), e a versão unitária \(codeList(unit)).")) { pen in
                func at(_ v: [Double]) -> CGPoint { CGPoint(x: 90 + v[0] * 38, y: 160 - v[2] * 38) }
                pen.line([CGPoint(x: 90, y: 160), CGPoint(x: 250, y: 160)], AxisPalette.x, width: 1)
                pen.line([CGPoint(x: 90, y: 160), CGPoint(x: 90, y: 6)], AxisPalette.z, width: 1)
                pen.text("X", CGPoint(x: 256, y: 160), AxisPalette.x, anchor: .leading, strong: true)
                pen.text("Z", CGPoint(x: 82, y: 12), AxisPalette.z, anchor: .trailing, strong: true)
                pen.circle(at([0, 0, 0]), radius: 38, accent.opacity(0.6), width: 1, dash: [3, 3])
                pen.text(lang.t("length 1", "comprimento 1"), CGPoint(x: 90, y: 202), accent, anchor: .top)
                if size > 0 {
                    pen.arrow(at([0, 0, 0]), at(vector), Theme.secondary, width: 2)
                    pen.text(lang.number(size), CGPoint(x: at(vector).x + 8, y: at(vector).y), Theme.secondary, anchor: .leading, strong: true)
                    pen.arrow(at([0, 0, 0]), at(unit), accent, width: 4)
                } else {
                    pen.dot(at([0, 0, 0]), Theme.warn, radius: 6)
                }
            }
            LiveCode(["normalize(\(codeList(vector))); // \(codeList(unit))"], reserving: [["normalize([1.5, 0, 2]); // [0.6, 0, 0.8]"]])
            FigureNote(note(size), reserving: [5, 0].map(note), lines: .center)
        }
    }

    private func note(_ size: Double) -> String {
        size > 0
            ? lang.t("Each component divided by \(lang.number(size)): same direction, length 1.", "Cada componente dividido por \(lang.number(size)): mesma direção, comprimento 1.")
            : lang.t("No direction to keep: the arrow comes back as it was.", "Não há direção para guardar: a seta volta como veio.")
    }
}
