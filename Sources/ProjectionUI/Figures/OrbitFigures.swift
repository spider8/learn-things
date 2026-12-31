import LearnCore
import LearnUI
import SwiftUI

/// Scenes where the one circling around is the subject.
enum OrbitFigures: String, FigureGroup {
    case cameraOrbit = "camera-orbit"
    case globeOrbit = "globe-orbit"
    case routeOrbit = "route-orbit"

    var body: some View {
        switch self {
        case .cameraOrbit: CameraOrbitFigure()
        case .globeOrbit: GlobeOrbitFigure()
        case .routeOrbit: RouteOrbitFigure()
        }
    }
}

// MARK: The orbiting camera

/// A camera 200 from the target and the point it measures.
enum OrbitRig {
    static let point = [40.0, 0, 30]
    static let distance = 200.0
    static let box = FigureMath.boxVertices(40, 40, 30).map { FigureMath.add($0, [-20, -20, 0]) }

    static func eye(_ basis: CameraBasis) -> [Double] { FigureMath.scale(basis.forward, -distance) }

    static func seen(_ basis: CameraBasis) -> [Double] { FigureMath.toCamera(point, eye: eye(basis), basis: basis) }
}

private struct CameraOrbitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var camera = OrbitView(azimuth: 30, elevation: 20)
    @State private var outside = OrbitView(azimuth: -20, elevation: 40)
    @State private var grabbed: (spot: CGPoint, camera: OrbitView, outside: OrbitView)?
    /// The camera's frame, to the right of the scene.
    private let frame = CGRect(x: 262, y: 22, width: 160, height: 236)

    private var basis: CameraBasis { FigureMath.cameraBasis(camera.azimuth, camera.elevation) }

    var body: some View {
        let step = FigureMath.subtract(OrbitRig.point, OrbitRig.eye(basis)), seen = OrbitRig.seen(basis)
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { scene(seen).frame(width: 424 * scale.figureScale); matrix(step) }
                VStack(spacing: 14) { scene(seen); matrix(step) }
            }
            FigureNote(note(FigureMath.length(step), FigureMath.length(seen)), reserving: [note(888.88, 888.88)], lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $camera)
        }
    }

    private func note(_ world: Double, _ camera: Double) -> String {
        lang.t("The step from the eye to P measures **\(lang.fixed(world, 2))** in the world and **\(lang.fixed(camera, 2))** in the three measures of the camera.",
               "O passo do olho até P mede **\(lang.fixed(world, 2))** no mundo e **\(lang.fixed(camera, 2))** nas três medidas da câmera.")
    }

    private func matrix(_ step: [Double]) -> some View {
        let arrows = [basis.right, basis.up, basis.forward]
        return WeightMatrix(columns: (0..<3).map { i in
            .init(name: ["x", "y", "z"][i], ink: Theme.secondary, weights: arrows.map { abs($0[i]) < 1e-12 ? 0 : $0[i] }, input: step[i])
        }, rows: [lang.t("right", "direita"), lang.t("up", "alto"), lang.t("forward", "frente")], rowInks: [CameraInk.right, CameraInk.up, CameraInk.depth],
        widest: ("−129,12", "= 159,59"), write: { lang.number($0, 3) })
    }

    private func scene(_ seen: [Double]) -> some View {
        MovingScene([camera.azimuth, camera.elevation, outside.azimuth, outside.elevation]) { values in
            FigureScene(424, 262, label: lang.t(
                "The camera at orbit \(lang.number(camera.azimuth, 0))°, elevation \(lang.number(camera.elevation, 0))°. P is \(lang.number(seen[0], 2)) to the right, \(lang.number(seen[1], 2)) up and \(lang.number(seen[2], 2)) ahead.",
                "A câmera na órbita \(lang.number(camera.azimuth, 0))°, elevação \(lang.number(camera.elevation, 0))°. P está \(lang.number(seen[0], 2)) à direita, \(lang.number(seen[1], 2)) acima e \(lang.number(seen[2], 2)) à frente."),
                onDrag: drag, onRelease: { grabbed = nil }) { pen in
                let basis = FigureMath.cameraBasis(values[0], values[1])
                pen.text(lang.t("from outside", "de fora"), CGPoint(x: 126, y: 8))
                pen.text(lang.t("what the camera sees", "o que a câmera vê"), CGPoint(x: frame.midX, y: 8))
                fromOutside(pen, OrbitLens(OrbitView(azimuth: values[2], elevation: values[3]), scale: 0.54, middle: CGPoint(x: 126, y: 140)), basis, OrbitView(azimuth: values[0], elevation: values[1]))
                throughCamera(pen, basis)
            }
        }
        .pointerStyle(grabbed == nil ? .grabIdle : .grabActive)
    }

    /// Each frame rotates its own: on the right the camera, on the left only the outside viewer.
    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, camera, outside)
        grabbed = start
        let way = CGSize(width: spot.x - start.spot.x, height: spot.y - start.spot.y)
        if start.spot.x > 252 { camera = start.camera.turned(by: way) } else { outside = start.outside.turned(by: way) }
    }

    private func world(_ pen: FigurePen, _ lens: OrbitLens) {
        for step in stride(from: -80.0, through: 80, by: 40) {
            pen.line([lens.point([-80, step, 0]), lens.point([80, step, 0])], Theme.tertiary.opacity(0.7), width: 1)
            pen.line([lens.point([step, -80, 0]), lens.point([step, 80, 0])], Theme.tertiary.opacity(0.7), width: 1)
        }
        for ring in FigureMath.boxFaces.map({ $0.map { OrbitRig.box[$0] } }) where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
            pen.face(ring, lens, accent, opacity: 1)
        }
    }

    private func fromOutside(_ pen: FigurePen, _ lens: OrbitLens, _ basis: CameraBasis, _ camera: OrbitView) {
        let eye = OrbitRig.eye(basis), behind = lens.depth(eye) > 0
        angles(pen, lens, camera)
        if behind { device(pen, lens, eye, basis) }
        world(pen, lens)
        pen.line([lens.point(eye), lens.point(OrbitRig.point)], Theme.text, width: 1.5, dash: [4, 4])
        pen.dot(lens.point(OrbitRig.point), Theme.text, radius: 5)
        pen.text("P", CGPoint(x: lens.point(OrbitRig.point).x, y: lens.point(OrbitRig.point).y - 13), Theme.text, strong: true)
        if !behind { device(pen, lens, eye, basis) }
    }

    /// The two angles in the world: the turn on the floor, from Y, and the climb up to the camera.
    private func angles(_ pen: FigurePen, _ lens: OrbitLens, _ camera: OrbitView) {
        func arc(_ from: OrbitView, _ to: OrbitView) -> [CGPoint] {
            (0...48).map { i in
                let t = Double(i) / 48
                let view = OrbitView(azimuth: from.azimuth + (to.azimuth - from.azimuth) * t, elevation: from.elevation + (to.elevation - from.elevation) * t)
                return lens.point(OrbitRig.eye(FigureMath.cameraBasis(view.azimuth, view.elevation)))
            }
        }
        let start = OrbitView(azimuth: 0, elevation: 0), foot = OrbitView(azimuth: camera.azimuth, elevation: 0)
        pen.line(arc(start, OrbitView(azimuth: 360, elevation: 0)), Theme.tertiary, width: 1, dash: [2, 4])
        for (i, ink) in [AxisPalette.x, AxisPalette.y].enumerated() {
            let tip = lens.point(i == 0 ? [200, 0, 0] : [0, 200, 0]), center = lens.point([0, 0, 0]), length = hypot(tip.x - center.x, tip.y - center.y)
            pen.line([center, tip], ink.opacity(0.55), width: 1)
            guard length > 14 else { continue }
            pen.text(["X", "Y"][i], CGPoint(x: tip.x + (tip.x - center.x) / length * 9, y: tip.y + (tip.y - center.y) / length * 9), ink, strong: true)
        }
        pen.line(arc(start, foot), TokenPalette.number, width: 3)
        pen.line(arc(foot, camera), TokenPalette.op, width: 3)
    }

    /// The camera: a pyramid opening forward, and its three arrows.
    private func device(_ pen: FigurePen, _ lens: OrbitLens, _ eye: [Double], _ basis: CameraBasis) {
        func at(_ right: Double, _ up: Double, _ ahead: Double) -> CGPoint {
            lens.point(FigureMath.add(eye, FigureMath.add(FigureMath.add(FigureMath.scale(basis.right, right), FigureMath.scale(basis.up, up)), FigureMath.scale(basis.forward, ahead))))
        }
        let mouth = [at(-17, -13, 26), at(17, -13, 26), at(17, 13, 26), at(-17, 13, 26)]
        pen.fill(mouth, Theme.link.opacity(0.22))
        pen.line(mouth, Theme.link, width: 1.2, closed: true)
        for corner in mouth { pen.line([at(0, 0, 0), corner], Theme.link, width: 1.2) }
        for (tip, ink) in [(at(0, 0, 52), CameraInk.depth), (at(52, 0, 0), CameraInk.right), (at(0, 52, 0), CameraInk.up)] { pen.arrow(at(0, 0, 0), tip, ink, width: 2.5) }
        pen.dot(at(0, 0, 0), Theme.link, radius: 4)
    }

    private func throughCamera(_ pen: FigurePen, _ basis: CameraBasis) {
        let corners = [CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.maxY)]
        let lens = OrbitLens(basis: basis, scale: 1.6, middle: CGPoint(x: frame.midX, y: frame.midY)), spot = lens.point(OrbitRig.point)
        pen.fill(corners, Theme.fill)
        let inside = pen.inside(corners)
        world(inside, lens)
        pen.line(corners, Theme.secondary, closed: true)
        let foot = CGPoint(x: spot.x, y: lens.middle.y)
        pen.arrow(lens.middle, foot, CameraInk.right, width: 3)
        pen.arrow(foot, spot, CameraInk.up, width: 3)
        pen.dot(spot, Theme.text, radius: 5)
        pen.text("P", CGPoint(x: spot.x, y: spot.y + (spot.y <= foot.y ? -13 : 13)), Theme.text, strong: true)
    }
}

