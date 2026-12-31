import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum IsoFigures: String, FigureGroup {
    case isoWeights = "iso-weights"
    case lineOfSight = "line-of-sight"
    case ringOrder = "ring-order"

    var body: some View {
        switch self {
        case .isoWeights: IsoWeightsFigure()
        case .lineOfSight: LineOfSightFigure()
        case .ringOrder: RingOrderFigure()
        }
    }

    /// The matrix columns: where on screen a step of length 1 along each axis goes.
    nonisolated static let columns: [(axis: String, u: Double, v: Double)] = [
        ("x", 3.0.squareRoot() / 2, 0.5), ("y", -3.0.squareRoot() / 2, 0.5), ("z", 0, -1),
    ]

    /// Whose tip is grabbed when several are in the same place: that of the axis closest to the
    /// drag's direction.
    nonisolated static func axis(among candidates: [Int], along move: CGVector) -> Int? {
        candidates.max { abs(columns[$0].u * move.dx + columns[$0].v * move.dy) < abs(columns[$1].u * move.dx + columns[$1].v * move.dy) }
    }

    /// The three terms of each matrix row, in x, y, z order.
    nonisolated static func shares(_ p: [Double]) -> (u: [Double], v: [Double]) {
        (columns.enumerated().map { $1.u * p[$0] }, columns.enumerated().map { $1.v * p[$0] })
    }
}

