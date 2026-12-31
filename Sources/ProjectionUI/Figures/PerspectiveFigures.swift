import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// What dividing by depth does to sizes, midpoints and parallels.
enum PerspectiveFigures: String, FigureGroup {
    case nearOrNarrow = "near-or-narrow"
    case screenMidpoint = "screen-midpoint"
    case vanishingPoint = "vanishing-point"

    var body: some View {
        switch self {
        case .nearOrNarrow: NearOrNarrowFigure()
        case .screenMidpoint: ScreenMidpointFigure()
        case .vanishingPoint: VanishingPointFigure()
        }
    }
}

// MARK: Moving closer or narrowing

/// Two boxes 100 wide, at 400 and 800 from the eye's starting place.
struct TwoBoxes: Equatable {
    var advance = 0.0
    var focal = 200.0

    static let depths = [400.0, 800]

    func width(_ i: Int) -> Double { focal * 100 / (Self.depths[i] - advance) }
    var ratio: Double { width(0) / width(1) }

    /// The `f` that leaves the front box at 50 on screen.
    static func focal(holding advance: Double) -> Double { (depths[0] - advance) / 2 }
}

private struct NearOrNarrowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var boxes = TwoBoxes()
    @State private var held = false
    private let inks = [TokenPalette.number, TokenPalette.op]

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                preset(lang.t("start", "começo"), TwoBoxes())
                preset(lang.t("200 closer", "200 mais perto"), TwoBoxes(advance: 200))
                preset("f = 400", TwoBoxes(focal: 400))
            }
            .figureControls()
            MovingScene([boxes.advance, boxes.focal]) { values in
                FigureScene(424, 232, label: lang.t(
                    "On screen the front box measures \(lang.number(boxes.width(0), 1)) and the back one \(lang.number(boxes.width(1), 1)), a ratio of \(lang.number(boxes.ratio, 2)).",
                    "Na tela a caixa da frente mede \(lang.number(boxes.width(0), 1)) e a de trás \(lang.number(boxes.width(1), 1)), numa razão de \(lang.number(boxes.ratio, 2)).")) { pen in
                    let now = TwoBoxes(advance: values[0], focal: values[1])
                    fromAbove(pen, now)
                    onScreen(pen, now)
                }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Move in", "Avanço"), value: Binding(get: { boxes.advance }, set: { move(to: $0) }), range: 0...250, step: 10, text: lang.number(boxes.advance))
                FigureSlider(label: "f", value: $boxes.focal, range: 75...400, step: 5, text: lang.number(boxes.focal)).disabled(held)
                Toggle(lang.t("Keep the front one at 50", "Manter a da frente em 50"), isOn: Binding(get: { held }, set: { held = $0; move(to: boxes.advance) }))
                    .toggleStyle(.checkbox)
                    .figureControls()
            }
        }
    }

    private func move(to advance: Double) {
        boxes.advance = advance
        if held { boxes.focal = TwoBoxes.focal(holding: advance) }
    }

    private func preset(_ title: String, _ target: TwoBoxes) -> some View {
        Toggle(title, isOn: Binding(get: { boxes == target && !held }, set: { _ in
            held = false
            withAnimation(still ? nil : .smooth(duration: 0.7)) { boxes = target }
        }))
        .toggleStyle(.button)
        .fixedSize()
    }

    private var notes: [String] {
        let sizes = lang.t("Front \(lang.fixed(boxes.width(0), 1)), back \(lang.fixed(boxes.width(1), 1)), ratio **\(lang.fixed(boxes.ratio, 2))**.",
                           "Frente \(lang.fixed(boxes.width(0), 1)), trás \(lang.fixed(boxes.width(1), 1)), razão **\(lang.fixed(boxes.ratio, 2))**.")
        return [sizes + " " + lang.t("Changing f enlarges both equally.", "Mudar f amplia as duas por igual."),
                sizes + " " + lang.t("Moving in enlarges the front one more.", "Chegar perto amplia mais a da frente."),
                sizes + " " + lang.t("The front one does not change, and the background runs away.", "A da frente não muda, e o fundo foge.")]
    }

    private var note: String { notes[held ? 2 : boxes.advance > 0 ? 1 : 0] }

    /// The boxes stay in place, on both sides of the axis; what moves is the eye, with the cone of
    /// what fits in the frame.
    private func fromAbove(_ pen: FigurePen, _ now: TwoBoxes) {
        func at(_ x: Double, _ ahead: Double) -> CGPoint { CGPoint(x: 96 + x * 0.42, y: 214 - ahead * 0.216) }
        pen.text(lang.t("from above", "visto de cima"), CGPoint(x: 96, y: 8))
        let area = pen.inside([CGPoint(x: 0, y: 20), CGPoint(x: 200, y: 20), CGPoint(x: 200, y: 232), CGPoint(x: 0, y: 232)])
        let eye = at(0, now.advance), reach = 940 - now.advance, spread = 140 / now.focal * reach
        area.fill([eye, at(-spread, now.advance + reach), at(spread, now.advance + reach)], CameraInk.depth.opacity(0.12))
        for side in [-spread, spread] { area.line([eye, at(side, now.advance + reach)], CameraInk.depth, width: 1) }
        for (i, x) in [-110.0, 10].enumerated() {
            let depth = TwoBoxes.depths[i]
            pen.fill([at(x, depth), at(x + 100, depth), at(x + 100, depth + 60), at(x, depth + 60)], inks[i].opacity(0.35))
            pen.line([at(x, depth), at(x + 100, depth)], inks[i], width: 3)
            for corner in [x, x + 100] { area.line([eye, at(corner, depth)], inks[i].opacity(0.55), width: 1, dash: [3, 3]) }
        }
        pen.dot(eye, Theme.link, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x + 11, y: eye.y + 3), Theme.link, anchor: .leading, strong: true)
    }

    private func onScreen(_ pen: FigurePen, _ now: TwoBoxes) {
        let frame = CGRect(x: 220, y: 22, width: 202, height: 160), center = CGPoint(x: frame.midX, y: frame.midY), unit = frame.width / 280
        let corners = [CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.maxY)]
        pen.text(lang.t("on the screen", "na tela"), CGPoint(x: frame.midX, y: 8))
        pen.fill(corners, Theme.fill)
        let inside = pen.inside(corners)
        for i in [1, 0] {
            let grow = now.focal / (TwoBoxes.depths[i] - now.advance) * unit, left = center.x + (i == 0 ? -110 : 10) * grow, half = 50 * grow
            let square = [CGPoint(x: left, y: center.y - half), CGPoint(x: left + 2 * half, y: center.y - half), CGPoint(x: left + 2 * half, y: center.y + half), CGPoint(x: left, y: center.y + half)]
            inside.fill(square, inks[i].opacity(0.35))
            inside.line(square, inks[i], width: 2, closed: true)
        }
        pen.line(corners, Theme.secondary, closed: true)
        for i in 0..<2 { pen.text(lang.fixed(now.width(i), 1), CGPoint(x: frame.minX + (i == 0 ? 50 : 152), y: 197), inks[i], strong: true) }
        pen.text(lang.t("ratio ", "razão ") + lang.fixed(now.ratio, 2), CGPoint(x: frame.midX, y: 218), Theme.text, strong: true)
    }
}