// MARK: The globe

/// The globe seen through `cameraBasis`: east goes in X and Greenwich in Y, the lab's swap of hands.
enum GlobeRig {
    static let radius = 100.0
    static let places: [(longitude: Double, latitude: Double)] = [(30, 0), (150, 0), (0, 90)]

    static func world(_ longitude: Double, _ latitude: Double) -> [Double] {
        let p = FigureMath.sphere(FigureMath.radians(longitude), FigureMath.radians(latitude))
        return [p[1], p[0], p[2]]
    }

    /// How far the place is to the right of and above the disc's center, and the cosine that says
    /// which side it's on.
    static func seen(_ place: [Double], _ view: OrbitView) -> (u: Double, v: Double, cosc: Double) {
        let basis = FigureMath.cameraBasis(view.azimuth, view.elevation)
        func clean(_ value: Double) -> Double { abs(value) < 1e-9 ? 0 : value }
        return (clean(FigureMath.dot(place, basis.right)) * radius, clean(FigureMath.dot(place, basis.up)) * radius, clean(-FigureMath.dot(place, basis.forward)))
    }

    /// A place's side, with the same name in the two globe figures: at cosine zero it's on the edge
    /// of the disc.
    static func side(_ cosc: Double, _ lang: AppLanguage) -> String {
        cosc > 0 ? lang.t("front", "frente") : cosc < 0 ? lang.t("back", "trás") : lang.t("rim", "borda")
    }
}

