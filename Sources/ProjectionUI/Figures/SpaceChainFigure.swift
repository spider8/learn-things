import LearnCore
import LearnUI
import SwiftUI

/// The corner (20, 0, 10) of a piece, from its place in the piece to the window.
struct SpaceChain: Equatable {
    enum Change { case none, part, camera, window }

    var change = Change.none

    static let corner = [20.0, 0, 10]
    static let focal = 200.0
    static let center = [320.0, 200]

    var place: [Double] { [change == .part ? 50 : 30, 0, 0] }
    var eye: [Double] { [0, change == .camera ? 220 : 120, 0] }
    var panel: (width: Double, height: Double) { change == .window ? (640, 400) : (1000, 400) }

    func world(_ p: [Double]) -> [Double] { FigureMath.add(FigureMath.turnZ(p, 90), place) }
    func camera(_ p: [Double]) -> [Double] { FigureMath.toCamera(p, eye: eye, basis: FigureMath.cameraBasis(0, 0)) }
    func screen(_ p: [Double]) -> [Double] { FigureMath.projectPerspective(p, focal: Self.focal, center: Self.center) }
    func window(_ p: [Double]) -> [Double] {
        let fit = FigureMath.fit(width: panel.width, height: panel.height)
        return [fit.left + p[0] * fit.scale, fit.top + p[1] * fit.scale]
    }

    /// The same corner in the five spaces.
    var values: [[Double]] {
        let world = world(Self.corner), camera = camera(world), screen = screen(camera)
        return [Self.corner, world, camera, screen, window(screen)]
    }

    /// The first space in which the number is no longer the starting one.
    var firstChanged: Int {
        let original = SpaceChain().values
        return values.indices.first { FigureMath.length(FigureMath.subtract(values[$0], original[$0])) > 1e-9 } ?? values.count
    }
}

