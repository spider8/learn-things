import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// A câmera: medir, projetar e recortar.
enum ViewFigures: String, FigureGroup {
    case cameraAxes = "camera-axes"
    case orthoDepth = "ortho-depth"
    case fieldOfView = "field-of-view"
    case clipEdge = "clip-edge"
    case clipFace = "clip-face"

    var body: some View {
        switch self {
        case .cameraAxes: CameraAxesFigure()
        case .orthoDepth: OrthoDepthFigure()
        case .fieldOfView: FieldOfViewFigure()
        case .clipEdge: ClipEdgeFigure()
        case .clipFace: ClipFaceFigure()
        }
    }
}

/// As três medidas da câmera, na mesma cor em todas as figuras.
private enum CameraInk {
    static let right = AxisPalette.x
    static let up = AxisPalette.z
    static let depth = AxisPalette.y
}

/// O olho anda e o ponto fica: visto de cima quem se mexe é a câmera, e na imagem é o ponto.
private struct CameraAxesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var eye = 0.0

    var body: some View {
        let seen = FigureMath.toFrontCamera([3, 4, 5], eye: [eye, 10, 0])
        VStack(spacing: 14) {
            FigureScene(424, 236, label: lang.t(
                "The point is \(lang.number(seen[0])) to the right, 5 up and 6 ahead of the eye.",
                "O ponto está \(lang.number(seen[0])) à direita, 5 acima e 6 adiante do olho.")) { draw($0, seen) }
            FigureSlider(label: lang.t("Eye along X", "Olho em X"), value: $eye, range: -2...4, step: 0.5, text: lang.number(eye))
            LiveCode(["const basis = cameraBasis(0, 0);", "toCamera([3, 4, 5], \(codeList([eye, 10, 0])), basis); // \(codeList(seen))"],
                     reserving: [["toCamera([3, 4, 5], [-1.5, 10, 0], basis); // [-0.5, 5, 6]"]])
        }
    }

    private func draw(_ pen: FigurePen, _ seen: [Double]) {
        let unit = 21.0
        // Visto de cima: a frente da câmera sobe no papel.
        func above(_ x: Double, _ ahead: Double) -> CGPoint { CGPoint(x: 62 + x * unit, y: 196 - ahead * unit) }
        pen.text(lang.t("from above", "visto de cima"), CGPoint(x: 90, y: 8))
        let camera = above(eye, 0), point = above(3, 6)
        pen.line([camera, above(eye, 7.6)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.arrow(camera, above(eye, 6), CameraInk.depth)
        pen.arrow(above(eye, 6), point, CameraInk.right)
        pen.dot(camera, Theme.link, radius: 7)
        pen.text(lang.t("eye", "olho"), CGPoint(x: camera.x, y: camera.y + 11), Theme.link, anchor: .top, strong: true)
        let side = eye > 3 ? 8.0 : -8.0
        pen.text(lang.t("depth 6", "profundidade 6"), CGPoint(x: camera.x - side, y: above(0, 2.6).y), CameraInk.depth, anchor: side < 0 ? .leading : .trailing, strong: true)
        pen.dot(point, Theme.text, radius: 5.5)

        let frame = CGRect(x: 228, y: 26, width: 190, height: 176), center = CGPoint(x: 313, y: 172)
        pen.text(lang.t("what the camera sees", "o que a câmera vê"), CGPoint(x: frame.midX, y: 8))
        let corners = [CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.maxY)]
        pen.fill(corners, Theme.fill)
        pen.line(corners, Theme.tertiary, closed: true)
        pen.line([CGPoint(x: frame.minX, y: center.y), CGPoint(x: frame.maxX, y: center.y)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.line([CGPoint(x: center.x, y: frame.minY), center], Theme.tertiary, width: 1, dash: [4, 4])
        let foot = CGPoint(x: center.x + seen[0] * 18, y: center.y), spot = CGPoint(x: foot.x, y: center.y - seen[1] * 24)
        // Perto da borda direita do quadro o nome da altura passa para dentro.
        let inside = seen[0] < 0 || seen[0] > 3.5
        pen.arrow(center, foot, CameraInk.right)
        pen.arrow(foot, spot, CameraInk.up)
        pen.dot(spot, Theme.text, radius: 5.5)
        pen.text(lang.t("right ", "direita ") + lang.number(seen[0]), CGPoint(x: center.x + seen[0] * 9, y: center.y + 6), CameraInk.right, anchor: .top, strong: true)
        pen.text(lang.t("up 5", "alto 5"), CGPoint(x: foot.x + (inside ? -7 : 7), y: center.y - 60), CameraInk.up, anchor: inside ? .trailing : .leading, strong: true)
    }
}

private struct OrthoDepthFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var depth = 400.0

    var body: some View {
        VStack(spacing: 14) {
            FigureScene(330, 226, label: lang.t(
                "Seen from above, the point at depth \(lang.number(depth)) reaches the screen 20 to the right of the center.",
                "Visto de cima, o ponto na profundidade \(lang.number(depth)) chega à tela 20 à direita do centro."), draw: draw)
            FigureSlider(label: lang.t("Depth", "Profundidade"), value: $depth, range: 100...900, step: 50, text: lang.number(depth))
            LiveCode(["projectOrtho([10, 5, \(codeNumber(depth))], 2, [320, 200]); // [340, 190]"])
            FigureNote(lang.t("The line runs parallel to the axis, so the depth never moves the point on the screen.",
                              "A linha corre paralela ao eixo, e a profundidade nunca move o ponto na tela."), lines: .center)
        }
    }

    private func draw(_ pen: FigurePen) {
        let axis = 130.0, screen = 188.0, hit = CGPoint(x: axis + 60, y: screen)
        let point = CGPoint(x: hit.x, y: screen - depth * 0.175)
        pen.line([CGPoint(x: axis, y: screen), CGPoint(x: axis, y: 20)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.text(lang.t("camera axis", "eixo da câmera"), CGPoint(x: axis, y: 14), anchor: .bottom)
        pen.line([CGPoint(x: 40, y: screen), CGPoint(x: 290, y: screen)], Theme.secondary, width: 3)
        pen.text(lang.t("screen", "tela"), CGPoint(x: 40, y: screen + 8), anchor: .topLeading)
        pen.arrow(point, CGPoint(x: hit.x, y: screen - 3), CameraInk.depth)
        pen.line([CGPoint(x: axis, y: screen), hit], CameraInk.right, width: 5)
        pen.text("2 × 10 = 20", CGPoint(x: (axis + hit.x) / 2, y: screen + 8), CameraInk.right, anchor: .top, strong: true)
        pen.dot(point, Theme.text, radius: 6)
        pen.text(lang.t("point", "ponto"), CGPoint(x: point.x + 12, y: point.y), Theme.text, anchor: .leading, strong: true)
        pen.dot(hit, CameraInk.right, radius: 5)
    }
}

private struct FieldOfViewFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var field = 90.0

    var body: some View {
        let focal = FigureMath.focalLength(height: 400, field: FigureMath.radians(field))
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Field of view", "Campo de visão"), selection: $field, options: [90, 60, 30].map { ($0, "\(Int($0))°") })
            FigureScene(400, 190, label: lang.t(
                "A field of \(Int(field)) degrees puts the screen, 400 tall, \(lang.number(focal, 0)) away from the eye.",
                "Um campo de \(Int(field)) graus põe a tela, de 400 de altura, a \(lang.number(focal, 0)) do olho.")) { draw($0, focal) }
            FigureSlider(label: lang.t("Field of view", "Campo"), value: $field, range: 30...100, step: 1, text: "\(Int(field))°")
            LiveCode(["focalLength(400, radians(\(codeNumber(field)))); // \(codeNumber(focal, 2))"], reserving: [["focalLength(400, radians(100)); // 746.41"]])
        }
    }

    private func draw(_ pen: FigurePen, _ focal: Double) {
        let unit = 0.4, eye = CGPoint(x: 200 - focal * 0.2, y: 86), x = eye.x + focal * unit, half = 200 * unit
        let top = CGPoint(x: x, y: eye.y - half), foot = CGPoint(x: x, y: eye.y), bottom = CGPoint(x: x, y: eye.y + half)
        pen.fill([eye, top, bottom], CameraInk.depth.opacity(0.1))
        pen.fill([eye, top, foot], CameraInk.depth.opacity(0.16))
        pen.line([bottom, eye, top], CameraInk.depth)
        pen.line([eye, foot], TokenPalette.number, width: 3)
        pen.line([top, bottom], Theme.secondary, width: 3)
        pen.line([top, foot], CameraInk.up, width: 4)
        pen.arc(eye, radius: 18, from: -field / 2, to: field / 2, Theme.text)
        pen.dot(eye, Theme.link, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x - 2, y: eye.y + 12), Theme.link, anchor: .topTrailing, strong: true)
        pen.text("200", CGPoint(x: x + 8, y: eye.y - half / 2), CameraInk.up, anchor: .leading, strong: true)
        pen.text(lang.t("screen", "tela"), CGPoint(x: x + 8, y: eye.y + half / 2), anchor: .leading)
        pen.text("f = " + lang.number(focal, 0), CGPoint(x: x - 6, y: eye.y + 5), TokenPalette.number, anchor: .topTrailing, strong: true)
    }
}