/// The three chained arrows and the matrix they are: changing one coordinate only changes its column.
private struct IsoWeightsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var point = [40.0, 40, 15]
    @State private var touched: Int?
    @State private var grabbed: Int?
    /// Where the drag started, while it's unknown which of the coinciding tips it pulls.
    @State private var pressed: CGPoint?
    private let inks = [AxisPalette.x, AxisPalette.y, AxisPalette.z]
    private let origin = CGPoint(x: 140, y: 156), unit = 1.2
    private let samples: [[Double]] = [[40, 40, 15], [1, 0, 0], [15, 15, 15]]

    var body: some View {
        let total = FigureMath.iso(point)
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(samples, id: \.self) { sample in
                    Toggle(codeList(sample), isOn: Binding(get: { point == sample }, set: { _ in
                        touched = nil
                        withAnimation(still ? nil : .smooth(duration: 0.5)) { point = sample }
                    }))
                    .toggleStyle(.button)
                }
            }
            .figureControls()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 26) { scene(total).frame(width: 280 * scale.figureScale); matrix }
                VStack(spacing: 16) { scene(total); matrix }
            }
            VStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    FigureSlider(label: ["x", "y", "z"][i], value: Binding(get: { point[i] }, set: { set(i, $0) }), range: -60...60, step: 5, text: lang.number(point[i]))
                }
            }
            LiveCode(["projectIso(\(codeList(point))); // \(codeList(total, 2))"], reserving: [["projectIso([-60, -60, -60]); // [-51.96, -60]"]])
        }
    }

    private func set(_ axis: Int, _ value: Double) {
        guard point[axis] != value else { return }
        touched = axis
        point[axis] = value
    }

    private func scene(_ total: [Double]) -> some View {
        // The drawing moves at screen size; the numbers, in the description and the label, are
        // always the chosen ones.
        MovingScene(point.map { $0 * zoom }) { drawn in
            FigureScene(280, 312, label: lang.t(
                "Three arrows, one after the other: \(lang.number(point[0])) along x, \(lang.number(point[1])) along y, \(lang.number(point[2])) along z. They end at \(lang.point(total)).",
                "Três setas em fila: \(lang.number(point[0])) em x, \(lang.number(point[1])) em y, \(lang.number(point[2])) em z. Elas terminam em \(lang.point(total))."),
                onDrag: drag, onRelease: { grabbed = nil; pressed = nil }) { draw($0, drawn) }
        }
        .pointerStyle(grabbed == nil ? .grabIdle : .grabActive)
    }

    /// A step of length 1 measures little more than a screen point: it shows up magnified.
    private var zoom: Double { (point.map(abs).max() ?? 0) == 1 ? 40 : 1 }

    /// The arrow tips, from the origin: x's, y's starting from it, and z's, which is the point.
    private func tips(_ p: [Double]) -> [CGPoint] {
        var spot = origin
        return IsoFigures.columns.enumerated().map { i, column in
            spot = CGPoint(x: spot.x + column.u * p[i] * unit, y: spot.y + column.v * p[i] * unit)
            return spot
        }
    }

    private func drag(_ spot: CGPoint) {
        let tips = tips(point.map { $0 * zoom })
        if grabbed == nil {
            let start = pressed ?? spot
            pressed = start
            let away = tips.map { hypot($0.x - start.x, $0.y - start.y) }, nearest = away.min()!
            guard nearest < 26 else { return }
            let together = tips.indices.filter { away[$0] < nearest + 1 }
            let move = CGVector(dx: spot.x - start.x, dy: spot.y - start.y)
            guard together.count == 1 || hypot(move.dx, move.dy) >= 4 else { return }
            grabbed = IsoFigures.axis(among: together, along: move)
        }
        guard let axis = grabbed else { return }
        let from = axis == 0 ? origin : tips[axis - 1], column = IsoFigures.columns[axis]
        let along = ((spot.x - from.x) * column.u + (spot.y - from.y) * column.v) / unit
        set(axis, min(60, max(-60, (along / 5).rounded() * 5)))
    }

    private func draw(_ pen: FigurePen, _ p: [Double]) {
        for (i, column) in IsoFigures.columns.enumerated() {
            let reach = 96.0
            pen.line([CGPoint(x: origin.x - column.u * reach, y: origin.y - column.v * reach), CGPoint(x: origin.x + column.u * reach, y: origin.y + column.v * reach)],
                     inks[i].opacity(0.3), width: 1, dash: [3, 4])
            pen.text(column.axis, CGPoint(x: origin.x + column.u * (reach + 9), y: origin.y + column.v * (reach + 9)), inks[i], strong: true)
        }
        let tips = tips(p)
        for i in 0..<3 {
            let from = i == 0 ? origin : tips[i - 1]
            pen.arrow(from, tips[i], inks[i], width: touched == i || grabbed == i ? 4.5 : 3)
        }
        if zoom > 1 {
            pen.text(lang.t("enlarged \(lang.number(zoom)) times", "ampliado \(lang.number(zoom)) vezes"), CGPoint(x: 140, y: 296), Theme.secondary)
        }
        pen.dot(origin, Theme.secondary, radius: 3)
        pen.dot(tips[2], Theme.text, radius: 5)
        let label = lang.point(FigureMath.iso(point)), end = tips[2]
        // The flat arrow that arrives last comes from one side, and the number sits on the other;
        // with no room, it goes above.
        let right = p[1] < 0 || (p[1] == 0 && p[0] >= 0), room = Double(label.count) * 7 + 12
        if right ? end.x + room < 280 : end.x > room {
            pen.text(label, CGPoint(x: end.x + (right ? 11 : -11), y: end.y), Theme.text, anchor: right ? .leading : .trailing, strong: true)
        } else {
            let up = p[2] >= 0
            pen.text(label, CGPoint(x: right ? 278 : 2, y: end.y + (up ? -9 : 9)), Theme.text, anchor: UnitPoint(x: right ? 1 : 0, y: up ? 1 : 0), strong: true)
        }
    }

    private var matrix: some View {
        WeightMatrix(columns: IsoFigures.columns.enumerated().map { i, column in
            .init(name: column.axis, ink: inks[i], weights: [column.u, column.v], input: point[i])
        }, rows: ["u", "v"], lit: touched, write: IsoWeightsFigure.exact)
    }

    private static func exact(_ value: Double) -> String {
        let size = switch abs(value) {
        case 0: "0"
        case 0.5: "1/2"
        case 1: "1"
        default: "√3/2"
        }
        return (value < 0 ? "−" : "") + size
    }
}

/// Five points toward the isometric eye: k · (1, 1, 1).
enum SightLine {
    static let steps = [0.0, 10, 20, 30, 40]

    /// Where each point lands on screen, with the world origin at (0; 0) and scale 1.
    static func spots(_ view: OrbitView) -> [[Double]] {
        let lens = OrbitLens(view, scale: 1, middle: .zero)
        return steps.map { let p = lens.point([$0, $0, $0]); return [p.x, p.y].map { abs($0) < 1e-9 ? 0 : $0 } }
    }

    /// In how many different places the five appear.
    static func places(_ view: OrbitView) -> Int {
        spots(view).reduce(into: [[Double]]()) { seen, spot in
            if !seen.contains(where: { FigureMath.length(FigureMath.subtract($0, spot)) < 0.05 }) { seen.append(spot) }
        }.count
    }
}

