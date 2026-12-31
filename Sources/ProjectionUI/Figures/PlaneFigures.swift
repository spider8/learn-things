import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PlaneFigures: String, FigureGroup {
    case fitViewBox = "fit-viewbox"
    case stepVector = "step-vector"
    case squaresOnSides = "squares-on-sides"
    case lerpPoint = "lerp-point"

    var body: some View {
        switch self {
        case .fitViewBox: FitViewBoxFigure()
        case .stepVector: StepVectorFigure()
        case .squaresOnSides: SquaresOnSidesFigure()
        case .lerpPoint: LerpPointFigure()
        }
    }
}

/// The path's two legs, in the same color in all of the part's figures.
private enum LegInk {
    static let across = TokenPalette.number
    static let down = TokenPalette.op
}

private struct FitViewBoxFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var width = 1000.0
    @State private var height = 400.0

    var body: some View {
        let fit = FigureMath.fit(width: width, height: height)
        VStack(spacing: 14) {
            FigureScene(400, 236, label: lang.t(
                "A panel of \(Int(width)) by \(Int(height)) with the drawing inside: margins of \(Int(fit.left)) on each side and \(Int(fit.top)) above and below.",
                "Um painel de \(Int(width)) por \(Int(height)) com o desenho dentro: margens de \(Int(fit.left)) de cada lado e \(Int(fit.top)) em cima e embaixo.")
            ) { draw($0, fit) }
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Panel width", "Largura"), value: $width, range: 320...1000, step: 20, text: lang.number(width))
                FigureSlider(label: lang.t("Panel height", "Altura"), value: $height, range: 200...600, step: 20, text: lang.number(height))
            }
            LiveCode(code(width, height), reserving: [code(980, 580)])
        }
    }

    private func code(_ width: Double, _ height: Double) -> [String] {
        let fit = FigureMath.fit(width: width, height: height)
        let w = codeNumber(width), h = codeNumber(height), s = codeNumber(fit.scale, 4)
        return ["const scale = Math.min(\(w) / 640, \(h) / 400); // \(s)",
                "const left = (\(w) - 640 * scale) / 2; // \(codeNumber(fit.left, 1))",
                "const top = (\(h) - 400 * scale) / 2; // \(codeNumber(fit.top, 1))"]
    }

    private func draw(_ pen: FigurePen, _ fit: (scale: Double, left: Double, top: Double)) {
        let unit = 0.36, w = width * unit, h = height * unit
        let x = (400 - w) / 2, y = (236 - h) / 2
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> [CGPoint] {
            [CGPoint(x: x, y: y), CGPoint(x: x + w, y: y), CGPoint(x: x + w, y: y + h), CGPoint(x: x, y: y + h)]
        }
        let s = fit.scale * unit, left = x + fit.left * unit, top = y + fit.top * unit
        let drawing = box(left, top, 640 * s, 400 * s)
        pen.fill(box(x, y, w, h), Theme.fill)
        pen.fill(drawing, accent.opacity(0.14))
        for i in 1..<16 { pen.line([CGPoint(x: left + Double(i) * 40 * s, y: top), CGPoint(x: left + Double(i) * 40 * s, y: top + 400 * s)], accent.opacity(0.16), width: 0.75) }
        for i in 1..<10 { pen.line([CGPoint(x: left, y: top + Double(i) * 40 * s), CGPoint(x: left + 640 * s, y: top + Double(i) * 40 * s)], accent.opacity(0.16), width: 0.75) }
        pen.line(drawing, accent, closed: true)
        pen.line(box(x, y, w, h), Theme.secondary, width: 2, closed: true)
        let center = CGPoint(x: left + 320 * s, y: top + 200 * s)
        pen.dot(center, accent)
        pen.text("(320, 200)", CGPoint(x: center.x, y: center.y + 7), Theme.text, anchor: .top, strong: true)
        // The measurement only goes in where the margin has room for it.
        if fit.left * unit > 28 {
            for side in [x + fit.left * unit / 2, x + w - fit.left * unit / 2] { pen.text(lang.number(fit.left, 0), CGPoint(x: side, y: 118), LegInk.across, strong: true) }
        }
        if fit.top * unit > 14 {
            for side in [y + fit.top * unit / 2, y + h - fit.top * unit / 2] { pen.text(lang.number(fit.top, 0), CGPoint(x: 200, y: side), LegInk.down, strong: true) }
        }
    }
}