private struct ClipEdgeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var near = 1.0
    private let a = [0.0, 0, -1], b = [6.0, 3, 2]

    private func code(_ near: Double) -> [String] {
        let t = (near + 1) / 3, cut = FigureMath.lerp(a, b, t)
        return ["const t = (\(codeNumber(near)) - (-1)) / (2 - (-1)); // \(codeNumber(t, 3))",
                "clipSegment([0, 0, -1], [6, 3, 2], \(codeNumber(near)));", "// [\(codeList(cut, 2)), [6, 3, 2]]"]
    }

    var body: some View {
        let t = (near + 1) / 3
        VStack(spacing: 14) {
            FigureScene(400, 206, label: lang.t(
                "The edge from A, behind the eye, to B. It crosses the near plane after \(lang.number(t, 2)) of the way.",
                "A aresta de A, atrás do olho, até B. Ela fura o plano próximo depois de \(lang.number(t, 2)) do caminho.")) { draw($0, t) }
            FigureSlider(label: "near", value: $near, range: 0.5...1.6, step: 0.1, text: lang.number(near, 1))
            LiveCode(code(near), reserving: [code(1.3)])
        }
    }

    private func draw(_ pen: FigurePen, _ t: Double) {
        // A profundidade cresce para a direita, e o x da câmera, para cima.
        func at(_ p: [Double]) -> CGPoint { CGPoint(x: 140 + p[2] * 100, y: 166 - p[0] * 22) }
        let cut = at(FigureMath.lerp(a, b, t)), plane = 140 + near * 100
        pen.fill([CGPoint(x: 10, y: 22), CGPoint(x: plane, y: 22), CGPoint(x: plane, y: 184), CGPoint(x: 10, y: 184)], Theme.fail.opacity(0.09))
        pen.line([CGPoint(x: 10, y: 166), CGPoint(x: 390, y: 166)], Theme.tertiary, width: 1)
        for depth in [-1.0, 0, 1, 2] { pen.text(lang.number(depth), CGPoint(x: 140 + depth * 100, y: 187), anchor: .top) }
        pen.text(lang.t("depth", "profundidade"), CGPoint(x: 390, y: 171), anchor: .topTrailing)
        pen.line([CGPoint(x: plane, y: 22), CGPoint(x: plane, y: 184)], Theme.fail, width: 2)
        pen.text(lang.t("near plane", "plano próximo"), CGPoint(x: plane, y: 4), Theme.fail, anchor: .top, strong: true)
        pen.line([at(a), cut], Theme.secondary, dash: [4, 4])
        pen.line([cut, at(b)], Theme.pass, width: 4)
        pen.dot(CGPoint(x: 140, y: 166), Theme.link, radius: 7)
        pen.text(lang.t("eye", "olho"), CGPoint(x: 150, y: 172), Theme.link, anchor: .topLeading, strong: true)
        pen.dot(at(a), Theme.secondary)
        pen.text("A", CGPoint(x: at(a).x, y: at(a).y - 14), Theme.secondary, strong: true)
        pen.dot(at(b), Theme.text)
        pen.text("B", CGPoint(x: at(b).x + 14, y: at(b).y), Theme.text, strong: true)
        pen.dot(cut, Theme.pass, radius: 6.5)
        pen.text("t = " + lang.number(t, 2), CGPoint(x: cut.x - 10, y: cut.y - 8), Theme.pass, anchor: .bottomTrailing, strong: true)
    }
}

