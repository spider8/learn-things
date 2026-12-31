import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TiltFigures: String, FigureGroup {
    case unitDirection = "unit-direction"
    case squareCorners = "square-corners"

    var body: some View {
        switch self {
        case .unitDirection: UnitDirectionFigure()
        case .squareCorners: SquareCornersFigure()
        }
    }
}

/// The step of length 1 on a circle: how far it goes sideways is the cosine, how far it goes down
/// is the sine.
private struct UnitDirectionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var angle = 30.0
    private let axes: [(name: String, angle: Double, tint: Color)] = [("X", 30, AxisPalette.x), ("Y", 150, AxisPalette.y), ("Z", -90, AxisPalette.z)]
    private let center = CGPoint(x: 170, y: 132), radius = 104.0
    private let cosine = TokenPalette.number, sine = TokenPalette.op

    var body: some View {
        let step = FigureMath.direction(angle)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Axis", "Eixo"), selection: $angle, options: axes.map { ($0.angle, "\($0.name)  \(lang.number($0.angle))°") })
            FigureScene(340, 264, label: lang.t(
                "A step of length 1 at \(Int(angle))°: cosine \(lang.number(step[0], 3)), sine \(lang.number(step[1], 3)).",
                "Um passo de comprimento 1 a \(Int(angle))°: cosseno \(lang.number(step[0], 3)), seno \(lang.number(step[1], 3))."), onDrag: { spot in
                    angle = (atan2(spot.y - center.y, spot.x - center.x) * 180 / .pi).rounded()
                }) { draw($0, step) }
            FigureSlider(label: lang.t("Angle", "Ângulo"), value: $angle, range: -180...180, step: 1, text: lang.number(angle) + "°")
            LiveCode(["direction(\(codeNumber(angle))); // \(codeList(step))"], reserving: [["direction(-150); // [-0.866025, -0.866025]"]])
            FigureNote(way(step), reserving: [lang.t("0.866 left and 0.866 down", "0,866 para a esquerda e 0,866 para baixo")], lines: .center)
        }
    }

    private func way(_ step: [Double]) -> String {
        func size(_ value: Double) -> String { abs(value).formatted(.number.locale(lang.locale).precision(.fractionLength(0...3))) }
        var parts: [String] = []
        if abs(step[0]) > 1e-6 { parts.append(size(step[0]) + (step[0] > 0 ? lang.t(" right", " para a direita") : lang.t(" left", " para a esquerda"))) }
        if abs(step[1]) > 1e-6 { parts.append(size(step[1]) + (step[1] > 0 ? lang.t(" down", " para baixo") : lang.t(" up", " para cima"))) }
        return parts.joined(separator: lang.t(" and ", " e "))
    }

    private func draw(_ pen: FigurePen, _ step: [Double]) {
        func at(_ v: [Double], _ size: Double = 1) -> CGPoint { CGPoint(x: center.x + v[0] * radius * size, y: center.y + v[1] * radius * size) }
        pen.circle(center, radius: radius, Theme.tertiary, width: 1, fill: Theme.fill)
        pen.line([at([-1.12, 0]), at([1.12, 0])], Theme.tertiary, width: 1)
        pen.line([at([0, -1.12]), at([0, 1.12])], Theme.tertiary, width: 1)
        for axis in axes where axis.angle != angle {
            pen.arrow(center, at(FigureMath.direction(axis.angle)), axis.tint.opacity(0.35), width: 2)
            pen.text(axis.name, at(FigureMath.direction(axis.angle), 1.13), axis.tint, strong: true)
        }
        let tip = at(step), foot = CGPoint(x: tip.x, y: center.y)
        pen.fill([center, foot, tip], accent.opacity(0.12))
        pen.arc(center, radius: 26, from: 0, to: angle, Theme.secondary)
        pen.line([center, foot], cosine, width: 4)
        pen.line([foot, tip], sine, width: 4)
        let axis = axes.first { $0.angle == angle }
        pen.arrow(center, tip, axis?.tint ?? accent, width: 3)
        if let axis { pen.text(axis.name, at(step, 1.13), axis.tint, strong: true) }
        let below = step[1] <= 0
        if abs(step[0]) > 0.3 { pen.text(lang.t("cosine", "cosseno"), CGPoint(x: (center.x + foot.x) / 2, y: center.y + (below ? 5 : -5)), cosine, anchor: below ? .top : .bottom, strong: true) }
        if abs(step[1]) > 0.18 { pen.text(lang.t("sine", "seno"), CGPoint(x: foot.x + (step[0] >= 0 ? 7 : -7), y: (foot.y + tip.y) / 2), sine, anchor: step[0] >= 0 ? .leading : .trailing, strong: true) }
    }
}

/// The same square seen from above and in isometric.
private struct SquareCornersFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var corner = 1

    var body: some View {
        let point = FigureMath.square(100)[corner]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Corner", "Canto"), selection: $corner, options: (0..<4).map { ($0, lang.t("corner ", "canto ") + "\($0)") })
            FigureScene(424, 196, label: lang.t(
                "The square seen from above and in the isometric. Corner \(corner) is \(codeList(point)) in the world.",
                "O quadrado visto de cima e na isométrica. O canto \(corner) é \(codeList(point)) no mundo."), draw: draw)
            LiveCode(["square(100)[\(corner)]; // \(codeList(point))", "projectIso(\(codeList(point))); // \(codeList(FigureMath.iso(point), 1))"],
                     reserving: [["projectIso([100, 100, 0]); // [-86.6, 50]"]])
        }
    }

    private func draw(_ pen: FigurePen) {
        let square = FigureMath.square(100)
        let plan = square.map { CGPoint(x: 52 + $0[0], y: 52 + $0[1]) }
        let iso = square.map { p in let q = FigureMath.iso(p); return CGPoint(x: 311 + q[0], y: 52 + q[1]) }
        for (title, middle, points, x, y) in [
            (lang.t("from above", "visto de cima"), 102.0, plan, CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 1)),
            (lang.t("isometric", "isométrica"), 311.0, iso, CGPoint(x: 0.866, y: 0.5), CGPoint(x: -0.866, y: 0.5)),
        ] {
            pen.text(title, CGPoint(x: middle, y: 8))
            pen.fill(points, Theme.text.opacity(0.07))
            for i in 0..<4 { pen.line([points[i], points[(i + 1) % 4]], i.isMultiple(of: 2) ? AxisPalette.x : AxisPalette.y, width: 2.5) }
            let center = CGPoint(x: (points[0].x + points[2].x) / 2, y: (points[0].y + points[2].y) / 2)
            pen.text("X", CGPoint(x: points[0].x + 50 * x.x - 12 * y.x, y: points[0].y + 50 * x.y - 12 * y.y), AxisPalette.x, strong: true)
            pen.text("Y", CGPoint(x: points[0].x + 50 * y.x - 12 * x.x, y: points[0].y + 50 * y.y - 12 * x.y), AxisPalette.y, strong: true)
            for (i, p) in points.enumerated() {
                let chosen = i == corner, away = hypot(p.x - center.x, p.y - center.y)
                pen.dot(p, chosen ? Theme.link : Theme.text, radius: chosen ? 7 : 4)
                pen.text("\(i)", CGPoint(x: p.x + (p.x - center.x) / away * 17, y: p.y + (p.y - center.y) / away * 17), chosen ? Theme.link : Theme.text, strong: true)
            }
        }
        pen.arrow(CGPoint(x: 178, y: 102), CGPoint(x: 198, y: 102), Theme.tertiary, width: 2)
    }
}
