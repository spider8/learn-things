import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// Four numbers per point: the table that also moves and the division left for the end.
enum HomogeneousFigures: String, FigureGroup {
    case matrixChain = "matrix-chain"
    case clipToPanel = "clip-to-panel"

    var body: some View {
        switch self {
        case .matrixChain: MatrixChainFigure()
        case .clipToPanel: ClipToPanelFigure()
        }
    }
}

/// A table of four rows and four columns, with the point written to its right.
struct Matrix4: Equatable {
    var rows: [[Double]]

    static let identity = Matrix4(rows: [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])

    static func turnZ(_ degrees: Double) -> Matrix4 {
        let d = FigureMath.direction(degrees)
        return Matrix4(rows: [[d[0], -d[1], 0, 0], [d[1], d[0], 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]])
    }

    static func move(_ step: [Double]) -> Matrix4 {
        Matrix4(rows: [[1, 0, 0, step[0]], [0, 1, 0, step[1]], [0, 0, 1, step[2]], [0, 0, 0, 1]])
    }

    static func grow(_ k: Double) -> Matrix4 { Matrix4(rows: [[k, 0, 0, 0], [0, k, 0, 0], [0, 0, k, 0], [0, 0, 0, 1]]) }

    static func perspective(focal: Double, width: Double, height: Double, near: Double, far: Double) -> Matrix4 {
        let reach = far / (far - near)
        return Matrix4(rows: [[2 * focal / width, 0, 0, 0], [0, 2 * focal / height, 0, 0], [0, 0, reach, -near * reach], [0, 0, 1, 0]])
    }

    func column(_ i: Int) -> [Double] { rows.map { $0[i] } }

    func apply(_ p: [Double]) -> [Double] { rows.map { zip($0, p).map(*).reduce(0, +) } }

    /// The table on the right happens first.
    static func * (a: Matrix4, b: Matrix4) -> Matrix4 {
        let columns = (0..<4).map { a.apply(b.column($0)) }
        return Matrix4(rows: (0..<4).map { row in columns.map { $0[row] } })
    }
}

// MARK: The operations in a single table

struct MatrixChain: Equatable {
    enum Move: CaseIterable {
        case turn, shift, grow

        var matrix: Matrix4 {
            switch self {
            case .turn: .turnZ(90)
            case .shift: .move([100, 0, 0])
            case .grow: .grow(2)
            }
        }
    }

    /// In the order they happen.
    var order = Move.allCases
    var on: Set<Move> = [.turn, .shift]

    var active: [Move] { order.filter(on.contains) }
    var matrix: Matrix4 { active.reduce(.identity) { $1.matrix * $0 } }
    /// The piece goes past the 100 marks, and the scene moves away. The origin isn't enough:
    /// rotated after growing and moving, it stays at 100 and the piece's tip at 200.
    var goesFar: Bool { Self.corners(matrix).contains { $0.contains { abs($0) > 170 } } }

    /// The piece's corners and the tips of its arrows, in the world.
    static func corners(_ matrix: Matrix4) -> [[Double]] {
        let floor: [[Double]] = TurnAndMove.plan.map { $0 + [0] }, roof: [[Double]] = TurnAndMove.plan.map { $0 + [12] }
        let tips: [[Double]] = [[0, 0, 0], [38, 0, 0], [0, 38, 0], [0, 0, 38]]
        return (floor + roof + tips).map { Array(matrix.apply($0 + [1]).prefix(3)) }
    }

    static let size = CGSize(width: 380, height: 240)

    /// The whole scene in the drawing, from wherever one looks: the piece, the world axes and the
    /// place it came from. The edge clipping removed part of the piece in half of the views.
    static func lens(_ matrix: Matrix4, far: Double, basis: CameraBasis, middle: CGPoint) -> OrbitLens {
        let reach = 150 + 90 * far
        return OrbitLens(basis: basis, target: FigureMath.lerp([45, 50, 0], [85, 95, 0], far), scale: 1.5 - 0.55 * far, middle: CGPoint(x: middle.x, y: middle.y + 14 * far))
            .fitting(corners(matrix) + corners(.identity) + [[reach, 0, 0], [0, reach, 0]], in: size, margin: 18)
    }
}

