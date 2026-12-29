import LearnCore
import LearnUI
import SwiftUI

/// Os seis planos de uma câmera de 640 × 400, em coordenadas dela.
struct Frustum: Equatable {
    var field = 60.0
    var near = 40.0
    var far = 160.0

    static let aspect = 640.0 / 400

    var tall: Double { tan(FigureMath.radians(field / 2)) }
    var wide: Double { tall * Self.aspect }

    /// Quanto o ponto está para dentro de cada plano: próximo, distante, esquerda, direita, cima e baixo.
    func inside(_ p: [Double]) -> [Double] {
        [p[2] - near, far - p[2], p[2] * wide + p[0], p[2] * wide - p[0], p[2] * tall - p[1], p[2] * tall + p[1]]
    }

    func contains(_ p: [Double]) -> Bool { inside(p).allSatisfy { $0 >= 0 } }

    /// Sutherland–Hodgman seis vezes: a saída de um plano é a entrada do seguinte.
    func clip(_ polygon: [[Double]]) -> [[Double]] {
        (0..<6).reduce(polygon) { shape, plane in
            shape.indices.flatMap { i -> [[Double]] in
                let a = shape[i], b = shape[(i + 1) % shape.count], from = inside(a)[plane], to = inside(b)[plane]
                let kept = from >= 0 ? [a] : []
                return (from >= 0) == (to >= 0) ? kept : kept + [FigureMath.lerp(a, b, from / (from - to))]
            }
        }
    }

    /// O trecho de uma aresta que fica, em frações dela, e o plano que cortou cada ponta.
    func span(_ a: [Double], _ b: [Double]) -> (from: Double, to: Double, cutFrom: Int?, cutTo: Int?)? {
        var from = 0.0, to = 1.0, cutFrom: Int?, cutTo: Int?
        for (plane, (p, q)) in zip(inside(a), inside(b)).enumerated() {
            if p < 0, q < 0 { return nil }
            guard (p < 0) != (q < 0) else { continue }
            let t = p / (p - q)
            if p < 0, t > from { (from, cutFrom) = (t, plane) }
            if q < 0, t < to { (to, cutTo) = (t, plane) }
        }
        return from < to ? (from, to, cutFrom, cutTo) : nil
    }

    static let edges = [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]

    /// Os cantos do plano próximo e os do distante.
    func rim(_ depth: Double) -> [[Double]] { [[-1.0, -1], [1, -1], [1, 1], [-1, 1]].map { [$0[0] * depth * wide, $0[1] * depth * tall, depth] } }

    /// Quantas arestas da caixa cada plano corta.
    func cuts(_ box: [[Double]]) -> [Int] {
        var count = [Int](repeating: 0, count: 6)
        for edge in Self.edges {
            guard let span = span(box[edge[0]], box[edge[1]]) else { continue }
            for plane in [span.cutFrom, span.cutTo] { if let plane { count[plane] += 1 } }
        }
        return count
    }

    /// Se o plano em pé nessa profundidade corta a caixa dentro do tronco. Com o plano bem perto do olho,
    /// a caixa pode cobrir a abertura inteira e ser cortada sem que nenhuma aresta dela passe por ali.
    func crosses(_ box: [[Double]], at depth: Double) -> Bool {
        let depths = box.map { $0[2] }, sides = box.map { $0[0] }
        guard depths.min()! < depth, depths.max()! > depth else { return false }
        return sides.min()! < depth * wide && sides.max()! > -depth * wide
    }

    /// Um cubo de 40 em coordenadas da câmera, com o centro em `side` e `depth`.
    static func box(side: Double, depth: Double) -> [[Double]] {
        FigureMath.boxVertices(40, 40, 40).map { [$0[0] - 20 + side, $0[2] - 20, $0[1] - 20 + depth] }
    }
}

struct FrustumOrbitFigure: View {
    enum Spot: CaseIterable {
        case inside, near, side, far

        var side: Double { self == .side ? 100 : 0 }
        var depth: Double {
            switch self {
            case .inside, .side: 110
            case .near: 45
            case .far: 155
            }
        }
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView(azimuth: 55, elevation: 25)
    @State private var frustum = Frustum()
    @State private var spot = Spot.near
    @State private var depth = Spot.near.depth