private struct GlobeOrbitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var view = OrbitView(azimuth: 0, elevation: 0)
    @State private var grabbed: (spot: CGPoint, view: OrbitView)?
    private let inks = [AxisPalette.x, AxisPalette.z, AxisPalette.y]

    private var seen: [(u: Double, v: Double, cosc: Double)] { GlobeRig.places.map { GlobeRig.seen(GlobeRig.world($0.longitude, $0.latitude), view) } }

    var body: some View {
        let seen = seen
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                preset("Greenwich", OrbitView(azimuth: 0, elevation: 0))
                preset(lang.t("90° E", "90° L"), OrbitView(azimuth: 90, elevation: 0))
                preset("180°", OrbitView(azimuth: 180, elevation: 0))
                preset(lang.t("North pole", "Polo norte"), OrbitView(azimuth: view.azimuth, elevation: 90))
            }
            .figureControls()
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { scene(seen).frame(width: 250 * scale.figureScale); table(seen).frame(width: 330 * scale.figureScale) }
                VStack(spacing: 14) { scene(seen); table(seen) }
            }
            FigureNote(note(seen), reserving: notes, lines: .center).frame(maxWidth: 560)
            VStack(spacing: 6) {
                FigureSlider(label: lang.t("view λ₀", "vista λ₀"), value: $view.azimuth, range: -180...180, step: 5, text: lang.number(view.azimuth, 0) + "°")
                FigureSlider(label: lang.t("view φ₀", "vista φ₀"), value: $view.elevation, range: -90...90, step: 5, text: lang.number(view.elevation, 0) + "°")
            }
        }
    }

    private func preset(_ title: String, _ target: OrbitView) -> some View {
        Toggle(title, isOn: Binding(get: { view == target }, set: { _ in withAnimation(still ? nil : .smooth(duration: 0.9)) { view = target } }))
            .toggleStyle(.button)
            .fixedSize()
    }

    private func table(_ seen: [(u: Double, v: Double, cosc: Double)]) -> some View {
        FigureTable(
            header: [lang.t("Place", "Lugar"), "u − cx", "v − cy", "cosc", lang.t("Side", "Lado")],
            rows: seen.indices.map { i in
                [["A", "B", "N"][i], lang.fixed(seen[i].u, 1), lang.fixed(seen[i].v == 0 ? 0 : -seen[i].v, 1), lang.fixed(seen[i].cosc, 3), GlobeRig.side(seen[i].cosc, lang)]
            }, mono: [1, 2, 3], trailing: [1, 2, 3])
    }

    private var notes: [String] {
        [lang.t("A and B on the same pixel. The first two products are equal, and only cosc tells them apart.",
                "A e B no mesmo pixel. Os dois primeiros produtos são iguais, e só cosc os separa."),
         lang.t("A and B are both in front, on different pixels.", "A e B estão os dois na frente, em pixels diferentes."),
         lang.t("A and B on different pixels, and at most one of them in front.", "A e B em pixels diferentes, e no máximo um deles na frente."),
         lang.t("From above a pole the equator is the rim: A and B have cosc 0.", "De cima de um polo o equador é a borda: A e B têm cosc 0.")]
    }

    private func note(_ seen: [(u: Double, v: Double, cosc: Double)]) -> String {
        if abs(view.elevation) == 90 { return notes[3] }
        if abs(seen[0].u - seen[1].u) < 0.5, abs(seen[0].v - seen[1].v) < 0.5 { return notes[0] }
        return seen[0].cosc > 0 && seen[1].cosc > 0 ? notes[1] : notes[2]
    }

    private func scene(_ seen: [(u: Double, v: Double, cosc: Double)]) -> some View {
        MovingScene([view.azimuth, view.elevation]) { values in
            FigureScene(250, 250, label: lang.t(
                "The globe seen from longitude \(lang.number(view.azimuth, 0)), latitude \(lang.number(view.elevation, 0)). A is at the \(GlobeRig.side(seen[0].cosc, lang)), B at the \(GlobeRig.side(seen[1].cosc, lang)).",
                "O globo visto da longitude \(lang.number(view.azimuth, 0)), latitude \(lang.number(view.elevation, 0)). A: \(GlobeRig.side(seen[0].cosc, lang)). B: \(GlobeRig.side(seen[1].cosc, lang))."),
                onDrag: drag, onRelease: { grabbed = nil }) { draw($0, OrbitLens(OrbitView(azimuth: values[0], elevation: values[1]), scale: GlobeRig.radius, middle: CGPoint(x: 125, y: 125))) }
        }
        .pointerStyle(grabbed == nil ? .grabIdle : .grabActive)
    }

    /// The globe lab's gesture: 0.45 degrees per unit, from pole to pole.
    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, view)
        grabbed = start
        let turn = (start.view.azimuth - (spot.x - start.spot.x) * 0.45 + 540).truncatingRemainder(dividingBy: 360)
        view = OrbitView(azimuth: (turn < 0 ? turn + 360 : turn) - 180, elevation: min(90, max(-90, start.view.elevation + (spot.y - start.spot.y) * 0.45)))
    }

    private func draw(_ pen: FigurePen, _ lens: OrbitLens) {
        pen.circle(lens.middle, radius: GlobeRig.radius, Theme.secondary, width: 1.2, fill: Theme.link.opacity(0.07))
        let meridians = stride(from: -180.0, to: 180, by: 30).map { l in (l, stride(from: -90.0, through: 90, by: 5).map { GlobeRig.world(l, $0) }) }
        let parallels = stride(from: -60.0, through: 60, by: 30).map { f in (f, stride(from: -180.0, through: 180, by: 5).map { GlobeRig.world($0, f) }) }
        for front in [false, true] {
            for (at, ring) in meridians + parallels { line(pen, lens, ring, front: front, strong: at == 0) }
        }
        let spots = GlobeRig.places.map { GlobeRig.world($0.longitude, $0.latitude) }
        // The back one first and larger: in the same pixel, both still show.
        for i in spots.indices.sorted(by: { lens.facing(spots[$0]) < lens.facing(spots[$1]) }) {
            let spot = lens.point(spots[i]), hidden = lens.facing(spots[i]) < 0
            pen.dot(spot, inks[i], radius: hidden ? 9 : 5.5, hollow: hidden)
            // The name goes outside the disc; with A and B on the same pixel, one goes above and
            // the other below.
            let away = CGPoint(x: spot.x - lens.middle.x, y: spot.y - lens.middle.y), length = hypot(away.x, away.y)
            let paired = i < 2 && abs(lens.point(spots[0]).x - lens.point(spots[1]).x) < 24 && abs(lens.point(spots[0]).y - lens.point(spots[1]).y) < 24
            let step = paired || length < 12 ? CGPoint(x: 0, y: i == 1 ? 18 : -17) : CGPoint(x: away.x / length * 17, y: away.y / length * 17)
            pen.text(["A", "B", "N"][i], CGPoint(x: spot.x + step.x, y: spot.y + step.y), inks[i], strong: true)
        }
    }

    /// A meridian or parallel, only the part on the requested side: solid in front, dotted behind.
    private func line(_ pen: FigurePen, _ lens: OrbitLens, _ ring: [[Double]], front: Bool, strong: Bool) {
        let ink = Theme.link.opacity(front ? (strong ? 0.95 : 0.5) : 0.35)
        var run: [CGPoint] = []
        func flush() {
            if run.count > 1 { pen.line(run, ink, width: strong && front ? 1.8 : 1, dash: front ? [] : [2, 4]) }
            run = []
        }
        for (a, b) in zip(ring, ring.dropFirst()) {
            guard (lens.facing(FigureMath.add(a, b)) >= 0) == front else { flush(); continue }
            if run.isEmpty { run.append(lens.point(a)) }
            run.append(lens.point(b))
        }
        flush()
    }
}

