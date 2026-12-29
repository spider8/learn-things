import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O recorte e o caminho de um canto até a janela.
enum ClipFigures: String, FigureGroup {
    case clipEdge = "clip-edge"
    case clipFace = "clip-face"
    case spaceChain = "space-chain"
    case frustumOrbit = "frustum-orbit"

    var body: some View {
        switch self {
        case .clipEdge: ClipEdgeFigure()
        case .clipFace: ClipFaceFigure()
        case .spaceChain: SpaceChainFigure()
        case .frustumOrbit: FrustumOrbitFigure()
        }
    }
}

// MARK: Uma aresta

/// A aresta do texto, com A atrás do olho, e onde ela cai numa tela com f = 40.
enum CutEdge {
    static let a = [0.0, 0, -1], b = [6.0, 3, 2]
    static let focal = 40.0

    static func cut(_ near: Double) -> [Double] { FigureMath.lerp(a, b, (near + 1) / 3) }
    static func onScreen(_ p: [Double]) -> [Double] { FigureMath.projectPerspective(p, focal: focal, center: [0, 0]) }
}

private struct ClipEdgeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var near = 1.0
    @State private var clipped = true

    private func code(_ near: Double) -> [String] {
        ["const t = (\(codeNumber(near)) - (-1)) / (2 - (-1)); // \(codeNumber((near + 1) / 3, 3))",
         "clipSegment([0, 0, -1], [6, 3, 2], \(codeNumber(near)));", "// [\(codeList(CutEdge.cut(near), 2)), [6, 3, 2]]"]
    }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Clipping", "Recorte"), selection: $clipped, options: [
                (true, lang.t("with clipping", "com recorte")), (false, lang.t("without clipping", "sem recorte")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 20) { side; screen }
                VStack(spacing: 14) { side; screen }
            }
            FigureNote(note(clipped, near), color: clipped ? Theme.secondary : Theme.fail, reserving: [note(true, 0.8), note(false, near)], lines: .center).frame(maxWidth: 560)
            FigureSlider(label: "near", value: $near, range: 0.5...1.6, step: 0.1, text: lang.number(near, 1))
            LiveCode(code(near), reserving: [code(1.3)])
        }
    }

    private func note(_ clipped: Bool, _ near: Double) -> String {
        clipped
            ? lang.t("The stroke runs from B to \(lang.point(CutEdge.onScreen(CutEdge.cut(near)), 0)), off to the right. The smaller near is, the farther it goes.",
                     "O traço vai de B até \(lang.point(CutEdge.onScreen(CutEdge.cut(near)), 0)), para a direita. Quanto menor o near, mais longe ele vai.")
            : lang.t("Without clipping, A lands at (0, 0) and the stroke runs to the left: the opposite way.",
                     "Sem recorte, A cai em (0; 0) e o traço vai para a esquerda: o lado oposto.")
    }

    private var side: some View {
        FigureScene(344, 206, label: lang.t(
            "The edge from A, behind the eye, to B. It crosses the near plane after \(lang.number((near + 1) / 3, 2)) of the way.",
            "A aresta de A, atrás do olho, até B. Ela fura o plano próximo depois de \(lang.number((near + 1) / 3, 2)) do caminho.")) { pen in
            // A profundidade cresce para a direita, e o x da câmera, para cima.
            func at(_ p: [Double]) -> CGPoint { CGPoint(x: 116 + p[2] * 92, y: 166 - p[0] * 22) }
            let cut = at(CutEdge.cut(near)), plane = at([0, 0, near]).x, a = at(CutEdge.a), b = at(CutEdge.b)
            pen.fill([CGPoint(x: 4, y: 22), CGPoint(x: plane, y: 22), CGPoint(x: plane, y: 184), CGPoint(x: 4, y: 184)], Theme.fail.opacity(0.09))
            pen.line([CGPoint(x: 4, y: 166), CGPoint(x: 340, y: 166)], Theme.tertiary, width: 1)
            for depth in [-1.0, 0, 1, 2] { pen.text(lang.number(depth), CGPoint(x: at([0, 0, depth]).x, y: 187), anchor: .top) }
            pen.text(lang.t("depth", "profundidade"), CGPoint(x: 340, y: 171), anchor: .topTrailing)
            pen.line([CGPoint(x: plane, y: 22), CGPoint(x: plane, y: 184)], Theme.fail, width: 2)
            pen.text(lang.t("near plane", "plano próximo"), CGPoint(x: plane, y: 4), Theme.fail, anchor: .top, strong: true)
            pen.line([a, cut], Theme.secondary, dash: [4, 4])
            pen.line([cut, b], Theme.pass, width: 4)
            pen.dot(at([0, 0, 0]), Theme.link, radius: 7)
            pen.text(lang.t("eye", "olho"), CGPoint(x: at([0, 0, 0]).x + 9, y: 172), Theme.link, anchor: .topLeading, strong: true)
            pen.dot(a, Theme.secondary)
            pen.text("A", CGPoint(x: a.x, y: a.y - 14), Theme.secondary, strong: true)
            pen.dot(b, Theme.text)
            pen.text("B", CGPoint(x: b.x + 14, y: b.y), Theme.text, strong: true)
            pen.dot(cut, Theme.pass, radius: 6.5)
            pen.text("t = " + lang.number((near + 1) / 3, 2), CGPoint(x: cut.x - 10, y: cut.y - 8), Theme.pass, anchor: .bottomTrailing, strong: true)
        }
    }

    private var screen: some View {
        FigureScene(300, 184, label: clipped
            ? lang.t("On screen the clipped edge runs from B away to the right.", "Na tela a aresta recortada sai de B para a direita.")
            : lang.t("On screen the unclipped edge runs from B to the center, the wrong way.", "Na tela a aresta sem recorte vai de B ao centro, no sentido errado.")) { pen in
            func at(_ p: [Double]) -> CGPoint { CGPoint(x: 34 + p[0], y: 160 + p[1]) }
            let corners = [CGPoint(x: 4, y: 20), CGPoint(x: 296, y: 20), CGPoint(x: 296, y: 180), CGPoint(x: 4, y: 180)]
            pen.text(lang.t("on the screen", "na tela"), CGPoint(x: 150, y: 8))
            pen.fill(corners, Theme.fill)
            pen.line(corners, Theme.secondary, width: 1, closed: true)
            pen.line([CGPoint(x: 4, y: 160), CGPoint(x: 296, y: 160)], Theme.tertiary, width: 1, dash: [4, 4])
            pen.line([CGPoint(x: 34, y: 20), CGPoint(x: 34, y: 180)], Theme.tertiary, width: 1, dash: [4, 4])
            let b = at(CutEdge.onScreen(CutEdge.b)), cut = at(CutEdge.onScreen(CutEdge.cut(near))), a = at(CutEdge.onScreen(CutEdge.a))
            pen.line([b, cut], Theme.pass.opacity(clipped ? 1 : 0.3), width: clipped ? 4 : 2, dash: clipped ? [] : [4, 4])
            if !clipped {
                pen.line([b, a], Theme.fail, width: 4)
                pen.dot(a, Theme.fail, radius: 5.5)
                pen.text("A (0" + (lang == .pt ? "; " : ", ") + "0)", CGPoint(x: a.x + 10, y: a.y + 10), Theme.fail, anchor: .leading, strong: true)
            } else {
                pen.dot(cut, Theme.pass, radius: 6)
                pen.text(lang.point(CutEdge.onScreen(CutEdge.cut(near)), 0), CGPoint(x: cut.x - 9, y: cut.y - 7), Theme.pass, anchor: .trailing, strong: true)
            }
            pen.dot(b, Theme.text)
            pen.text("B " + lang.point(CutEdge.onScreen(CutEdge.b), 0), CGPoint(x: b.x + 9, y: b.y + 10), Theme.text, anchor: .leading, strong: true)
        }
    }
}