/// A stop in the queue: the space's name and the point in it. Clicking takes the figure there.
struct StageChip: View {
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let name: String
    let value: String
    var ink = Theme.text
    let lit: Bool
    var width = 108.0
    /// What the color says, for whoever is listening to the screen.
    var detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Text(name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                Text(value).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(ink)
            }
            .lineLimit(1)
            .fixedSize()
            .padding(6)
            .frame(minWidth: width * scale.figureScale)
            .background(accent.opacity(lit ? 0.28 : 0.06), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([name + ": " + value, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}

struct SpaceChainFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureStep) private var photographed
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var chain = SpaceChain()
    @State private var step = 1
    @State private var view = OrbitView(azimuth: 65, elevation: 30)
    @State private var grabbed: (spot: CGPoint, view: OrbitView)?
    private let mark = TokenPalette.number, moved = TokenPalette.op

    private var shown: Int { min(photographed ?? step, 4) }
    private var names: [String] {
        [lang.t("local", "local"), lang.t("world", "mundo"), lang.t("camera", "câmera"), lang.t("screen", "tela"), lang.t("panel", "painel")]
    }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Change", "Mudar"), selection: $chain.change, options: [
                (.none, lang.t("nothing", "nada")), (.part, lang.t("the part", "a peça")), (.camera, lang.t("the camera", "a câmera")), (.window, lang.t("the window", "a janela")),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) { ForEach(0..<5, id: \.self) { chip($0) } }
                VStack(spacing: 6) {
                    HStack(spacing: 5) { ForEach(0..<3, id: \.self) { chip($0) } }
                    HStack(spacing: 5) { ForEach(3..<5, id: \.self) { chip($0) } }
                }
            }
            FigureScene(400, 232, label: "\(names[shown]): \(text(shown))", onDrag: shown < 2 ? { drag($0) } : nil, onRelease: { grabbed = nil }) { pen in
                switch shown {
                case 0: solids(pen, inWorld: false)
                case 1: solids(pen, inWorld: true)
                case 2: fromAbove(pen)
                case 3: flat(pen, window: false)
                default: flat(pen, window: true)
                }
            }
            .pointerStyle(shown > 1 ? nil : grabbed == nil ? .grabIdle : .grabActive)
            FigureNote(note(shown), reserving: (0..<5).map(note), lines: .center).frame(maxWidth: 560)
            FigurePlayer(step: Binding(get: { shown }, set: { next in withAnimation(still ? nil : .smooth(duration: 0.4)) { step = next } }), count: 5, pace: .milliseconds(2200))
        }
    }

    private func text(_ i: Int) -> String { lang.point(chain.values[i], 1) }

    private func chip(_ i: Int) -> some View {
        StageChip(name: names[i], value: text(i), ink: i >= chain.firstChanged ? moved : Theme.text, lit: i == shown,
                  detail: i >= chain.firstChanged ? lang.t("changed", "mudou") : nil) { step = i }
    }

    private func note(_ i: Int) -> String {
        let values = chain.values, place = lang.point(chain.place), eye = lang.point(chain.eye)
        let fit = FigureMath.fit(width: chain.panel.width, height: chain.panel.height)
        func n(_ value: Double) -> String { lang.number(value, 1) }
        switch i {
        case 0: return lang.t("Where is the corner on the part? The part has not left the origin yet.", "Onde está o canto na peça? Ela ainda não saiu da origem.")
        case 1: return lang.t("Where is the part? It turns 90° around Z and adds \(place).", "Onde está a peça? Ela gira 90° em torno de Z e soma \(place).")
        case 2: return lang.t("Seen from where? Subtract the eye, \(eye), and measure on the three arrows: \(n(values[2][0])) to the right, \(n(values[2][1])) up, \(n(values[2][2])) ahead.",
                              "Vista de onde? Subtraia o olho, \(eye), e meça nas três setas: \(n(values[2][0])) à direita, \(n(values[2][1])) acima, \(n(values[2][2])) à frente.")
        case 3: return lang.t("How large does it look? 200 × \(n(values[2][0])) / \(n(values[2][2])) + 320 = \(n(values[3][0])), and 200 − 200 × \(n(values[2][1])) / \(n(values[2][2])) = \(n(values[3][1])).",
                              "De que tamanho aparece? 200 × \(n(values[2][0])) / \(n(values[2][2])) + 320 = \(n(values[3][0])), e 200 − 200 × \(n(values[2][1])) / \(n(values[2][2])) = \(n(values[3][1])).")
        default: return lang.t("Where in the window? Scale \(n(fit.scale)), left margin \(n(fit.left)): \(n(values[3][0])) + \(n(fit.left)) = \(n(values[4][0])).",
                               "Onde na janela? Escala \(n(fit.scale)), margem esquerda \(n(fit.left)): \(n(values[3][0])) + \(n(fit.left)) = \(n(values[4][0])).")
        }
    }

    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, view)
        grabbed = start
        view = start.view.turned(by: CGSize(width: spot.x - start.spot.x, height: spot.y - start.spot.y))
    }

    private let part = FigureMath.boxVertices(20, 20, 10)

    private func solids(_ pen: FigurePen, inWorld: Bool) {
        let lens = OrbitLens(view, target: inWorld ? [30, 95, 0] : [12, 12, 5], scale: inWorld ? 1.4 : 4.2, middle: CGPoint(x: inWorld ? 218 : 200, y: 116))
        pen.axes(lens, inWorld ? [84, 228, 40] : [32, 32, 20])
        let corners = inWorld ? part.map(chain.world) : part
        if inWorld {
            for ring in FigureMath.boxFaces.prefix(2) { pen.line(ring.map { lens.point(part[$0]) }, Theme.tertiary, width: 1, dash: [3, 3], closed: true) }
        }
        for ring in FigureMath.boxFaces.map({ $0.map { corners[$0] } }) where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
            pen.face(ring, lens, accent, opacity: 1)
        }
        if inWorld {
            pen.dot(lens.point(chain.eye), Theme.link, radius: 6)
            pen.text(lang.t("eye", "olho"), CGPoint(x: lens.point(chain.eye).x + 11, y: lens.point(chain.eye).y + 12), Theme.link, anchor: .leading, strong: true)
        }
        corner(pen, lens.point(inWorld ? chain.values[1] : SpaceChain.corner), of: corners.map { lens.point($0) })
    }

    /// Camera space seen from above: the eye at the bottom, depth upward.
    private func fromAbove(_ pen: FigurePen) {
        let unit = 0.86
        func at(_ p: [Double]) -> CGPoint { CGPoint(x: 150 + p[0] * unit, y: 208 - p[2] * unit) }
        let p = chain.values[2], eye = at([0, 0, 0]), foot = at([0, 0, p[2]])
        pen.text(lang.t("from above", "visto de cima"), CGPoint(x: 4, y: 8), anchor: .leading)
        pen.arrow(eye, at([0, 0, 222]), CameraInk.depth.opacity(0.7), width: 1.5)
        pen.line(FigureMath.boxFaces[1].map { at(chain.camera(chain.world(part[$0]))) }, accent, width: 2, closed: true)
        pen.line([eye, foot], CameraInk.depth, width: 3)
        pen.line([foot, at(p)], CameraInk.right, width: 3)
        pen.text(lang.number(p[2], 1), CGPoint(x: eye.x - 8, y: (eye.y + foot.y) / 2), CameraInk.depth, anchor: .trailing, strong: true)
        pen.text(lang.number(p[0], 1), CGPoint(x: (foot.x + at(p).x) / 2, y: foot.y + 11), CameraInk.right, strong: true)
        pen.dot(eye, Theme.link, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x + 11, y: eye.y + 4), Theme.link, anchor: .leading, strong: true)
        corner(pen, at(p), of: part.map { at(chain.camera(chain.world($0))) })
    }

    /// The 640 × 400 screen alone, or already inside the window with the margins.
    private func flat(_ pen: FigurePen, window: Bool) {
        let panel = window ? chain.panel : (width: 640, height: 400)
        let unit = min(392 / panel.width, 208 / panel.height), left = 200 - panel.width * unit / 2, top = 20.0
        func at(_ p: [Double]) -> CGPoint { CGPoint(x: left + p[0] * unit, y: top + p[1] * unit) }
        func place(_ p: [Double]) -> CGPoint { at(window ? chain.window(p) : p) }
        func frame(_ corners: [CGPoint], _ ink: Color) { pen.line(corners, ink, width: 1.5, closed: true) }
        let area = [[0.0, 0], [640, 0], [640, 400], [0, 400]].map(place)
        pen.fill(area, Theme.fill)
        frame(area, Theme.secondary)
        pen.text("640 × 400", CGPoint(x: area[3].x + 5, y: area[3].y - 9), anchor: .leading)
        if window {
            frame([[0.0, 0], [panel.width, 0], [panel.width, panel.height], [0, panel.height]].map(at), Theme.text)
            pen.text("\(lang.t("window", "janela")) \(lang.number(panel.width)) × \(lang.number(panel.height))", CGPoint(x: left, y: 8), anchor: .leading)
        }
        let seen = part.map { chain.screen(chain.camera(chain.world($0))) }
        for face in FigureMath.boxFaces {
            let ring = face.map { chain.world(part[$0]) }, normal = FigureMath.faceNormal(ring[0], ring[1], ring[2])
            guard FigureMath.dot(normal, FigureMath.subtract(chain.eye, ring[0])) > 1e-9 else { continue }
            pen.fill(face.map { place(seen[$0]) }, SolidInk.face(accent, normal: normal))
            pen.line(face.map { place(seen[$0]) }, Theme.text, width: 1, closed: true)
        }
        let spot = place(chain.values[3]), origin = at([0, 0])
        pen.line([CGPoint(x: spot.x, y: origin.y), spot], mark.opacity(0.7), width: 1, dash: [3, 3])
        pen.line([CGPoint(x: origin.x, y: spot.y), spot], mark.opacity(0.7), width: 1, dash: [3, 3])
        corner(pen, spot, of: seen.map(place))
    }

    /// The followed corner, with the name outside the piece.
    private func corner(_ pen: FigurePen, _ spot: CGPoint, of part: [CGPoint]) {
        let away = CGPoint(x: spot.x - part.map(\.x).reduce(0, +) / 8, y: spot.y - part.map(\.y).reduce(0, +) / 8), length = max(hypot(away.x, away.y), 1)
        pen.dot(spot, mark, radius: 5.5)
        pen.text("P", CGPoint(x: spot.x + away.x / length * 15, y: spot.y + away.y / length * 15), mark, strong: true)
    }
}