    private var box: [[Double]] { Frustum.box(side: spot.side, depth: depth) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Box", "Caixa"), selection: Binding(get: { spot }, set: { spot = $0; depth = $0.depth }), options: [
                (.inside, lang.t("inside", "dentro")), (.near, lang.t("on the near one", "no próximo")), (.side, lang.t("on a side", "num lado")), (.far, lang.t("on the far one", "no distante")),
            ])
            outside
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { screen; planes }
                VStack(spacing: 12) { screen; planes }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                pair(FigureSlider(label: lang.t("Box depth", "Prof. da caixa"), value: $depth, range: 0...220, step: 5, text: lang.number(depth)),
                     FigureSlider(label: lang.t("Field", "Campo"), value: $frustum.field, range: 30...65, step: 5, text: lang.number(frustum.field) + "°"))
                pair(FigureSlider(label: "near", value: $frustum.near, range: 10...80, step: 5, text: lang.number(frustum.near)),
                     FigureSlider(label: "far", value: $frustum.far, range: 100...180, step: 5, text: lang.number(frustum.far)))
            }
            OrbitControls(view: $view)
        }
    }

    private func pair(_ a: some View, _ b: some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { a; b }
            VStack(spacing: 6) { a; b }
        }
    }

    private var notes: [String] {
        [lang.t("The near plane cuts the box. Through the opening you see its inside.", "O plano próximo corta a caixa. Pela abertura se vê o lado de dentro."),
         lang.t("The far plane cuts the box: its back is missing.", "O plano distante corta a caixa: falta o fundo dela."),
         lang.t("A side cuts the box: it simply leaves the screen.", "Um lado corta a caixa: ela só sai da tela."),
         lang.t("The whole box is inside, and no plane cuts anything.", "A caixa está toda dentro, e nenhum plano corta nada."),
         lang.t("The box is entirely outside: it can be thrown away before projecting a single corner.", "A caixa está toda fora: dá para descartá-la antes de projetar um canto sequer.")]
    }

    private var note: String {
        if frustum.crosses(box, at: frustum.near) { return notes[0] }
        if frustum.crosses(box, at: frustum.far) { return notes[1] }
        if frustum.cuts(box).contains(where: { $0 > 0 }) { return notes[2] }
        return box.contains(where: frustum.contains) ? notes[3] : notes[4]
    }

    private var planes: some View {
        let cuts = frustum.cuts(box)
        let names = [lang.t("near", "próximo"), lang.t("far", "distante"), lang.t("left", "esquerda"), lang.t("right", "direita"), lang.t("top", "cima"), lang.t("bottom", "baixo")]
        return Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 3) {
            ForEach(0..<6, id: \.self) { i in
                GridRow {
                    Text(names[i]).foregroundStyle(i == 0 ? Theme.fail : Theme.secondary)
                    ZStack(alignment: .leading) {
                        Text(lang.t("cuts 8 edges", "corta 8 arestas")).fontWeight(.semibold).hidden()
                        Text(cuts[i] == 0 ? lang.t("no edge", "nenhuma aresta") : lang.t("cuts \(cuts[i]) edge\(cuts[i] == 1 ? "" : "s")", "corta \(cuts[i]) aresta\(cuts[i] == 1 ? "" : "s")"))
                            .fontWeight(cuts[i] == 0 ? .regular : .semibold)
                            .foregroundStyle(cuts[i] == 0 ? Theme.tertiary : Theme.text)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
        .fixedSize()
    }

    /// A câmera olha ao longo de −Y: a direita dela é X, o alto é Z.
    private nonisolated func world(_ p: [Double]) -> [Double] { [p[0], -p[2], p[1]] }

    private var outside: some View {
        OrbitScene(424, 280, view: $view, scale: 0.7, target: [0, -90, 0], moving: [spot.side, depth, frustum.field, frustum.near, frustum.far], label: lang.t(
            "The view frustum from outside, with a box. Edges cut: \(frustum.cuts(box).reduce(0, +)).", "O tronco de visão visto de fora, com uma caixa. Cortes nas arestas: \(frustum.cuts(box).reduce(0, +)).")) { pen, lens, moving in
            let box = Frustum.box(side: moving[0], depth: moving[1]), frustum = Frustum(field: moving[2], near: moving[3], far: moving[4])
            func at(_ p: [Double]) -> CGPoint { lens.point(world(p)) }
            let near = frustum.rim(frustum.near), far = frustum.rim(frustum.far), eye = at([0, 0, 0])
            pen.fill(far.map(at), Theme.text.opacity(0.05))
            pen.line(far.map(at), Theme.secondary, width: 1.5, closed: true)
            for i in 0..<4 {
                pen.line([eye, at(near[i])], Theme.tertiary, width: 1, dash: [3, 4])
                pen.line([at(near[i]), at(far[i])], CameraInk.depth, width: 1.5)
            }
            // As faces de trás antes das da frente: pela abertura do corte aparece o avesso.
            for front in [false, true] {
                for face in FigureMath.boxFaces {
                    let ring = face.map { box[$0] }, normal = outward(ring, box)
                    guard (lens.facing(world(normal)) > 0) == front else { continue }
                    let kept = frustum.clip(ring)
                    guard kept.count > 2 else { continue }
                    pen.fill(kept.map(at), SolidInk.face(accent, normal: world(normal)).opacity(front ? 0.75 : 0.4))
                }
            }
            for edge in Frustum.edges {
                let a = box[edge[0]], b = box[edge[1]]
                pen.line([at(a), at(b)], Theme.secondary, width: 1, dash: [3, 3])
                if let span = frustum.span(a, b) { pen.line([at(FigureMath.lerp(a, b, span.from)), at(FigureMath.lerp(a, b, span.to))], Theme.text, width: 2) }
            }
            pen.fill(near.map(at), Theme.fail.opacity(0.16))
            pen.line(near.map(at), Theme.fail, width: 2, closed: true)
            pen.dot(eye, Theme.link, radius: 6)
            pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x, y: eye.y + 15), Theme.link, strong: true)
        }
    }

    /// A normal de um contorno, virada para fora da caixa.
    private func outward(_ ring: [[Double]], _ box: [[Double]]) -> [Double] {
        let normal = FigureMath.faceNormal(ring[0], ring[1], ring[2]), center = FigureMath.scale(FigureMath.add(box[0], box[6]), 0.5)
        return FigureMath.dot(normal, FigureMath.subtract(ring[0], center)) > 0 ? normal : FigureMath.scale(normal, -1)
    }

    private var screen: some View {
        MovingScene([spot.side, depth, frustum.field, frustum.near, frustum.far]) { moving in
            FigureScene(168, 122, label: lang.t("What the camera sees.", "O que a câmera vê.")) { pen in
                let box = Frustum.box(side: moving[0], depth: moving[1]), frustum = Frustum(field: moving[2], near: moving[3], far: moving[4])
                let corners = [CGPoint(x: 4, y: 18), CGPoint(x: 164, y: 18), CGPoint(x: 164, y: 118), CGPoint(x: 4, y: 118)]
                func at(_ p: [Double]) -> CGPoint { CGPoint(x: 84 + p[0] / p[2] / frustum.tall * 50, y: 68 - p[1] / p[2] / frustum.tall * 50) }
                pen.text(lang.t("what the camera sees", "o que a câmera vê"), CGPoint(x: 84, y: 7))
                pen.fill(corners, Theme.fill)
                for front in [false, true] {
                    for face in FigureMath.boxFaces {
                        let ring = face.map { box[$0] }, normal = outward(ring, box)
                        guard (FigureMath.dot(normal, FigureMath.scale(ring[0], -1)) > 1e-9) == front else { continue }
                        let kept = frustum.clip(ring)
                        guard kept.count > 2 else { continue }
                        pen.fill(kept.map(at), SolidInk.face(accent, normal: world(normal)).opacity(front ? 1 : 0.4))
                        pen.line(kept.map(at), Theme.text, width: 1, closed: true)
                    }
                }
                pen.line(corners, Theme.secondary, closed: true)
            }
        }
    }
}