// MARK: Uma face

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

/// A volta de `clipPolygon`, aresta por aresta: o que cada uma põe na lista de saída.
struct ClipWalk {
    let triangle: [[Double]]
    let near = 1.0

    func added(_ i: Int) -> [[Double]] {
        let a = triangle[i], b = triangle[(i + 1) % triangle.count]
        let corner = a[2] >= near ? [a] : []
        guard (a[2] >= near) != (b[2] >= near) else { return corner }
        return corner + [FigureMath.lerp(a, b, (near - a[2]) / (b[2] - a[2]))]
    }

    /// A lista de saída depois de `count` arestas.
    func output(_ count: Int) -> [[Double]] { (0..<count).flatMap(added) }
}

private struct ClipFaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @State private var triangle = ClipCase.one.triangle
    @State private var step = 2
    @State private var held: Int?

    private var walk: ClipWalk { ClipWalk(triangle: triangle) }
    private var shown: Int { min(photographed ?? step, 2) }

    var body: some View {
        let kept = walk.output(shown + 1)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Corners behind", "Cantos atrás"), selection: $triangle, options: ClipCase.allCases.map {
                ($0.triangle, $0 == .none ? lang.t("none behind", "nenhum atrás") : $0 == .all ? lang.t("all", "todos") : lang.t("\($0.rawValue) behind", "\($0.rawValue) atrás"))
            })
            FigureScene(330, 232, label: lang.t("Three corners go in. After \(lang.many(shown + 1, "edge", "edges", "aresta", "arestas")), \(lang.many(kept.count, "corner", "corners", "canto", "cantos")) came out.", "Entram três cantos. Depois de \(lang.many(shown + 1, "edge", "edges", "aresta", "arestas")), \(kept.count == 1 ? "saiu" : "saíram") \(kept.count)."),
                        onDrag: drag, onRelease: { held = nil }) { draw($0, kept) }
                .pointerStyle(held == nil ? .grabIdle : .grabActive)
            FigureNote(rule(shown), reserving: rules, lines: .center).frame(maxWidth: 560)
            FigurePlayer(step: Binding(get: { shown }, set: { step = $0 }), count: 3, pace: .milliseconds(1700))
            LiveCode(["// \(lang.t("corners so far:", "cantos até aqui:")) \(kept.count)"] + lines(kept), reserving: [["// \(lang.t("corners so far:", "cantos até aqui:")) 4"] + lines([[-0.75, 0, 1], [-0.75, 0, 1], [-0.75, 0, 1], [-0.75, 0, 1]])])
        }
    }

    /// Dois cantos por linha, e sempre duas linhas.
    private func lines(_ points: [[Double]]) -> [String] {
        let texts = points.map { codeList($0, 2) }
        return ["[" + texts.prefix(2).joined(separator: ", ") + (texts.count > 2 ? "," : "]"), texts.count > 2 ? " " + texts.dropFirst(2).joined(separator: ", ") + "]" : " "]
    }

    private let names = ["A", "B", "C"]

    private var rules: [String] {
        [(true, true), (true, false), (false, true), (false, false)].map { sentence("A", "B", $0.0, $0.1) }
    }

    private func rule(_ i: Int) -> String {
        let j = (i + 1) % 3
        return sentence(names[i], names[j], triangle[i][2] >= 1, triangle[j][2] >= 1)
    }

    private func sentence(_ from: String, _ to: String, _ starts: Bool, _ ends: Bool) -> String {
        let edge = lang.t("Edge **\(from)\(to)**. ", "Aresta **\(from)\(to)**. ")
        switch (starts, ends) {
        case (true, true): return edge + lang.t("\(from) is in front and stays. The edge does not cross.", "\(from) está à frente e fica. A aresta não atravessa.")
        case (true, false): return edge + lang.t("\(from) is in front and stays. The edge crosses, and the intersection joins.", "\(from) está à frente e fica. A aresta atravessa, e a interseção entra.")
        case (false, true): return edge + lang.t("\(from) is behind and leaves. The edge crosses, and the intersection joins.", "\(from) está atrás e sai. A aresta atravessa, e a interseção entra.")
        case (false, false): return edge + lang.t("\(from) is behind and leaves. The edge does not cross.", "\(from) está atrás e sai. A aresta não atravessa.")
        }
    }

    private func at(_ p: [Double]) -> CGPoint { CGPoint(x: 85 + p[0] * 36, y: 158 - p[2] * 44) }

    private func drag(_ spot: CGPoint) {
        let corner = held ?? triangle.indices.min { distance(at(triangle[$0]), spot) < distance(at(triangle[$1]), spot) } ?? 0
        held = corner
        func snap(_ value: Double, _ range: ClosedRange<Double>) -> Double { min(range.upperBound, max(range.lowerBound, (value * 4).rounded() / 4)) }
        triangle[corner] = [snap((spot.x - 85) / 36, -1.5...6), 0, snap((158 - spot.y) / 44, -1.25...3)]
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> Double { hypot(a.x - b.x, a.y - b.y) }

    private func draw(_ pen: FigurePen, _ kept: [[Double]]) {
        let plane = at([0, 0, 1]).y, whole = triangle.map(at)
        pen.fill([CGPoint(x: 10, y: plane), CGPoint(x: 320, y: plane), CGPoint(x: 320, y: 228), CGPoint(x: 10, y: 228)], Theme.fail.opacity(0.09))
        pen.line(whole, Theme.secondary, dash: [4, 4], closed: true)
        if kept.count > 1 {
            let done = shown == 2
            if done { pen.fill(kept.map(at), Theme.pass.opacity(0.2)) }
            pen.line(kept.map(at), Theme.pass, width: 2.5, closed: done)
        }
        pen.line([CGPoint(x: 10, y: plane), CGPoint(x: 320, y: plane)], Theme.fail, width: 2)
        pen.text("near = 1", CGPoint(x: 12, y: plane - 5), Theme.fail, anchor: .bottomLeading, strong: true)
        pen.track(whole[shown], whole[(shown + 1) % 3], TokenPalette.op)
        let center = CGPoint(x: whole.map(\.x).reduce(0, +) / 3, y: whole.map(\.y).reduce(0, +) / 3)
        for (i, p) in triangle.enumerated() {
            let spot = whole[i], away = max(distance(spot, center), 1), behind = p[2] < 1
            pen.dot(spot, behind ? Theme.secondary : Theme.pass, radius: 6, hollow: behind)
            pen.text(names[i], CGPoint(x: spot.x + (spot.x - center.x) / away * 17, y: spot.y + (spot.y - center.y) / away * 15), Theme.text, strong: true)
        }
        for (i, p) in kept.enumerated() where p[2] == 1 && !triangle.contains(p) {
            pen.dot(at(p), TokenPalette.number, radius: 5.5)
            pen.text("\(i)", CGPoint(x: at(p).x, y: at(p).y + 15), TokenPalette.number, strong: true)
        }
    }
}
