import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum TurnFigures: String, FigureGroup {
    case turnPoint = "turn-point"
    case rotationOrder = "rotation-order"
    case turnOrMove = "turn-or-move"

    var body: some View {
        switch self {
        case .turnPoint: TurnPointFigure()
        case .rotationOrder: RotationOrderFigure()
        case .turnOrMove: TurnOrMoveFigure()
        }
    }
}

// MARK: Rotating a point

/// The plane seen from above: the two arrows rotate, and the point follows the same recipe on top of them.
private struct TurnPointFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var angle = 30.0
    @State private var point = [40.0, 20]
    @State private var touched: Int?
    @State private var grabbed = false
    private let middle = CGPoint(x: 145, y: 145), unit = 1.85

    private var turned: [Double] { FigureMath.turnZ(point + [0], angle) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach([0.0, 30, 90, 180], id: \.self) { value in
                    Toggle(lang.number(value) + "°", isOn: Binding(get: { angle == value }, set: { _ in
                        withAnimation(still ? nil : .smooth(duration: 0.7)) { angle = value }
                    }))
                    .toggleStyle(.button)
                }
            }
            .figureControls()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 26) { scene.frame(width: 290 * scale.figureScale); matrix }
                VStack(spacing: 14) { scene; matrix }
            }
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Angle", "Ângulo"), value: $angle, range: -180...180, step: 5, text: lang.number(angle) + "°")
                ForEach(0..<2, id: \.self) { i in
                    FigureSlider(label: ["x", "y"][i], value: Binding(get: { point[i] }, set: { value in
                        guard point[i] != value else { return }
                        touched = i
                        point[i] = value
                    }), range: -50...50, step: 5, text: lang.number(point[i]))
                }
            }
            LiveCode(code(angle), reserving: [code(-175)])
            FigureNote(note, reserving: [note], lines: .center).frame(maxWidth: 560)
        }
    }

    private func code(_ angle: Double) -> [String] {
        ["direction(\(codeNumber(angle))); // \(codeList(FigureMath.direction(angle), 3))",
         "direction(\(codeNumber(angle)) + 90); // \(codeList(FigureMath.direction(angle + 90), 3))"]
    }

    private var note: String {
        let length = lang.number(FigureMath.length(point), 2)
        return lang.t("The point goes from \(lang.point(point)) to \(lang.point([turned[0], turned[1]])). The distance to the origin stays at \(length).",
                      "O ponto vai de \(lang.point(point)) a \(lang.point([turned[0], turned[1]])). A distância até a origem continua \(length).")
    }

    private var matrix: some View {
        let arrows = [FigureMath.direction(angle), FigureMath.direction(angle + 90)]
        return WeightMatrix(columns: [
            .init(name: lang.t("arrow X", "seta X"), ink: AxisPalette.x, weights: arrows[0].map(clean), input: point[0]),
            .init(name: lang.t("arrow Y", "seta Y"), ink: AxisPalette.y, weights: arrows[1].map(clean), input: point[1]),
        ], rows: ["x′", "y′"], lit: touched, widest: ("arrow X", "= −70,71"), write: { lang.number($0, 3) })
    }

    /// Sines and cosines of 90° arrive as 6e−17, and the table shows the zero that they are.
    private func clean(_ value: Double) -> Double { abs(value) < 1e-12 ? 0 : value }

    private func at(_ p: [Double]) -> CGPoint { CGPoint(x: middle.x + p[0] * unit, y: middle.y + p[1] * unit) }

    private var scene: some View {
        MovingScene([angle] + point) { values in
            FigureScene(290, 290, label: lang.t(
                "The two arrows turned by \(lang.number(angle))°. The point \(lang.point(point)) lands on \(lang.point([turned[0], turned[1]])).",
                "As duas setas giradas de \(lang.number(angle))°. O ponto \(lang.point(point)) cai em \(lang.point([turned[0], turned[1]]))."), onDrag: drag, onRelease: { grabbed = false }) { draw($0, values[0], [values[1], values[2]]) }
        }
        .pointerStyle(grabbed ? .grabActive : .grabIdle)
    }

    private func drag(_ spot: CGPoint) {
        grabbed = true
        guard hypot(spot.x - middle.x, spot.y - middle.y) > 8 else { return }
        let start = FigureMath.length(point) > 0 ? atan2(point[1], point[0]) : 0
        let turn = (atan2(spot.y - middle.y, spot.x - middle.x) - start) * 180 / .pi
        let rounded = (turn / 5).rounded() * 5
        angle = rounded > 180 ? rounded - 360 : rounded < -180 ? rounded + 360 : rounded
    }

    private func draw(_ pen: FigurePen, _ angle: Double, _ p: [Double]) {
        let inks = [AxisPalette.x, AxisPalette.y], reach = 68.0
        let old = [[1.0, 0], [0, 1]], new = [FigureMath.direction(angle), FigureMath.direction(angle + 90)]
        for i in 0..<2 {
            pen.line([at([0, 0]), at(FigureMath.scale(old[i], reach))], inks[i].opacity(0.45), width: 1.2, dash: [4, 4])
            // A rotated arrow that lands on the old one gets only its own name.
            if new.allSatisfy({ FigureMath.dot($0, old[i]) < 0.96 }) { pen.text(["x", "y"][i], at(FigureMath.scale(old[i], reach + 5.5)), inks[i].opacity(0.8)) }
        }
        // The recipe before rotating, dimmed.
        let corner = [p[0], 0.0]
        pen.line([at([0, 0]), at(corner), at(p)], Theme.tertiary, width: 1.5, dash: [2, 4])
        for i in 0..<2 {
            pen.line([at([0, 0]), at(FigureMath.scale(new[i], reach))], inks[i].opacity(0.5), width: 1.2)
            pen.text(["X", "Y"][i], at(FigureMath.scale(new[i], reach + 5.5)), inks[i], strong: true)
        }
        let first = FigureMath.scale(new[0], p[0]), last = FigureMath.add(first, FigureMath.scale(new[1], p[1]))
        let size = FigureMath.length(p)
        if size > 0 {
            let start = atan2(p[1], p[0]) * 180 / .pi
            pen.arc(at([0, 0]), radius: size * unit, from: start, to: start + angle, Theme.secondary)
        }
        pen.arrow(at([0, 0]), at(first), inks[0], width: 3.5)
        pen.arrow(at(first), at(last), inks[1], width: 3.5)
        pen.dot(at([0, 0]), Theme.secondary, radius: 3)
        pen.dot(at(p), Theme.secondary, radius: 5, hollow: true)
        pen.dot(at(last), Theme.text, radius: 5.5)
    }
}