private struct LineOfSightFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView.isometric

    var body: some View {
        let places = SightLine.places(view)
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 30) { scene(places).frame(width: 300 * scale.figureScale); table }
                VStack(spacing: 14) { scene(places); table }
            }
            FigureNote(note(places), reserving: [1, 5].map(note), lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    private func note(_ places: Int) -> String {
        places == 1
            ? lang.t("**5 points, 1 place on screen.** Only the nearest one shows, and nothing in the drawing says there are four behind it.",
                     "**5 pontos, 1 lugar na tela.** Só o mais próximo aparece, e nada no desenho diz que há quatro atrás dele.")
            : lang.t("**5 points, \(places) places on screen.** The points did not move: the direction in which this view loses things is another one.",
                     "**5 pontos, \(places) lugares na tela.** Os pontos não se mexeram: a direção em que esta vista perde coisas é outra.")
    }

    private func ink(_ index: Int) -> Color { TokenPalette.number.mix(with: accent, by: Double(index) / 4) }

    private func at(_ index: Int) -> [Double] { Array(repeating: SightLine.steps[index], count: 3) }

    private func scene(_ places: Int) -> some View {
        OrbitScene(300, 250, view: $view, scale: 2.5, target: [22, 22, 20], label: lang.t(
            "A wire cube with five points along its diagonal, seen from azimuth \(Int(view.azimuth)), elevation \(Int(view.elevation)). They land on \(lang.many(places, "place", "places", "lugar", "lugares")).",
            "Um cubo de arame com cinco pontos na diagonal, visto do azimute \(Int(view.azimuth)), elevação \(Int(view.elevation)). Eles caem em \(lang.many(places, "place", "places", "lugar", "lugares")).")) { pen, lens, _ in
            let corners = FigureMath.boxVertices(40, 40, 40)
            pen.axes(lens, [58, 58, 58])
            for i in 0..<4 {
                for (a, b) in [(i, (i + 1) % 4), (i + 4, (i + 1) % 4 + 4), (i, i + 4)] {
                    pen.line([lens.point(corners[a]), lens.point(corners[b])], Theme.secondary, width: 1.2)
                }
            }
            let from = lens.point([0, 0, 0]), eye = lens.point([56, 56, 56])
            if hypot(eye.x - from.x, eye.y - from.y) > 14 {
                pen.arrow(from, eye, Theme.link, width: 1.5)
                let length = hypot(eye.x - from.x, eye.y - from.y)
pen.text("(1, 1, 1)", CGPoint(x: eye.x + (eye.x - from.x) / length * 8, y: eye.y + (eye.y - from.y) / length * 10), Theme.link,
                         anchor: UnitPoint(x: 0.5 - (eye.x - from.x) / length / 2, y: 0.5 - (eye.y - from.y) / length / 2), strong: true)
            }
            for i in SightLine.steps.indices.sorted(by: { lens.depth(at($0)) > lens.depth(at($1)) }) { pen.dot(lens.point(at(i)), ink(i), radius: 6) }
        }
    }

    private var table: some View {
        let spots = SightLine.spots(view)
        return Grid(horizontalSpacing: 14, verticalSpacing: 7) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text(lang.t("in the world", "no mundo")).gridColumnAlignment(.leading)
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                Text(lang.t("on screen", "na tela")).gridColumnAlignment(.leading)
            }
            .foregroundStyle(Theme.secondary).fontWeight(.semibold)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
            ForEach(SightLine.steps.indices, id: \.self) { i in
                GridRow {
                    Circle().fill(ink(i)).frame(width: 10 * scale.figureScale, height: 10 * scale.figureScale)
                    Text(codeList([SightLine.steps[i], SightLine.steps[i], SightLine.steps[i]]))
                    FigureArrow()
                    ZStack(alignment: .leading) {
                        Text("(−28,3; −28,3)").hidden()
                        Text(lang.point(spots[i], 1))
                    }
                }
                .foregroundStyle(Theme.text)
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
        .fixedSize()
    }
}

/// The four corners of `square(100)` connected in any order.
nonisolated struct RingOrder: Equatable {
    var order = [0, 1, 2, 3]

    var edges: [[Int]] { order.indices.map { [order[$0], order[($0 + 1) % 4]] } }

    /// The length of an edge in the world.
    static func length(_ edge: [Int]) -> Double {
        let square = FigureMath.square(100)
        return FigureMath.length(FigureMath.subtract(square[edge[1]], square[edge[0]]))
    }

    /// The signed area in the isometric: positive clockwise, zero when the outline crosses itself.
    var area: Double {
        let square = FigureMath.square(100), area = FigureMath.signedArea(order.map { FigureMath.iso(square[$0]) })
        return abs(area) < 1e-6 ? 0 : area
    }

    mutating func swap(_ a: Int, _ b: Int) { order.swapAt(a, b) }
}