// MARK: The signal measured in the world and on screen

/// The text's route, covered in 7 seconds by two signals: one at 10 per second in the world, the
/// other at constant speed in the image.
struct RouteRace {
    let basis: CameraBasis

    static let route = [[0.0, 0, 0], [30, 0, 0], [30, 40, 0]]
    static let world = [30.0, 40]
    static let speed = 10.0
    static let duration = 7.0

    init(basis: CameraBasis) { self.basis = basis }
    init(view: OrbitView) { self.init(basis: FigureMath.cameraBasis(view.azimuth, view.elevation)) }

    func onScreen(_ p: [Double]) -> [Double] { [FigureMath.dot(p, basis.right), FigureMath.dot(p, basis.up)] }

    /// How long each stretch is in the image.
    var screen: [Double] {
        let seen = Self.route.map(onScreen)
        return zip(seen, seen.dropFirst()).map { hypot($1[0] - $0[0], $1[1] - $0[1]) }
    }

    /// The instant at which the signal measured on screen takes the turn.
    var corner: Double { Self.duration * screen[0] / (screen[0] + screen[1]) }

    static func inWorld(_ time: Double) -> [Double] { FigureMath.pointAt(route, time * speed) }

    func inImage(_ time: Double) -> [Double] {
        let spent = time / Self.duration * (screen[0] + screen[1]), first = spent <= screen[0]
        let size = screen[first ? 0 : 1], left = first ? spent : spent - screen[0]
        return FigureMath.lerp(Self.route[first ? 0 : 1], Self.route[first ? 1 : 2], size > 1e-9 ? min(left / size, 1) : 1)
    }
}