// MARK: The order of the rotations

/// What the two orders give for a view. Half a turn leaves the second camera's horizon level, but
/// it ends up below the floor: a level horizon doesn't mean the order made no difference.
enum RotationOrder {
    case same, below, leaning(Double)

    init(_ view: OrbitView) {
        let right = FigureMath.cameraBasis(view.azimuth, view.elevation), swapped = FigureMath.swappedBasis(view.azimuth, view.elevation)
        let tilt = FigureMath.horizonTilt(swapped)
        let apart = zip(right.right + right.up + right.forward, swapped.right + swapped.up + swapped.forward).map { abs($0 - $1) }.max() ?? 0
        self = apart < 1e-3 ? .same : tilt < 0.05 ? .below : .leaning(tilt)
    }

    func note(_ lang: AppLanguage) -> String {
        switch self {
        case .same: lang.t("With one of the two angles at zero, the order makes no difference.", "Com um dos dois ângulos em zero, a ordem não faz diferença.")
        case .below: lang.t("Halfway around, the horizon is level in both. The order still matters: the second camera looks **from below**.", "Com meia volta, o horizonte fica reto nas duas. A ordem ainda faz diferença: a segunda câmera olha **por baixo**.")
        case .leaning(let tilt): lang.t("The same two angles in both. On the right the horizon leans **\(lang.number(tilt, 1))°**.", "Os mesmos dois ângulos nas duas. À direita o horizonte entorta **\(lang.number(tilt, 1))°**.")
        }
    }
}