private struct RingOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var ring = RingOrder()
    @State private var picked: Int?

    private func at(_ corner: Int) -> CGPoint {
        let p = FigureMath.iso(FigureMath.square(100)[corner])
        return CGPoint(x: 140 + p[0] * 1.3, y: 34 + p[1] * 1.3)
    }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 40) { scene.frame(width: 280 * scale.figureScale); panel }
                VStack(spacing: 16) { scene; panel }
            }
            FigureNote(note(ring.area), color: ink(ring.area), reserving: [1, -1, 0].map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    private func change(_ edit: (inout RingOrder) -> Void) {
        picked = nil
        withAnimation(still ? nil : .smooth(duration: 0.55)) { edit(&ring) }
    }

    private var scene: some View {
        let spots = ring.order.map(at)
        return MovingScene(spots.flatMap { [$0.x, $0.y] }) { values in
            FigureScene(280, 206, label: lang.t(
                "Four corners joined in the order \(codeList(ring.order.map(Double.init))).",
                "Quatro cantos ligados na ordem \(codeList(ring.order.map(Double.init))).")) { pen in
                let points = (0..<4).map { CGPoint(x: values[2 * $0], y: values[2 * $0 + 1]) }
                pen.fill(points, accent.opacity(0.16))
                for i in 0..<4 {
                    let a = points[i], b = points[(i + 1) % 4], tint = long(i) ? Theme.fail : accent
                    // The two diagonals cross in the middle, and there one tip would cover the other.
                    pen.track(a, b, tint, at: long(i) ? 0.27 : 0.5)
                }
                for corner in 0..<4 {
                    let p = at(corner), away = CGPoint(x: p.x - 140, y: p.y - 99), size = hypot(away.x, away.y)
                    pen.dot(p, Theme.text, radius: 5)
                    pen.text("\(corner)", CGPoint(x: p.x + away.x / size * 17, y: p.y + away.y / size * 17), Theme.text, strong: true)
                }
            }
        }
    }

    private func long(_ edge: Int) -> Bool { RingOrder.length(ring.edges[edge]) > 101 }

    private var panel: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { place in
                    Button {
                        if let first = picked, first != place { change { $0.swap(first, place) } } else { picked = picked == place ? nil : place }
                    } label: {
                        Text("\(ring.order[place])")
                            .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                            .foregroundStyle(picked == place ? accent : Theme.text)
                            .frame(width: 38 * scale.figureScale, height: 36 * scale.figureScale)
                            .background(accent.opacity(picked == place ? 0.28 : 0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(accent.opacity(picked == place ? 1 : 0.45), lineWidth: picked == place ? 2 : 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(lang.t("Place \(place + 1): corner \(ring.order[place])", "Lugar \(place + 1): canto \(ring.order[place])"))
                }
            }
            FigureNote(lang.t("Click two numbers to swap them.", "Clique em dois números para trocá-los."), lines: .center)
            Grid(horizontalSpacing: 12, verticalSpacing: 5) {
                ForEach(0..<4, id: \.self) { i in
                    GridRow {
                        Text("[\(ring.edges[i][0]), \(ring.edges[i][1])]").foregroundStyle(Theme.text)
                        ZStack(alignment: .trailing) {
                            Text("141,4").hidden()
                            Text(lang.number(RingOrder.length(ring.edges[i]), 1)).fontWeight(.semibold).foregroundStyle(long(i) ? Theme.fail : Theme.text)
                        }
                        ZStack(alignment: .leading) {
                            Text("diagonal").hidden()
                            Text(long(i) ? "diagonal" : lang.t("side", "lado")).foregroundStyle(long(i) ? Theme.fail : Theme.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
            HStack(spacing: 8) {
                Button(lang.t("Reverse the list", "Inverter a lista")) { change { $0.order.reverse() } }
                Button(lang.t("Reset", "Restaurar")) { change { $0 = RingOrder() } }.disabled(ring == RingOrder())
            }
            .figureControls()
        }
        .fixedSize()
    }

    private func ink(_ area: Double) -> Color { area == 0 ? Theme.fail : Theme.secondary }

    private func note(_ area: Double) -> String {
        if area > 0 { return lang.t("The outline closes without crossing, and the list goes around **clockwise**.", "O contorno fecha sem se cruzar, e a lista anda no sentido **horário**.") }
        if area < 0 { return lang.t("The outline is the same, and the list goes around **counterclockwise**.", "O contorno é o mesmo, e a lista anda no sentido **anti-horário**.") }
        return lang.t("Two edges became diagonals, and the outline **crosses itself**.", "Duas arestas viraram diagonais, e o contorno **se cruza**.")
    }
}