// MARK: The middle of the edge

/// An edge seen from above, from 50 on the left at depth 100 to a point that always lands at +100 on screen.
struct ScreenEdge {
    var far = 400.0

    static let focal = 200.0
    let near = 100.0
    var start: [Double] { [-50, near] }
    var end: [Double] { [far / 2, far] }

    /// The fraction of the screen where a fraction of the edge lands, and back.
    func onScreen(_ along: Double) -> Double { along * far / (along * far + (1 - along) * near) }
    func alongEdge(_ screen: Double) -> Double { screen * near / (screen * near + (1 - screen) * far) }

    func point(_ along: Double) -> [Double] { FigureMath.lerp(start, end, along) }
    func offset(_ along: Double) -> Double { let p = point(along); return Self.focal * p[0] / p[1] }
}

private struct ScreenMidpointFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var evenOnScreen = false
    @State private var fraction = 0.5
    @State private var edge = ScreenEdge()
    private let small = TokenPalette.number

    private var along: Double { evenOnScreen ? edge.alongEdge(fraction) : fraction }

    var body: some View {
        let along = along, point = edge.point(along)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Even steps", "Andar por igual"), selection: $evenOnScreen, options: [
                (false, lang.t("even steps along the edge", "passos iguais na aresta")), (true, lang.t("even steps on screen", "passos iguais na tela")),
            ])
            MovingScene([edge.far, along]) { values in
                FigureScene(424, 300, label: lang.t(
                    "The point at \(percent(along)) of the edge, depth \(lang.number(point[1], 1)), lands at \(percent(edge.onScreen(along))) of the way across the screen.",
                    "O ponto a \(percent(along)) da aresta, na profundidade \(lang.number(point[1], 1)), cai a \(percent(edge.onScreen(along))) do caminho na tela."),
                    onDrag: drag) { draw($0, ScreenEdge(far: values[0]), values[1]) }
            }
            .pointerStyle(.grabIdle)
            FigureNote(note, reserving: notes(888.8), lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("Point", "Ponto"), value: $fraction, range: 0...1, step: 0.05, text: percent(fraction))
                FigureSlider(label: lang.t("Depth of B", "Prof. de B"), value: $edge.far, range: 100...500, step: 50, text: lang.number(edge.far))
            }
        }
    }

    private func percent(_ value: Double) -> String { lang.number(value * 100, 0) + "%" }

    private var note: String {
        edge.far == edge.near ? notes(0)[1] : notes(edge.point(edge.alongEdge(0.5))[1])[0]
    }

    private func notes(_ middle: Double) -> [String] {
        [lang.t("At the middle of the screen the depth is **\(lang.number(middle, 1))**, not the average, \(lang.number((edge.near + edge.far) / 2)). It is 1 divided by the average of 1/\(lang.number(edge.near)) and 1/\(lang.number(edge.far)).",
                "No meio da tela a profundidade é **\(lang.number(middle, 1))**, e não a média, \(lang.number((edge.near + edge.far) / 2)). Ela é 1 dividido pela média de 1/\(lang.number(edge.near)) e 1/\(lang.number(edge.far))."),
         lang.t("With both ends at the same depth the two measures agree: the effect comes only from the slant.",
                "Com as duas pontas na mesma profundidade as duas medidas coincidem: o efeito vem só da inclinação.")]
    }

    private let eye = CGPoint(x: 100, y: 232)
    private func at(_ p: [Double]) -> CGPoint { CGPoint(x: eye.x + p[0] * 0.8, y: eye.y - p[1] * 0.42) }
    private func strip(_ screen: Double) -> CGPoint { CGPoint(x: 24 + 376 * screen, y: 270) }

    /// Grab anywhere in the scene: the line from the eye to the pointer picks the point. In the
    /// band, it's its place.
    private func drag(_ spot: CGPoint) {
        var screen = (spot.x - 24) / 376
        if spot.y < 246 {
            let ahead = max((eye.y - spot.y) / 0.42, 1)
            screen = (ScreenEdge.focal * (spot.x - eye.x) / 0.8 / ahead + 100) / 200
        }
        screen = min(1, max(0, screen))
        fraction = ((evenOnScreen ? screen : edge.alongEdge(screen)) * 20).rounded() / 20
    }

    private func draw(_ pen: FigurePen, _ edge: ScreenEdge, _ along: Double) {
        let point = edge.point(along), screen = edge.onScreen(along), glass = 200.0
        pen.text(lang.t("from above", "visto de cima"), CGPoint(x: 4, y: 8), anchor: .leading)
        pen.line([at([-115, glass]), at([120, glass])], Theme.secondary, width: 2)
        pen.text(lang.t("glass", "vidro"), at([125, glass]), anchor: .leading)
        for end in [edge.start, edge.end] { pen.line([eye, at(FigureMath.scale(end, max(1, glass / end[1])))], Theme.tertiary, width: 1, dash: [3, 4]) }
        pen.line([at(edge.start), at(edge.end)], Theme.text, width: 3)
        for i in 0...10 {
            let part = Double(i) / 10, place = evenOnScreen ? edge.alongEdge(part) : part
            pen.dot(at(edge.point(place)), Theme.text, radius: 2.6)
            pen.dot(at([edge.offset(place), glass]), small, radius: 2)
            let mark = strip(edge.onScreen(place))
            pen.line([CGPoint(x: mark.x, y: mark.y - 6), CGPoint(x: mark.x, y: mark.y + 6)], small, width: 1.5)
        }
        pen.line([strip(0), strip(1)], Theme.secondary, width: 1.5)
        pen.text(lang.t("the screen, enlarged", "a tela, ampliada"), CGPoint(x: strip(0.5).x, y: 250))
        let hole = at([edge.offset(along), glass]), spot = at(point)
        let last = point[1] < glass ? hole : spot
        pen.line([eye, last], TokenPalette.op, width: 1.8)
        pen.dot(hole, TokenPalette.op, radius: 4)
        pen.dot(spot, TokenPalette.op, radius: 6)
        pen.dot(strip(screen), TokenPalette.op, radius: 6)
        pen.text(lang.number(edge.offset(along), 1), CGPoint(x: strip(screen).x, y: 288), TokenPalette.op, strong: true)
        if screen > 0.1 { pen.text("−100", CGPoint(x: strip(0).x, y: 288)) }
        if screen < 0.9 { pen.text("100", CGPoint(x: strip(1).x, y: 288)) }
        pen.text("A", CGPoint(x: at(edge.start).x - 12, y: at(edge.start).y), Theme.text, strong: true)
        pen.text("B", CGPoint(x: at(edge.end).x + 12, y: at(edge.end).y), Theme.text, strong: true)
        pen.dot(eye, Theme.link, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x + 11, y: eye.y), Theme.link, anchor: .leading, strong: true)
        // The gap to the right of the scene is free: the edge climbs from left to right.
        let column = CGPoint(x: 420, y: 176)
        for (i, line) in [lang.t("depth ", "profundidade ") + lang.number(point[1], 1), lang.t("edge ", "aresta ") + percent(along), lang.t("screen ", "tela ") + percent(screen)].enumerated() {
            pen.text(line, CGPoint(x: column.x, y: column.y + Double(i) * 18), TokenPalette.op, anchor: .trailing, strong: true)
        }
    }
}