/// Two cameras with the same angles: the course's, which tilts and then turns around, and the
/// swapped-order one.
private struct RotationOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView.isometric

    private var tilt: Double { FigureMath.horizonTilt(FigureMath.swappedBasis(view.azimuth, view.elevation)) }

    var body: some View {
        VStack(spacing: 14) {
            OrbitScene(424, 238, view: $view, scale: 1.7, target: [0, 0, 18], middle: CGPoint(x: 104, y: 138), label: lang.t(
                "Two cameras on the same cube. Tilt then orbit: level horizon. Orbit then tilt: the horizon leans \(lang.number(tilt, 1))°.",
                "Duas câmeras no mesmo cubo. Inclina e depois dá a volta: horizonte reto. Dá a volta e depois inclina: o horizonte entorta \(lang.number(tilt, 1))°.")) { pen, lens, _ in
                pen.text(lang.t("tilts, then goes around", "inclina, depois dá a volta"), CGPoint(x: 104, y: 9), Theme.text, strong: true)
                pen.text(lang.t("goes around, then tilts", "dá a volta, depois inclina"), CGPoint(x: 320, y: 9), Theme.text, strong: true)
                pen.line([CGPoint(x: 212, y: 0), CGPoint(x: 212, y: 238)], Theme.hairline, width: 1)
                world(pen, lens, FigureMath.horizonTilt(lens.basis))
                // The view comes from the basis, not from the state, so the second camera follows
                // the first one's animation.
                let azimuth = atan2(-lens.basis.right[1], lens.basis.right[0]) * 180 / .pi, elevation = asin(min(1, max(-1, -lens.basis.forward[2]))) * 180 / .pi
                let swapped = FigureMath.swappedBasis(azimuth, elevation)
                world(pen, OrbitLens(basis: swapped, target: [0, 0, 18], scale: 1.7, middle: CGPoint(x: 320, y: 138)), FigureMath.horizonTilt(swapped))
            }
            FigureNote(RotationOrder(view).note(lang), reserving: [RotationOrder.below.note(lang), RotationOrder.leaning(26.6).note(lang)], lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    private func world(_ pen: FigurePen, _ lens: OrbitLens, _ tilt: Double) {
        horizon(pen, lens, tilt)
        let ground = [[-36.0, -36, 0], [36, -36, 0], [36, 36, 0], [-36, 36, 0]].map(lens.point)
        pen.fill(ground, Theme.text.opacity(0.05))
        pen.line(ground, Theme.tertiary, width: 1, closed: true)
        for step in [-12.0, 12] {
            pen.line([lens.point([-36, step, 0]), lens.point([36, step, 0])], Theme.tertiary.opacity(0.6), width: 1)
            pen.line([lens.point([step, -36, 0]), lens.point([step, 36, 0])], Theme.tertiary.opacity(0.6), width: 1)
        }
        let cube = Block(origin: [-13, -13, 0], size: [26, 26, 26]).corners
        for ring in FigureMath.boxFaces.map({ $0.map { cube[$0] } }) where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
            pen.face(ring, lens, accent, opacity: 1)
        }
        pen.arrow(lens.point([0, 0, 26]), lens.point([0, 0, 50]), AxisPalette.z, width: 2.5)
    }

    /// The horizon is the screen line perpendicular to the world's Z; it passes behind the scene.
    private func horizon(_ pen: FigurePen, _ lens: OrbitLens, _ tilt: Double) {
        let slope = FigureMath.horizonSlope(lens.basis), ink = tilt < 0.05 ? Theme.pass : Theme.fail
        let center = CGPoint(x: lens.middle.x + sin(slope) * 60, y: lens.middle.y - cos(slope) * 60)
        func along(_ t: Double, _ angle: Double) -> CGPoint { CGPoint(x: center.x + t * cos(angle), y: center.y + t * sin(angle)) }
        pen.line([along(-70, 0), along(70, 0)], Theme.tertiary, width: 1, dash: [3, 4])
        pen.line([along(-70, slope), along(70, slope)], ink, width: 2.5)
        pen.text(tilt < 0.05 ? lang.t("level horizon", "horizonte reto") : lang.t("leans \(lang.number(tilt, 1))°", "torto \(lang.number(tilt, 1))°"), CGPoint(x: lens.middle.x, y: 226), ink, strong: true)
    }
}

// MARK: Rotate and move

/// The L-shaped piece and the two operations, in both orders.
struct TurnAndMove {
    var turnFirst = true
    var angle = 90.0
    var shift = 100.0

    static let plan = [[0.0, 0], [10, 0], [10, 20], [20, 20], [20, 30], [0, 30]]
    static let corner = [10.0, 0, 0]

    /// Where a point of the piece is at `progress`: 0 at the start, 1 after the first operation, 2
    /// after the second.
    func place(_ p: [Double], _ progress: Double) -> [Double] {
        let first = min(max(progress, 0), 1), second = min(max(progress - 1, 0), 1)
        let turn = angle * (turnFirst ? first : second), move = [shift * (turnFirst ? second : first), 0, 0]
        return turnFirst ? FigureMath.add(FigureMath.turnZ(p, turn), move) : FigureMath.turnZ(FigureMath.add(p, move), turn)
    }
}

private struct TurnOrMoveFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureStep) private var photographed
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var view = OrbitView(azimuth: 20, elevation: 55)
    @State private var act = TurnAndMove()
    @State private var step = 2

    private var shown: Int { min(photographed ?? step, 2) }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Order", "Ordem"), selection: $act.turnFirst, options: [
                (true, lang.t("turn, then move", "girar e depois mover")), (false, lang.t("move, then turn", "mover e depois girar")),
            ])
            scene
            stages
            FigurePlayer(step: Binding(get: { shown }, set: { next in withAnimation(still ? nil : .smooth(duration: 0.9)) { step = next } }), count: 3, pace: .milliseconds(1400))
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Turn", "Giro"), value: $act.angle, range: 0...120, step: 15, text: lang.number(act.angle) + "°")
                FigureSlider(label: lang.t("Shift in X", "Mover em X"), value: $act.shift, range: 0...100, step: 10, text: lang.number(act.shift))
            }
            OrbitControls(view: $view)
        }
    }

    private var notes: [String] {
        [lang.t("The part turns where it is, around the origin, and only then leaves for its place.", "A peça gira onde está, em volta da origem, e só depois vai para o lugar dela."),
         lang.t("The part has already left the origin, and the turn swings it around: it sweeps a wide arc.", "A peça já saiu da origem, e o giro a leva junto: ela varre um arco largo."),
         lang.t("With no shift, the two orders give the same result: the part only turns around the origin.", "Sem mover, as duas ordens dão o mesmo resultado: a peça só gira em volta da origem."),
         lang.t("With no turn, the two orders give the same result: the part only slides along X.", "Sem girar, as duas ordens dão o mesmo resultado: a peça só anda em X."),
         lang.t("With no turn and no shift, the part stays where it was.", "Sem girar e sem mover, a peça fica onde estava.")]
    }

    private var note: String {
        switch (act.angle, act.shift) {
        case (0, 0): notes[4]
        case (_, 0): notes[2]
        case (0, _): notes[3]
        default: notes[act.turnFirst ? 0 : 1]
        }
    }

    /// The piece's corner (10; 0; 0) at each moment.
    private var stages: some View {
        let turn = lang.t("turned \(lang.number(act.angle))°", "girou \(lang.number(act.angle))°"), move = lang.t("moved \(lang.number(act.shift))", "moveu \(lang.number(act.shift))")
        let titles = [lang.t("start", "começo")] + (act.turnFirst ? [turn, move] : [move, turn])
        return HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                if i > 0 { FigureArrow() }
                VStack(spacing: 3) {
                    Text(titles[i]).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    ZStack {
                        Text("[−103,9]").hidden()
                        Text(lang.point(Array(act.place(TurnAndMove.corner, Double(i)).prefix(2)), 0)).foregroundStyle(Theme.text)
                    }
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                }
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
                .frame(minWidth: 88 * scale.figureScale)
                .background(accent.opacity(i == shown ? 0.24 : 0.05), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
        .fixedSize()
    }

    private var scene: some View {
        OrbitScene(400, 272, view: $view, scale: 1.5, target: [25, 45, 0], middle: CGPoint(x: 200, y: 132), moving: [Double(shown), act.angle, act.shift], label: lang.t(
            "An L-shaped part. Its marked corner is now at \(lang.point(act.place(TurnAndMove.corner, Double(shown)), 1)).",
            "Uma peça em L. O canto marcado dela está agora em \(lang.point(act.place(TurnAndMove.corner, Double(shown)), 1)).")) { pen, lens, moving in
            let act = TurnAndMove(turnFirst: act.turnFirst, angle: moving[1], shift: moving[2]), now = moving[0]
            pen.axes(lens, [122, 122, 36], only: [0, 1])
            func outline(_ progress: Double) -> [CGPoint] { TurnAndMove.plan.map { lens.point(act.place($0 + [0], progress)) } }
            for stop in [0.0, 1] where now > stop { pen.line(outline(stop), Theme.secondary, width: 1.2, dash: [3, 4], closed: true) }
            solid(pen, lens, act, now)
            pen.axes(lens, [122, 122, 36], only: [2])
            // The marked corner's trail, up to where it has gone.
            if now > 0 { pen.line((0...60).map { lens.point(act.place(TurnAndMove.corner, now * Double($0) / 60)) }, TokenPalette.number, width: 2) }
            pen.dot(lens.point(act.place(TurnAndMove.corner, now)), TokenPalette.number, radius: 5)
        }
    }

    private func solid(_ pen: FigurePen, _ lens: OrbitLens, _ act: TurnAndMove, _ now: Double) {
        let low = TurnAndMove.plan.map { act.place($0 + [0], now) }, high = TurnAndMove.plan.map { act.place($0 + [12], now) }
        let walls = low.indices.map { i in let j = (i + 1) % low.count; return [low[i], low[j], high[j], high[i]] }
        // The L's two inner walls first: the rest can cover them, and they cover nothing.
        for ring in [walls[1], walls[2], walls[0], walls[3], walls[4], walls[5], high] where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
            pen.face(ring, lens, accent, opacity: 1)
        }
    }
}