private struct StepVectorFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var a = [60.0, 90]
    @State private var b = [300.0, 160]
    @State private var back = false
    @State private var grabbed: Bool?
    /// The side margin fits the vertical leg's number with a point on the grid's edge.
    private let unit = 0.54, side = 38.0, top = 28.0

    private var from: [Double] { back ? b : a }
    private var to: [Double] { back ? a : b }
    private var step: [Double] { FigureMath.subtract(to, from) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Direction", "Sentido"), selection: $back, options: [
                (false, lang.t("from A to B", "de A até B")), (true, lang.t("from B to A", "de B até A")),
            ])
            FigureScene(400, 236, label: lang.t(
                "The step from \(codeList(from, 0)) to \(codeList(to, 0)): \(lang.number(step[0], 0)) sideways and \(lang.number(step[1], 0)) down.",
                "O passo de \(codeList(from, 0)) até \(codeList(to, 0)): \(lang.number(step[0], 0)) para o lado e \(lang.number(step[1], 0)) para baixo."), onDrag: drag, draw: draw)
                .simultaneousGesture(DragGesture(minimumDistance: 0).onEnded { _ in grabbed = nil })
            // The same as dragging, for the keyboard and VoiceOver.
            VStack(spacing: 6) {
                FigureSlider(label: "A x", value: $a[0], range: 0...600, step: 10, text: lang.number(a[0]))
                FigureSlider(label: "A y", value: $a[1], range: 0...320, step: 10, text: lang.number(a[1]))
                FigureSlider(label: "B x", value: $b[0], range: 0...600, step: 10, text: lang.number(b[0]))
                FigureSlider(label: "B y", value: $b[1], range: 0...320, step: 10, text: lang.number(b[1]))
            }
            LiveCode(["subtract(\(codeList(to, 0)), \(codeList(from, 0))); // \(codeList(step, 0))"],
                     reserving: [["subtract([300, 160], [300, 160]); // [-240, -100]"]])
            FigureNote(lang.t("Drag A or B, or move the sliders. To the left and upward the step turns negative.", "Arraste A ou B, ou mova os controles. Para a esquerda e para cima o passo fica negativo."), lines: .center)
        }
    }

    private func place(_ p: [Double]) -> CGPoint { CGPoint(x: side + p[0] * unit, y: top + p[1] * unit) }

    /// Takes the point closest to where the drag started, in steps of 10 units.
    private func drag(_ spot: CGPoint) {
        func distance(_ p: [Double]) -> Double { hypot(place(p).x - spot.x, place(p).y - spot.y) }
        let isA = grabbed ?? (distance(a) < distance(b))
        grabbed = isA
        let next = zip([spot.x - side, spot.y - top], [600.0, 320]).map { min(max(($0 / unit / 10).rounded() * 10, 0), $1) }
        if isA { a = next } else { b = next }
    }

    private func draw(_ pen: FigurePen) {
        for x in stride(from: 0.0, through: 600, by: 40) { pen.line([place([x, 0]), place([x, 330])], Theme.hairline, width: 1) }
        for y in stride(from: 0.0, through: 330, by: 40) { pen.line([place([0, y]), place([600, y])], Theme.hairline, width: 1) }
        let start = place(from), end = place(to), corner = CGPoint(x: end.x, y: start.y)
        pen.arrow(start, corner, LegInk.across)
        pen.arrow(corner, end, LegInk.down)
        pen.arrow(start, end, Theme.text, width: 2)
        let above = end.y >= start.y, right = end.x >= start.x
        if step[0] != 0 { pen.text(lang.number(step[0], 0), CGPoint(x: (start.x + end.x) / 2, y: start.y + (above ? -5 : 5)), LegInk.across, anchor: above ? .bottom : .top, strong: true) }
        if step[1] != 0 { pen.text(lang.number(step[1], 0), CGPoint(x: end.x + (right ? 8 : -8), y: (start.y + end.y) / 2), LegInk.down, anchor: right ? .leading : .trailing, strong: true) }
        for (name, p) in [("A", place(a)), ("B", place(b))] {
            pen.dot(p, Theme.text, radius: 6)
            let below = p == start ? !above : above
            pen.text(name, CGPoint(x: (p == start) == right ? p.x - 11 : p.x + 11, y: p.y + (below ? 9 : -9)), Theme.text, anchor: .center, strong: true)
        }
    }
}