// MARK: Vanishing points

/// A box 200 from the eye and two rails, projected with f = 200 onto a 640 × 400 screen.
enum Vanishing {
    static let focal = 200.0, distance = 200.0
    static let center = [320.0, 200]
    static let target = [0.0, 0, 30]
    static let depths = [60.0, 120, 240, 480, 960, 1920, 4800]

    static func box(shift: Double) -> [[Double]] { FigureMath.boxVertices(120, 120, 60).map { FigureMath.add($0, [shift - 60, -60, 0]) } }

    static func seen(_ p: [Double], _ basis: CameraBasis) -> [Double] {
        FigureMath.toCamera(p, eye: FigureMath.subtract(target, FigureMath.scale(basis.forward, distance)), basis: basis)
    }

    /// Where the world lines with this direction go, or nil if they run parallel to the glass.
    static func point(_ way: [Double], _ basis: CameraBasis) -> [Double]? {
        let ahead = FigureMath.dot(way, basis.forward)
        guard abs(ahead) > 1e-6 else { return nil }
        return FigureMath.projectPerspective([FigureMath.dot(way, basis.right), FigureMath.dot(way, basis.up), ahead], focal: focal, center: center)
    }

    /// The two rails on screen, 40 from the middle and 60 below the eye.
    static func rails(_ depth: Double) -> [[Double]] { [-40.0, 40].map { FigureMath.projectPerspective([$0, -60, depth], focal: focal, center: center) } }
}