private struct MatrixChainFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var view = OrbitView(azimuth: 20, elevation: 55)
    @State private var chain = MatrixChain()
    @State private var w = 1.0

    private let inks = [AxisPalette.x, AxisPalette.y, AxisPalette.z, TokenPalette.number]
    private var input: [Double] { [10, 0, 0, w] }

    /// The cosine of 90° arrives as 6e−17, and the table shows the zero that it is.
    private var matrix: Matrix4 { Matrix4(rows: chain.matrix.rows.map { $0.map { abs($0) < 1e-9 ? 0 : $0 } }) }

    var body: some View {
        VStack(spacing: 14) {
            operations
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { scene.frame(width: 380 * scale.figureScale); table }
                VStack(spacing: 14) { scene; table }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            LiveCode(products, reserving: [["x = 0 * 10 + -2 * 0 + 0 * 0 + 200 * 1; // 200"]])
            FigurePicker(label: "w", selection: $w, options: [(1, lang.t("point (w = 1)", "ponto (w = 1)")), (0, lang.t("vector (w = 0)", "vetor (w = 0)"))])
            OrbitControls(view: $view)
        }
    }

    // MARK: The controls

    private var operations: some View {
        HStack(spacing: 6) {
            ForEach(chain.order.indices, id: \.self) { i in
                if i > 0 {
                    Button { change { $0.order.swapAt(i - 1, i) } } label: { Image(systemName: "arrow.left.arrow.right") }
                        .help(lang.t("Swap the two", "Trocar as duas de lugar"))
                        .accessibilityLabel(lang.t("Swap “\(name(chain.order[i - 1]))” and “\(name(chain.order[i]))”", "Trocar “\(name(chain.order[i - 1]))” e “\(name(chain.order[i]))”"))
                }
                Toggle(name(chain.order[i]), isOn: Binding(get: { chain.on.contains(chain.order[i]) }, set: { isOn in
                    let move = chain.order[i]
                    change { if isOn { $0.on.insert(move) } else { $0.on.remove(move) } }
                }))
                .toggleStyle(.button)
                .fixedSize()
            }
        }
        .figureControls()
    }

    private func change(_ edit: (inout MatrixChain) -> Void) {
        withAnimation(still ? nil : .smooth(duration: 0.7)) { edit(&chain) }
    }

    private func name(_ move: MatrixChain.Move) -> String {
        switch move {
        case .turn: lang.t("turn 90°", "gira 90°")
        case .shift: lang.t("move 100", "move 100")
        case .grow: lang.t("scale 2", "escala 2")
        }
    }

    // MARK: What is read

    private var notes: [String] {
        let longest = lang.t("turn 90° × move 100 × scale 2 × point", "gira 90° × move 100 × escala 2 × ponto")
        return [sentence(longest, "(200, 0, 0)"), vector, nothing]
    }

    private var note: String {
        if chain.active.isEmpty { return nothing }
        if w == 0 { return vector }
        let written = (chain.active.reversed().map(name) + [lang.t("point", "ponto")]).joined(separator: " × ")
        return sentence(written, lang.point(Array(matrix.column(3).prefix(3))))
    }

    private var nothing: String { lang.t("With nothing switched on, the table returns the point as it came.", "Sem nenhuma operação, a tabela devolve o ponto como veio.") }
    private var vector: String { lang.t("With w = 0 the fourth column is multiplied by zero: the vector turns and stretches, and does not move.", "Com w = 0 a quarta coluna é multiplicada por zero: o vetor gira e estica, e não sai do lugar.") }

    private func sentence(_ product: String, _ origin: String) -> String {
        lang.t("Written from right to left: **\(product)**. The origin of the part went to \(origin).", "Escrita da direita para a esquerda: **\(product)**. A origem da peça foi para \(origin).")
    }

    private var products: [String] {
        zip(["x", "y", "z", "w"], matrix.rows).map { name, row in
            "\(name) = " + zip(row, input).map { "\(codeNumber($0)) * \(codeNumber($1))" }.joined(separator: " + ") + "; // \(codeNumber(matrix.apply(input)[["x", "y", "z", "w"].firstIndex(of: name)!]))"
        }
    }

    private var table: some View {
        let result = matrix.apply(input), names = ["X", "Y", "Z", lang.t("origin", "origem")]
        return Grid(horizontalSpacing: 4, verticalSpacing: 0) {
            GridRow {
                ForEach(0..<4, id: \.self) { cell(names[$0], inks[$0], inks[$0], strong: true, top: true) }
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                cell(w == 1 ? lang.t("point", "ponto") : lang.t("vector", "vetor"), Theme.secondary, nil)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                cell(lang.t("result", "saída"), Theme.secondary, nil)
            }
            ForEach(0..<4, id: \.self) { row in
                GridRow {
                    ForEach(0..<4, id: \.self) { cell(lang.number(matrix.rows[row][$0]), Theme.text, inks[$0], bottom: row == 3) }
                    Text(row == 1 ? "×" : " ").foregroundStyle(Theme.secondary)
                    cell(lang.number(input[row]), inks[row], nil, strong: true)
                    Text(row == 1 ? "=" : " ").foregroundStyle(Theme.secondary)
                    cell(lang.number(result[row]), Theme.text, nil, strong: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .fixedSize()
    }

    private func cell(_ text: String, _ ink: Color, _ ground: Color?, strong: Bool = false, top: Bool = false, bottom: Bool = false) -> some View {
        Text(text)
            .fontWeight(strong ? .bold : .medium)
            .foregroundStyle(ink)
            .fixedSize()
            .frame(width: 48 * scale.figureScale, height: 27 * scale.figureScale)
            .background(ground?.opacity(0.12) ?? .clear, in: UnevenRoundedRectangle(
                topLeadingRadius: top ? Theme.rowRadius : 0, bottomLeadingRadius: bottom ? Theme.rowRadius : 0,
                bottomTrailingRadius: bottom ? Theme.rowRadius : 0, topTrailingRadius: top ? Theme.rowRadius : 0))
    }

    // MARK: The scene

    private var scene: some View {
        OrbitScene(MatrixChain.size.width, MatrixChain.size.height, view: $view, scale: 1, moving: matrix.rows.prefix(3).flatMap { $0 } + [w, chain.goesFar ? 1 : 0], label: lang.t(
            "The part after the operations. Its origin is at \(lang.point(Array(matrix.column(3).prefix(3)))), and the result is \(lang.point(Array(matrix.apply(input).prefix(3)))).",
            "A peça depois das operações. A origem dela está em \(lang.point(Array(matrix.column(3).prefix(3)))), e o resultado é \(lang.point(Array(matrix.apply(input).prefix(3)))).")) { pen, view, moving in
            // The scene moves away when the piece goes far; the 100 marks on the axes say how much.
            let matrix = Matrix4(rows: (0..<3).map { Array(moving[$0 * 4..<$0 * 4 + 4]) } + [[0, 0, 0, 1]]), w = moving[12], far = moving[13]
            let lens = MatrixChain.lens(matrix, far: far, basis: view.basis, middle: view.middle)
            func at(_ p: [Double]) -> CGPoint { lens.point(Array(matrix.apply(p + [1]).prefix(3))) }
            pen.axes(lens, [150 + 90 * far, 150 + 90 * far, 32 + 8 * far])
            for reach in far > 0.5 ? [100.0, 200] : [100] {
                for spot in [[reach, 0, 0], [0, reach, 0]] where FigureMath.length(FigureMath.subtract(spot, Array(matrix.column(3).prefix(3)))) > 30 {
                    pen.dot(lens.point(spot), Theme.secondary, radius: 2.5)
                    pen.text(lang.number(reach), CGPoint(x: lens.point(spot).x + (spot[0] > 0 ? 2 : -14), y: lens.point(spot).y - 11))
                }
            }
            pen.line(TurnAndMove.plan.map { lens.point($0 + [0]) }, Theme.secondary, width: 1.2, dash: [3, 4], closed: true)
            let low = TurnAndMove.plan.map { Array(matrix.apply($0 + [0, 1]).prefix(3)) }, high = TurnAndMove.plan.map { Array(matrix.apply($0 + [12, 1]).prefix(3)) }
            let walls = low.indices.map { i in let j = (i + 1) % low.count; return [low[i], low[j], high[j], high[i]] }
            for ring in [walls[1], walls[2], walls[0], walls[3], walls[4], walls[5], high] where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
                pen.face(ring, lens, accent, opacity: 1)
            }
            for i in 0..<3 { pen.arrow(at([0, 0, 0]), at((0..<3).map { $0 == i ? 38.0 : 0 }), inks[i], width: 2.5) }
            pen.dot(at([0, 0, 0]), TokenPalette.number, radius: 5.5)
            let result = Array(matrix.apply([10, 0, 0, w]).prefix(3))
            if w > 0.5 {
                pen.dot(lens.point(result), Theme.text, radius: 4.5)
                pen.text("P", CGPoint(x: lens.point(result).x + 11, y: lens.point(result).y + 9), Theme.text, strong: true)
            } else {
                pen.arrow(lens.point([0, 0, 0]), lens.point(result), Theme.text, width: 3)
            }
        }
    }
}

// MARK: Before and after dividing

/// A camera point in the perspective table, with f = 200, a 640 × 400 drawing, near 10 and far 1000.
struct ClipSpace: Equatable {
    enum Fate { case inside, behind, tooNear, aside }

    static let matrix = Matrix4.perspective(focal: 200, width: 640, height: 400, near: 10, far: 1000)
    static let start = [80.0, 20, 100]

    var point = start

    var clip: [Double] { Self.matrix.apply(point + [1]) }
    /// Without asking whether it could: a clipped point shouldn't get here.
    var divided: [Double] { clip.prefix(3).map { $0 / clip[3] } }
    var screen: [Double] { [320 + 320 * divided[0], 200 - 200 * divided[1]] }

    var fate: Fate {
        let c = clip
        if c[3] <= 0 { return .behind }
        if c[2] < 0 { return .tooNear }
        return abs(c[0]) <= c[3] && abs(c[1]) <= c[3] ? .inside : .aside
    }
}

private struct ClipToPanelFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var space = ClipSpace()
    @State private var step = 2
    @State private var grabbed = false

    private static let samples: [[Double]] = [ClipSpace.start, [80, 20, 300], [150, 20, 60], [80, 20, -20]]
    private var shown: Int { min(photographed ?? step, 3) }
    private var kept: Bool { space.fate == .inside }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    Toggle([lang.t("at 100", "a 100"), lang.t("at 300", "a 300"), lang.t("off to the side", "fora de lado"), lang.t("behind the eye", "atrás do olho")][i],
                           isOn: Binding(get: { space.point == Self.samples[i] }, set: { _ in withAnimation(still ? nil : .smooth(duration: 0.5)) { space.point = Self.samples[i] } }))
                        .toggleStyle(.button)
                        .fixedSize()
                }
            }
            .figureControls()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { ForEach(0..<4, id: \.self) { chip($0) } }
                Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                    GridRow { chip(0); chip(1) }
                    GridRow { chip(2); chip(3) }
                }
            }
            scene
            FigureNote(note, color: kept || shown == 0 ? Theme.secondary : Theme.fail, reserving: reserved, lines: .center).frame(maxWidth: 560)
            FigurePlayer(step: Binding(get: { shown }, set: { step = $0 }), count: 4, pace: .milliseconds(2200))
        }
    }

    // MARK: What is read

    private func chip(_ i: Int) -> some View {
        let gone = i > 1 && !kept
        let value = switch i {
        case 0: lang.point(space.point + [1])
        case 1: lang.point(space.clip, 1)
        case 2: gone ? lang.t("clipped", "recortado") : lang.point(space.divided, 3)
        default: gone ? lang.t("clipped", "recortado") : lang.point(space.screen, 0)
        }
        return StageChip(name: [lang.t("camera (w = 1)", "câmera (w = 1)"), lang.t("after the table", "depois da tabela"), lang.t("divided by w", "dividido por w"), lang.t("screen", "tela")][i],
                         value: value, ink: gone ? Theme.fail : Theme.text, lit: i == shown, width: 164) { step = i }
    }

    private var note: String { text(space, shown) }

    private var reserved: [String] { Self.samples.flatMap { p in (0..<4).map { text(ClipSpace(point: p), $0) } } }

    private func text(_ space: ClipSpace, _ step: Int) -> String {
        let c = space.clip, w = lang.number(c[3]), u = lang.number(space.screen[0], 0)
        switch (step, space.fate) {
        case (0, _): return lang.t("The point seen by the camera, with a 1 as the fourth number. Drag it in the drawing on the left.", "O ponto visto da câmera, com 1 no quarto número. Arraste-o no desenho da esquerda.")
        case (1, .inside): return lang.t("w took the depth, \(w). x and y are between −w and w, and z is between 0 and w: the point stays.", "w ficou com a profundidade, \(w). x e y estão entre −w e w, e z entre 0 e w: o ponto fica.")
        case (1, .behind): return lang.t("w is \(w), and no number is above −w and below w at the same time. The point is out.", "w é \(w), e nenhum número é maior que −w e menor que w ao mesmo tempo. O ponto sai.")
        case (1, .tooNear): return lang.t("z is \(lang.number(c[2], 1)), below 0: the point is in front of the near plane. It is out.", "z é \(lang.number(c[2], 1)), menor que 0: o ponto está antes do plano próximo. Ele sai.")
        case (1, .aside):
            let across = abs(c[0]) > c[3], name = across ? "x" : "y", value = lang.number(c[across ? 0 : 1], 1)
            return lang.t("\(name) is \(value), outside the range from −\(w) to \(w). The point is out.", "\(name) é \(value), fora do intervalo de −\(w) a \(w). O ponto sai.")
        case (2, .inside): return lang.t("Everything divided by \(w). The rays that left the eye are now parallel, and the far end got squeezed.", "Tudo dividido por \(w). Os raios que saíam do olho ficaram paralelos, e o fundo se espremeu.")
        case (2, _): return lang.t("The point left before the division, and there is nothing to divide.", "O ponto saiu antes da divisão, e não há o que dividir.")
        case (_, .inside):
            let d = space.divided
            return lang.t("320 + 320 × \(lang.number(d[0], 3)) = \(u), and 200 − 200 × \(lang.number(d[1], 3)) = \(lang.number(space.screen[1], 0)): what projectPerspective returns.",
                          "320 + 320 × \(lang.number(d[0], 3)) = \(u), e 200 − 200 × \(lang.number(d[1], 3)) = \(lang.number(space.screen[1], 0)): o que projectPerspective devolve.")
        case (_, .behind): return lang.t("Divided anyway, it would land at u = \(u), on the wrong side.", "Dividido mesmo assim, ele cairia em u = \(u), do lado errado.")
        case (_, _): return lang.t("Divided anyway, it would land at u = \(u) and v = \(lang.number(space.screen[1], 0)): it does not show.", "Dividido mesmo assim, ele cairia em u = \(u) e v = \(lang.number(space.screen[1], 0)): não aparece.")
        }
    }

    // MARK: The drawing

    private let unit = 0.44, eye = CGPoint(x: 102, y: 214)
    private func at(_ x: Double, _ z: Double) -> CGPoint { CGPoint(x: eye.x + x * unit, y: eye.y - z * unit) }

    private func drag(_ spot: CGPoint) {
        grabbed = true
        func snap(_ value: Double, _ range: ClosedRange<Double>) -> Double { min(range.upperBound, max(range.lowerBound, (value / 10).rounded() * 10)) }
        let z = snap((eye.y - spot.y) / unit, -40...400)
        space.point = [snap((spot.x - eye.x) / unit, -210...210), 20, z == 0 ? 10 : z]
    }

    private var scene: some View {
        MovingScene(space.point) { p in
            FigureScene(400, 244, label: "\(lang.t("Before and after the division.", "Antes e depois da divisão.")) \(note)", onDrag: drag, onRelease: { grabbed = false }) { pen in
                camera(pen, p)
                if shown < 3 { box(pen, p) } else { screen(pen, p) }
            }
        }
        .pointerStyle(grabbed ? .grabActive : .grabIdle)
    }

    private let depths = Array(stride(from: 50.0, through: 400, by: 50)), slopes = [-1.6, -0.8, 0, 0.8, 1.6]

    /// The camera seen from above, up to depth 400: the far plane, at 1000, is outside the drawing.
    private func camera(_ pen: FigurePen, _ p: [Double]) {
        let top = 400.0, side = 220.0, half = side / 1.6
        pen.text(lang.t("camera, from above", "câmera, de cima"), CGPoint(x: eye.x, y: 9), strong: true)
        pen.fill([at(-16, 10), at(16, 10), at(side, half), at(side, top), at(-side, top), at(-side, half)], Theme.text.opacity(0.06))
        for z in depths { pen.line([at(-min(side, 1.6 * z), z), at(min(side, 1.6 * z), z)], CameraInk.depth.opacity(0.55), width: 1) }
        for slope in slopes {
            let end = slope == 0 ? top : min(top, side / abs(slope))
            pen.line([at(slope * 10, 10), at(slope * end, end)], abs(slope) == 1.6 ? Theme.text : Theme.tertiary, width: abs(slope) == 1.6 ? 1.8 : 1)
        }
        pen.line([at(-16, 10), at(16, 10)], Theme.fail, width: 2.5)
        if shown == 1, p[2] > 0 {
            let reach = min(side, 1.6 * p[2])
            pen.line([at(-reach, p[2]), at(reach, p[2])], TokenPalette.op, width: 2.5)
            if 1.6 * p[2] <= side {
                pen.text("−w", CGPoint(x: at(-reach, p[2]).x - 5, y: at(0, p[2]).y), TokenPalette.op, anchor: .trailing, strong: true)
                pen.text("w", CGPoint(x: at(reach, p[2]).x + 5, y: at(0, p[2]).y), TokenPalette.op, anchor: .leading, strong: true)
            }
        }
        pen.dot(eye, Theme.link, radius: 5.5)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x - 10, y: eye.y + 2), Theme.link, anchor: .trailing, strong: true)
        pen.dot(at(p[0], p[2]), kept ? TokenPalette.number : Theme.fail, radius: 6)
        pen.text("P", CGPoint(x: at(p[0], p[2]).x + (p[0] > 180 ? -13 : 13), y: at(p[0], p[2]).y - 8), kept ? TokenPalette.number : Theme.fail, strong: true)
    }

    /// The same piece of the world after the division: x from −1 to 1 sideways, z from 0 to 1 upward.
    private func box(_ pen: FigurePen, _ p: [Double]) {
        func spot(_ x: Double, _ z: Double) -> CGPoint { CGPoint(x: 308 + x * 76, y: 214 - z * 176) }
        let ready = shown == 2
        func ink(_ color: Color) -> Color { color.opacity(ready ? 1 : 0.35) }
        pen.text(lang.t("divided by w", "dividido por w"), CGPoint(x: 308, y: 9), ready ? Theme.text : Theme.tertiary, strong: true)
        pen.fill([spot(-1, 0), spot(1, 0), spot(1, 1), spot(-1, 1)], Theme.text.opacity(0.06))
        for z in depths { pen.line([spot(-1, stored(z)), spot(1, stored(z))], ink(CameraInk.depth.opacity(0.55)), width: 1) }
        for slope in slopes { pen.line([spot(slope / 1.6, 0), spot(slope / 1.6, 1)], ink(abs(slope) == 1.6 ? Theme.text : Theme.tertiary), width: abs(slope) == 1.6 ? 1.8 : 1) }
        pen.line([spot(-1, 1), spot(1, 1)], ink(Theme.text), width: 1.8)
        pen.line([spot(-1, 0), spot(1, 0)], ink(Theme.fail), width: 2.5)
        for (x, name) in [(-1.0, "−1"), (0, "0"), (1, "1")] { pen.text(name, CGPoint(x: spot(x, 0).x, y: 226), ready ? Theme.secondary : Theme.tertiary) }
        pen.text("z = 1", CGPoint(x: spot(-1, 1).x, y: spot(0, 1).y - 9), ready ? Theme.secondary : Theme.tertiary, anchor: .leading)
        pen.text("z = 0", CGPoint(x: spot(-1, 0).x + 5, y: spot(0, 0).y - 9), ready ? Theme.secondary : Theme.tertiary, anchor: .leading)
        if ready, kept {
            let now = ClipSpace(point: p).divided
            pen.dot(spot(now[0], now[2]), TokenPalette.number, radius: 6)
            pen.text("P", CGPoint(x: spot(now[0], now[2]).x + 13, y: spot(now[0], now[2]).y + 10), TokenPalette.number, strong: true)
        }
    }

    private func stored(_ z: Double) -> Double { ClipSpace(point: [0, 0, z]).divided[2] }

    private func screen(_ pen: FigurePen, _ p: [Double]) {
        func spot(_ u: Double, _ v: Double) -> CGPoint { CGPoint(x: 222 + u * 0.27, y: 66 + v * 0.27) }
        let corners = [spot(0, 0), spot(640, 0), spot(640, 400), spot(0, 400)]
        pen.text(lang.t("screen, 640 × 400", "tela, 640 × 400"), CGPoint(x: 308, y: 9), Theme.text, strong: true)
        pen.fill(corners, Theme.fill)
        pen.line(corners, Theme.text, width: 1.8, closed: true)
        pen.line([spot(320, 0), spot(320, 400)], Theme.tertiary, width: 1, dash: [3, 4])
        pen.line([spot(0, 200), spot(640, 200)], Theme.tertiary, width: 1, dash: [3, 4])
        guard kept else { return }
        let now = ClipSpace(point: p).screen
        pen.dot(spot(now[0], now[1]), TokenPalette.number, radius: 6)
        pen.text("P", CGPoint(x: spot(now[0], now[1]).x + (now[0] > 560 ? -13 : 13), y: spot(now[0], now[1]).y - 9), TokenPalette.number, strong: true)
    }
}