enum ClipCase: Int, CaseIterable {
    case none, one, two, all

    /// O triângulo com esse número de cantos atrás do plano, que fica em 1.
    var triangle: [[Double]] {
        switch self {
        case .none: [[0, 0, 3], [4, 0, 3], [2, 0, 1.5]]
        case .one: [[0, 0, 3], [4, 0, 3], [2, 0, -1]]
        case .two: [[0, 0, -1], [4, 0, -1], [2, 0, 3]]
        case .all: [[0, 0, 0.5], [4, 0, 0.5], [2, 0, -1]]
        }
    }
}

private struct ClipFaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var shape = ClipCase.one

    private func code(_ shape: ClipCase) -> [String] {
        let list = { (points: [[Double]]) in "[" + points.map { codeList($0, 2) }.joined(separator: ", ") + "]" }
        return ["clipPolygon(\(list(shape.triangle)), 1);", "// \(list(FigureMath.clipPolygon(shape.triangle, near: 1)))"]
    }

    var body: some View {
        let kept = FigureMath.clipPolygon(shape.triangle, near: 1)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Corners behind", "Cantos atrás"), selection: $shape, options: ClipCase.allCases.map {
                ($0, $0 == .none ? lang.t("none behind", "nenhum atrás") : $0 == .all ? lang.t("all", "todos") : lang.t("\($0.rawValue) behind", "\($0.rawValue) atrás"))
            })
            FigureScene(330, 220, label: lang.t("Three corners go in and \(kept.count) come out.", "Entram três cantos e saem \(kept.count).")) { draw($0, kept) }
            FigureNote(count(kept.count), color: Theme.text, reserving: [count(0)], lines: .center)
            LiveCode(code(shape), reserving: [code(.one)])
        }
    }

    private func count(_ corners: Int) -> String {
        corners == 0 ? lang.t("3 corners in, none out: nothing to draw", "3 cantos entram, nenhum sai: nada a desenhar")
            : lang.t("3 corners in, **\(corners)** out", "3 cantos entram, **\(corners)** saem")
    }

    private func draw(_ pen: FigurePen, _ kept: [[Double]]) {
        func at(_ p: [Double]) -> CGPoint { CGPoint(x: 85 + p[0] * 36, y: 158 - p[2] * 44) }
        let plane = at([0, 0, 1]).y
        pen.fill([CGPoint(x: 10, y: plane), CGPoint(x: 320, y: plane), CGPoint(x: 320, y: 216), CGPoint(x: 10, y: 216)], Theme.fail.opacity(0.09))
        let whole = shape.triangle.map(at)
        pen.line(whole, Theme.secondary, dash: [4, 4], closed: true)
        for p in shape.triangle where p[2] < 1 { pen.dot(at(p), Theme.secondary, hollow: true) }
        if !kept.isEmpty {
            pen.fill(kept.map(at), Theme.pass.opacity(0.2))
            pen.line(kept.map(at), Theme.pass, width: 2.5, closed: true)
        }
        pen.line([CGPoint(x: 10, y: plane), CGPoint(x: 320, y: plane)], Theme.fail, width: 2)
        pen.text("near = 1", CGPoint(x: 12, y: plane - 5), Theme.fail, anchor: .bottomLeading, strong: true)
        let center = kept.isEmpty ? .zero : CGPoint(x: kept.map { at($0).x }.reduce(0, +) / Double(kept.count), y: kept.map { at($0).y }.reduce(0, +) / Double(kept.count))
        for (i, p) in kept.enumerated() {
            let spot = at(p), away = hypot(spot.x - center.x, spot.y - center.y), isNew = p[2] == 1
            pen.dot(spot, isNew ? TokenPalette.number : Theme.pass, radius: 5.5)
            // Um canto novo fica sobre a linha do plano: o número dele vai para baixo dela.
            pen.text("\(i)", isNew ? CGPoint(x: spot.x, y: spot.y + 15) : CGPoint(x: spot.x + (spot.x - center.x) / away * 16, y: spot.y + (spot.y - center.y) / away * 16),
                     isNew ? TokenPalette.number : Theme.pass, strong: true)
        }
    }
}