private struct VanishingPointFigure: View {
    enum Mode { case perspective, orthographic, rails }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var mode = Mode.perspective
    @State private var view = OrbitView(azimuth: 30, elevation: 20)
    @State private var shift = 0.0
    @State private var stage = 2.0
    @State private var grabbed: (spot: CGPoint, view: OrbitView)?
    private let axes = [AxisPalette.x, AxisPalette.y, AxisPalette.z]
    /// The screen shrinks so that vanishing points outside it fit in the scene; the rails' one
    /// doesn't need to.
    private var unit: Double { mode == .rails ? 0.64 : 0.42 }
    private var middle: CGPoint { CGPoint(x: 212, y: mode == .rails ? 160 : 100) }

    private var points: [[Double]?] {
        let basis = FigureMath.cameraBasis(view.azimuth, view.elevation)
        return [[1.0, 0, 0], [0, 1, 0], [0, 0, 1]].map { mode == .perspective ? Vanishing.point($0, basis) : nil }
    }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Scene", "Cena"), selection: $mode, options: [
                (.perspective, lang.t("perspective", "perspectiva")), (.orthographic, lang.t("orthographic", "ortográfica")), (.rails, lang.t("rails", "trilhos")),
            ])
            scene
            ZStack {
                coordinates.opacity(mode == .rails ? 0 : 1).accessibilityHidden(mode == .rails)
                if mode == .rails { railNumbers }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            ZStack(alignment: .top) {
                VStack(spacing: 6) {
                    FigureSlider(label: lang.t("Move box in X", "Mover em X"), value: $shift, range: -60...60, step: 5, text: lang.number(shift))
                    OrbitControls(view: $view)
                }
                .opacity(mode == .rails ? 0 : 1).disabled(mode == .rails).accessibilityHidden(mode == .rails)
                if mode == .rails {
                    FigureSlider(label: lang.t("Depth", "Profundidade"), value: $stage, range: 0...6, step: 1, text: lang.number(Vanishing.depths[Int(stage)]))
                }
            }
        }
    }

    private var notes: [String] {
        let count = points.compactMap { $0 }.count
        return [count == 1 ? lang.t("**1 vanishing point.** The other two axes run parallel to the glass.", "**1 ponto de fuga.** Os outros dois eixos correm paralelos ao vidro.")
                    : lang.t("**\(count) vanishing points**, one for each axis that is not parallel to the glass. X and Y are always on the horizon.",
                             "**\(count) pontos de fuga**, um para cada eixo que não está paralelo ao vidro. X e Y ficam sempre no horizonte."),
                lang.t("**No vanishing point.** Without the division, parallel edges stay parallel on screen.", "**Nenhum ponto de fuga.** Sem a divisão, arestas paralelas continuam paralelas na tela."),
                lang.t("The two rails close in on (320, 200) and never reach it.", "Os dois trilhos se aproximam de (320; 200) e nunca chegam."),
                lang.t("**1 vanishing point**, straight below: the edges along Z run away from the eye.", "**1 ponto de fuga**, bem embaixo: são as arestas em Z que se afastam do olho.")]
    }

    private var note: String {
        switch mode {
        case .perspective: notes[view.elevation == 90 ? 3 : 0]
        case .orthographic: notes[1]
        case .rails: notes[2]
        }
    }

    private var coordinates: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                tile(["X", "Y", "Z"][i], points[i].map { lang.point($0, 1) } ?? lang.t("no point", "nenhum"), axes[i], longest: "(−888,8; 888,8)")
            }
        }
    }

    private var railNumbers: some View {
        let spots = Vanishing.rails(Vanishing.depths[Int(stage)])
        return HStack(spacing: 8) {
            tile("u", "\(lang.fixed(spots[0][0], 1))   \(lang.fixed(spots[1][0], 1))", accent, longest: "888,8   888,8")
            tile("v", lang.fixed(spots[0][1], 1), accent, longest: "888,8")
            tile(lang.t("apart", "distância"), lang.fixed(spots[1][0] - spots[0][0], 1), accent, longest: "888,8")
        }
    }

    private func tile(_ name: String, _ value: String, _ ink: Color, longest: String) -> some View {
        VStack(spacing: 2) {
            Text(name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(ink)
            ZStack {
                Text(longest).hidden()
                Text(value).foregroundStyle(Theme.text)
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.3, weight: .medium, design: .monospaced))
        }
        .fixedSize()
        .padding(.horizontal, 5)
        .padding(.vertical, 5)
        .background(ink.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var scene: some View {
        let turn: ((CGPoint) -> Void)? = mode == .rails ? nil : { drag($0) }
        let frame = [[0.0, 0], [640, 0], [640, 400], [0, 400]].map { at($0) }
        return MovingScene([view.azimuth, view.elevation, shift, stage]) { values in
            FigureScene(424, 344, label: label, onDrag: turn, onRelease: { grabbed = nil }) { pen in
                pen.fill(frame, Theme.fill)
                if mode == .rails { rails(pen, inside: frame, values[3]) } else { box(pen, FigureMath.cameraBasis(values[0], values[1]), values[2]) }
                pen.line(frame, Theme.secondary, width: 1.5, closed: true)
                pen.text(lang.t("screen", "tela"), CGPoint(x: frame[3].x + 5, y: frame[3].y - 9), anchor: .leading)
            }
        }
        .pointerStyle(pointer)
    }

    private var pointer: PointerStyle { mode == .rails ? .default : grabbed == nil ? .grabIdle : .grabActive }

    private var label: String {
        mode == .rails
            ? lang.t("Two rails on the floor closing in on the center of the screen.", "Dois trilhos no chão que se fecham no centro da tela.")
            : lang.t("A box and the lines that continue its edges. Vanishing points: \(points.compactMap { $0 }.count).", "Uma caixa e as retas que continuam as arestas dela. Pontos de fuga: \(points.compactMap { $0 }.count).")
    }

    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, view)
        grabbed = start
        view = start.view.turned(by: CGSize(width: spot.x - start.spot.x, height: spot.y - start.spot.y))
    }

    private func at(_ p: [Double]) -> CGPoint { CGPoint(x: middle.x + (p[0] - 320) * unit, y: middle.y + (p[1] - 200) * unit) }

    private func box(_ pen: FigurePen, _ basis: CameraBasis, _ shift: Double) {
        let corners = Vanishing.box(shift: shift), seen = corners.map { Vanishing.seen($0, basis) }, deep = mode == .perspective
        let spots = seen.map { deep ? FigureMath.projectPerspective($0, focal: Vanishing.focal, center: Vanishing.center) : FigureMath.projectOrtho($0, scale: Vanishing.focal / Vanishing.distance, center: Vanishing.center) }
        let eye = FigureMath.subtract(Vanishing.target, FigureMath.scale(basis.forward, Vanishing.distance))
        let faces = FigureMath.boxFaces.filter { face in
            let normal = FigureMath.faceNormal(corners[face[0]], corners[face[1]], corners[face[2]])
            return FigureMath.dot(normal, deep ? FigureMath.subtract(eye, corners[face[0]]) : FigureMath.scale(basis.forward, -1)) > 1e-6
        }
        if deep, basis.up[2] > 0.02 {
            let level = Vanishing.center[1] + Vanishing.focal * basis.forward[2] / basis.up[2]
            pen.line([CGPoint(x: 0, y: at([0, level]).y), CGPoint(x: 424, y: at([0, level]).y)], Theme.secondary, width: 1, dash: [6, 4])
            // The name sits at the end where there's no vanishing point.
            let busy = points.compactMap { $0 }.contains { at($0).x > 350 && at($0).x < 440 }
            pen.text(lang.t("horizon", "horizonte"), CGPoint(x: busy ? 2 : 422, y: at([0, level]).y - 8), anchor: busy ? .leading : .trailing)
        }
        for face in faces {
            let ring = face.map { corners[$0] }, tone = SolidInk.face(accent, normal: FigureMath.faceNormal(ring[0], ring[1], ring[2]))
            pen.fill(face.map { at(spots[$0]) }, tone.opacity(0.9))
        }
        // Only the visible edges, each once.
        let shown = Set(faces.flatMap { face in face.indices.map { i in [face[i], face[(i + 1) % 4]].sorted() } })
        for pair in shown.sorted(by: { $0.lexicographicallyPrecedes($1) }) {
            let step = FigureMath.subtract(corners[pair[1]], corners[pair[0]]), axis = step.firstIndex { abs($0) > 1 } ?? 0
            let far = seen[pair[0]][2] > seen[pair[1]][2] ? pair[0] : pair[1], a = at(spots[pair[0]]), b = at(spots[pair[1]])
            if deep {
                if let goal = Vanishing.point(step, basis) { pen.line([at(spots[far]), at(goal)], axes[axis].opacity(0.6), width: 1, dash: [3, 4]) }
            } else {
                let length = max(hypot(b.x - a.x, b.y - a.y), 1), way = CGPoint(x: (b.x - a.x) / length * 500, y: (b.y - a.y) / length * 500)
                pen.line([CGPoint(x: a.x - way.x, y: a.y - way.y), CGPoint(x: b.x + way.x, y: b.y + way.y)], axes[axis].opacity(0.4), width: 1, dash: [3, 4])
            }
            pen.line([a, b], axes[axis], width: 2.5)
        }
        guard deep else { return }
        for i in 0..<3 {
            guard let goal = Vanishing.point([i == 0 ? 1 : 0, i == 1 ? 1 : 0, i == 2 ? 1 : 0], basis) else { continue }
            let spot = at(goal)
            pen.dot(spot, axes[i], radius: 5.5)
            pen.text(["X", "Y", "Z"][i], CGPoint(x: spot.x + (i == 2 ? 13 : 0), y: spot.y + (i == 2 ? 0 : spot.y < 22 ? 14 : -14)), axes[i], strong: true)
        }
    }

    private func rails(_ pen: FigurePen, inside frame: [CGPoint], _ stage: Double) {
        let screen = pen.inside(frame), low = Int(stage), part = stage - Double(low)
        let depth = Vanishing.depths[low] * pow(Vanishing.depths[min(low + 1, 6)] / Vanishing.depths[low], part)
        let goal = at(Vanishing.center), near = Vanishing.rails(60).map(at), now = Vanishing.rails(depth).map(at)
        pen.line([CGPoint(x: frame[0].x, y: goal.y), CGPoint(x: frame[1].x, y: goal.y)], Theme.secondary, width: 1, dash: [6, 4])
        pen.text(lang.t("horizon", "horizonte"), CGPoint(x: frame[0].x + 5, y: goal.y - 9), anchor: .leading)
        for sleeper in stride(from: 60.0, through: 4800, by: 60) {
            let ends = Vanishing.rails(sleeper).map(at)
            screen.line(ends, Theme.tertiary.opacity(min(1, 240 / sleeper + 0.15)), width: 1)
        }
        for (i, start) in near.enumerated() {
            pen.line([start, goal], accent.opacity(0.45), width: 1.5)
            pen.line([start, now[i]], accent, width: 3)
        }
        pen.line(now, TokenPalette.op, width: 2.5)
        for spot in now { pen.dot(spot, TokenPalette.op, radius: 5) }
        pen.dot(goal, Theme.text, radius: 3.5)
        pen.text("(320" + (lang == .pt ? "; " : ", ") + "200)", CGPoint(x: goal.x, y: goal.y - 12), Theme.text, strong: true)
    }
}