/// Pythagoras with the squares in view: the areas of the two smaller ones add up to the larger one's.
private struct SquaresOnSidesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var vector = [240.0, 70]

    var body: some View {
        let across = vector[0], down = vector[1], size = FigureMath.length(vector)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Vector", "Vetor"), selection: $vector, options: [[240, 70], [4, 3], [5, 12]].map { ($0, "(\(lang.number($0[0])), \(lang.number($0[1])))") })
            FigureScene(300, 290, label: lang.t(
                "A right triangle with a square on each side: areas \(lang.number(across * across)), \(lang.number(down * down)) and \(lang.number(size * size)).",
                "Um triângulo retângulo com um quadrado em cada lado: áreas \(lang.number(across * across)), \(lang.number(down * down)) e \(lang.number(size * size)).")
            ) { draw($0, across, down) }
            LiveCode(code(vector), reserving: [code([240, 70])])
        }
    }

    private func code(_ v: [Double]) -> [String] {
        let x = codeNumber(v[0]), y = codeNumber(v[1]), sum = FigureMath.dot(v, v)
        return ["const squares = \(x) * \(x) + \(y) * \(y); // \(codeNumber(v[0] * v[0])) + \(codeNumber(v[1] * v[1])) = \(codeNumber(sum))",
                "const length = Math.sqrt(squares); // \(codeNumber(sum.squareRoot()))"]
    }

    private func draw(_ pen: FigurePen, _ a: Double, _ b: Double) {
        // The whole goes from −b to a + b horizontally and from −a to a + b vertically.
        let unit = min(290 / (a + 2 * b), 280 / (2 * a + b))
        let origin = CGPoint(x: 150 - a / 2 * unit, y: 145 - b / 2 * unit)
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: origin.x + x * unit, y: origin.y + y * unit) }
        func square(_ corners: [(Double, Double)], _ tint: Color, _ area: Double) {
            let points = corners.map { at($0.0, $0.1) }
            pen.fill(points, tint.opacity(0.16))
            pen.line(points, tint, closed: true)
            let center = CGPoint(x: (points[0].x + points[2].x) / 2, y: (points[0].y + points[2].y) / 2)
            pen.text(lang.number(area), center, tint, strong: true)
        }
        square([(0, 0), (a, 0), (a, -a), (0, -a)], LegInk.across, a * a)
        square([(a, 0), (a, b), (a + b, b), (a + b, 0)], LegInk.down, b * b)
        square([(0, 0), (a, b), (a - b, b + a), (-b, a)], accent, a * a + b * b)
        pen.fill([at(0, 0), at(a, 0), at(a, b)], Theme.text.opacity(0.22))
        pen.line([at(0, 0), at(a, 0), at(a, b)], Theme.text, width: 2, closed: true)
    }
}

private struct LerpPointFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var t = 0.5
    private let a = [60.0, 90], b = [300.0, 160]

    var body: some View {
        let p = FigureMath.lerp(a, b, t)
        VStack(spacing: 14) {
            FigureScene(424, 190, label: lang.t("The segment from A to B with P at \(codeList(p)), t = \(lang.number(t)).", "O segmento de A até B com P em \(codeList(p)), t = \(lang.number(t)).")) { draw($0, p) }
            FigureSlider(label: "t", value: $t, range: -0.25...1.25, step: 0.05, text: lang.number(t, 2))
            LiveCode(code(t), reserving: [code(-0.15)])
            FigureNote(note, reserving: notes, lines: .center)
        }
    }

    private var notes: [String] {
        [lang.t("The same t moves both coordinates, so P stays on the segment.", "O mesmo t move as duas coordenadas, e P não sai do segmento."),
         lang.t("Outside 0 to 1, P goes past the ends along the same line.", "Fora de 0 a 1, P passa das pontas e continua na mesma reta.")]
    }

    private var note: String { notes[(0...1).contains(t) ? 0 : 1] }

    private func code(_ t: Double) -> [String] {
        let p = FigureMath.lerp(a, b, t), text = codeNumber(t, 2)
        return ["lerpPoint([60, 90], [300, 160], \(text)); // \(codeList(p, 2))",
                "60 + (300 - 60) * \(text) // \(codeNumber(p[0], 2))",
                "90 + (160 - 90) * \(text) // \(codeNumber(p[1], 2))"]
    }

    private func draw(_ pen: FigurePen, _ p: [Double]) {
        func at(_ q: [Double]) -> CGPoint { CGPoint(x: 40 + q[0], y: q[1] - 40) }
        let spot = at(p), floor = 160.0
        pen.line([at(FigureMath.lerp(a, b, -0.25)), at(FigureMath.lerp(a, b, 1.25))], Theme.tertiary, width: 1, dash: [4, 4])
        pen.line([at(a), at(b)], Theme.secondary, width: 2)
        pen.line([at(a), at(FigureMath.lerp(a, b, min(max(t, 0), 1)))], accent, width: 4)
        pen.line([CGPoint(x: 40, y: 8), CGPoint(x: 40, y: floor), CGPoint(x: 420, y: floor)], Theme.tertiary, width: 1)
        pen.line([spot, CGPoint(x: spot.x, y: floor)], LegInk.across, width: 1, dash: [3, 3])
        pen.line([spot, CGPoint(x: 40, y: spot.y)], LegInk.down, width: 1, dash: [3, 3])
        for quarter in [0.25, 0.5, 0.75] { pen.dot(at(FigureMath.lerp(a, b, quarter)), Theme.secondary, radius: 2.5) }
        for (name, q) in [("A", a), ("B", b)] {
            pen.dot(at(q), Theme.text)
            pen.text(name, CGPoint(x: at(q).x, y: at(q).y - 14), Theme.text, strong: true)
        }
        pen.dot(spot, accent, radius: 6.5)
        pen.text("P", CGPoint(x: spot.x + 6, y: spot.y + 16), accent, strong: true)
        pen.text("x = " + lang.number(p[0], 1), CGPoint(x: min(max(spot.x, 40), 395), y: floor + 6), LegInk.across, anchor: .top, strong: true)
        pen.text("y = " + lang.number(p[1], 1), CGPoint(x: 46, y: spot.y + (t < 0.1 ? -8 : 0)), LegInk.down, anchor: t < 0.1 ? .bottomLeading : .init(x: 0, y: 1.2), strong: true)
    }
}