private struct RouteOrbitFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var view = OrbitView(azimuth: 10, elevation: 25)
    @State private var time = 3.5

    private var race: RouteRace { RouteRace(view: view) }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { scene.frame(width: 380 * scale.figureScale); table.fixedSize() }
                VStack(spacing: 14) { scene; table }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
            FigureSlider(label: lang.t("Time", "Tempo"), value: $time, range: 0...RouteRace.duration, step: 0.1, text: lang.fixed(time, 1) + " s")
            OrbitControls(view: $view)
        }
    }

    private var notes: [String] {
        [lang.t("From here the screen shrinks the two stretches equally, and the two signals go together.", "Daqui a tela encolhe os dois trechos por igual, e os dois sinais andam juntos."),
         lang.t("From here the second stretch looks short, and the red signal takes too long to turn.", "Daqui o segundo trecho parece curto, e o sinal vermelho demora a fazer a curva."),
         lang.t("From here the first stretch looks short, and the red signal turns too soon.", "Daqui o primeiro trecho parece curto, e o sinal vermelho faz a curva antes da hora.")]
    }

    private var note: String { notes[abs(race.corner - 3) < 0.05 ? 0 : race.corner > 3 ? 1 : 2] }

    private var table: some View {
        FigureTable(
            header: ["", lang.t("1st stretch", "1º trecho"), lang.t("2nd stretch", "2º trecho"), lang.t("Corner", "Curva")],
            rows: [[lang.t("world", "mundo")] + RouteRace.world.map { lang.fixed($0, 1) } + [lang.fixed(3, 2) + " s"],
                   [lang.t("screen", "tela")] + race.screen.map { lang.fixed($0, 1) } + [lang.fixed(race.corner, 2) + " s"]],
            mono: [1, 2, 3], trailing: [1, 2, 3])
    }

    private var scene: some View {
        OrbitScene(380, 236, view: $view, scale: 4.2, target: [15, 20, 0], middle: CGPoint(x: 236, y: 118), label: lang.t(
            "The route at \(lang.number(time, 1)) s. The signal measured in the world turns at 3 seconds, and the one measured on screen, at \(lang.fixed(race.corner, 2)).",
            "A rota aos \(lang.number(time, 1)) s. O sinal medido no mundo faz a curva aos 3 segundos, e o medido na tela, aos \(lang.fixed(race.corner, 2)).")) { pen, lens, _ in
            let race = RouteRace(basis: lens.basis)
            pen.fill([[-5.0, -5], [35, -5], [35, 45], [-5, 45]].map { lens.point($0 + [0]) }, Theme.fill)
            for x in stride(from: -5.0, through: 35, by: 10) { pen.line([lens.point([x, -5, 0]), lens.point([x, 45, 0])], Theme.tertiary.opacity(0.4), width: 1) }
            for y in stride(from: -5.0, through: 45, by: 10) { pen.line([lens.point([-5, y, 0]), lens.point([35, y, 0])], Theme.tertiary.opacity(0.4), width: 1) }
            let route = RouteRace.route.map { lens.point($0) }
            pen.line(route, Theme.secondary, width: 4)
            for (i, name) in [lang.t("start", "começo"), "", lang.t("end", "fim")].enumerated() {
                pen.dot(route[i], Theme.secondary, radius: 4)
                pen.text(name, CGPoint(x: route[i].x, y: route[i].y + 14))
            }
            // The green one is larger, so both show when they coincide.
            pen.dot(lens.point(RouteRace.inWorld(time)), Theme.pass, radius: 8)
            pen.dot(lens.point(race.inImage(time)), Theme.fail, radius: 5)
            for (i, (text, ink)) in [(lang.t("measured in the world", "medido no mundo"), Theme.pass), (lang.t("measured on screen", "medido na tela"), Theme.fail)].enumerated() {
                let y = 10 + Double(i) * 17
                pen.dot(CGPoint(x: 10, y: y), ink, radius: 4.5)
                pen.text(text, CGPoint(x: 20, y: y), ink, anchor: .leading, strong: true)
            }
        }
    }
}
