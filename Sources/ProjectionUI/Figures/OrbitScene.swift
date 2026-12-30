import LearnCore
import LearnUI
import SwiftUI

// A cena 3D das figuras: arrastar gira a câmera, como no Projetor de bolso, e a conta é a da etapa 10.

/// De onde uma cena é vista, em graus.
struct OrbitView: Hashable {
    var azimuth = 45.0
    var elevation = FigureMath.isoElevation

    static let isometric = OrbitView()
    static let above = OrbitView(azimuth: 0, elevation: 90)
    static let front = OrbitView(azimuth: 0, elevation: 0)

    /// O gesto do laboratório: 0,4 grau por unidade arrastada, com a volta em ±180° e a câmera acima do chão.
    func turned(by drag: CGSize) -> OrbitView {
        let turn = (azimuth - drag.width * 0.4 + 180).truncatingRemainder(dividingBy: 360)
        return OrbitView(azimuth: (turn < 0 ? turn + 360 : turn) - 180, elevation: min(90, max(0, elevation + drag.height * 0.4)))
    }
}

/// Como o mundo chega ao desenho: a câmera ortográfica, com `target` caindo em `middle`.
struct OrbitLens {
    let target: [Double]
    let scale: Double
    let middle: CGPoint
    let basis: CameraBasis

    init(_ view: OrbitView, target: [Double] = [0, 0, 0], scale: Double, middle: CGPoint) {
        self.target = target
        self.scale = scale
        self.middle = middle
        basis = FigureMath.cameraBasis(view.azimuth, view.elevation)
    }

    /// Uma câmera montada de outro jeito que não órbita e elevação.
    init(basis: CameraBasis, target: [Double] = [0, 0, 0], scale: Double, middle: CGPoint) {
        self.target = target
        self.scale = scale
        self.middle = middle
        self.basis = basis
    }

    /// A mesma lente, afastada e deslocada só o bastante para os pontos caberem no desenho.
    func fitting(_ points: [[Double]], in size: CGSize, margin: CGFloat) -> OrbitLens {
        let spots = points.map(OrbitLens(basis: basis, target: target, scale: 1, middle: .zero).point)
        guard let left = spots.map(\.x).min(), let right = spots.map(\.x).max(), let top = spots.map(\.y).min(), let bottom = spots.map(\.y).max() else { return self }
        let scale = min(scale, (size.width - margin * 2) / max(right - left, 1), (size.height - margin * 2) / max(bottom - top, 1))
        return OrbitLens(basis: basis, target: target, scale: scale, middle: CGPoint(
            x: min(max(middle.x, margin - left * scale), size.width - margin - right * scale),
            y: min(max(middle.y, margin - top * scale), size.height - margin - bottom * scale)))
    }

    /// Da cena para o olho, com comprimento 1.
    var toEye: [Double] { FigureMath.scale(basis.forward, -1) }

    func point(_ p: [Double]) -> CGPoint {
        let spot = FigureMath.projectOrtho(FigureMath.toCamera(p, eye: target, basis: basis), scale: scale, center: [middle.x, middle.y])
        return CGPoint(x: spot[0], y: spot[1])
    }

    /// Quanto o ponto está além do alvo; maior é mais longe do olho.
    func depth(_ p: [Double]) -> Double { FigureMath.dot(FigureMath.subtract(p, target), basis.forward) }

    /// O produto da normal com a direção do olho. A folga é a de `isFacing`.
    func facing(_ normal: [Double]) -> Double {
        let product = FigureMath.dot(normal, toEye)
        return abs(product) < 1e-9 ? 0 : product
    }
}

/// Os números que uma figura leva de um valor a outro durante uma animação.
nonisolated struct FigureValues: VectorArithmetic {
    var numbers: [Double]

    static var zero: FigureValues { FigureValues(numbers: []) }

    static func + (a: FigureValues, b: FigureValues) -> FigureValues { combine(a, b, +) }
    static func - (a: FigureValues, b: FigureValues) -> FigureValues { combine(a, b, -) }
    mutating func scale(by factor: Double) { numbers = numbers.map { $0 * factor } }
    var magnitudeSquared: Double { numbers.reduce(0) { $0 + $1 * $1 } }

    /// O zero que o SwiftUI usa não sabe quantos números há: o que falta vale zero.
    private static func combine(_ a: FigureValues, _ b: FigureValues, _ join: (Double, Double) -> Double) -> FigureValues {
        let count = max(a.numbers.count, b.numbers.count)
        return FigureValues(numbers: (0..<count).map { i in
            join(i < a.numbers.count ? a.numbers[i] : 0, i < b.numbers.count ? b.numbers[i] : 0)
        })
    }
}

/// Um desenho refeito com os valores do meio: numa troca animada a forma gira ou desliza até o lugar novo.
struct MovingScene<Content: View>: View, Animatable {
    nonisolated var animatableData: FigureValues
    let content: ([Double]) -> Content

    init(_ values: [Double], @ViewBuilder content: @escaping ([Double]) -> Content) {
        animatableData = FigureValues(numbers: values)
        self.content = content
    }

    var body: some View { content(animatableData.numbers) }
}

/// Uma cena que o aluno gira arrastando. Tudo o que depende da vista sai de `OrbitLens` dentro de `draw`.
struct OrbitScene: View {
    @Binding var view: OrbitView
    let size: CGSize
    let scale: Double
    let target: [Double]
    let middle: CGPoint
    let moving: [Double]
    let label: String
    let draw: (FigurePen, OrbitLens, [Double]) -> Void
    @State private var grabbed: (spot: CGPoint, view: OrbitView)?

    /// - scale: unidades do desenho por unidade do mundo. - target: o ponto do mundo que fica em `middle`,
    /// o centro do desenho se nada for dito. - moving: outros números que a figura anima, entregues a `draw`.
    init(_ width: CGFloat, _ height: CGFloat, view: Binding<OrbitView>, scale: Double, target: [Double] = [0, 0, 0], middle: CGPoint? = nil,
         moving: [Double] = [], label: String, draw: @escaping (FigurePen, OrbitLens, [Double]) -> Void) {
        _view = view
        size = CGSize(width: width, height: height)
        self.scale = scale
        self.target = target
        self.middle = middle ?? CGPoint(x: width / 2, y: height / 2)
        self.moving = moving
        self.label = label
        self.draw = draw
    }

    var body: some View {
        MovingScene([view.azimuth, view.elevation] + moving) { values in
            FigureScene(size.width, size.height, label: label, onDrag: drag, onRelease: { grabbed = nil }) { pen in
                draw(pen, OrbitLens(OrbitView(azimuth: values[0], elevation: values[1]), target: target, scale: scale, middle: middle), Array(values.dropFirst(2)))
            }
        }
        .pointerStyle(grabbed == nil ? .grabIdle : .grabActive)
    }

    private func drag(_ spot: CGPoint) {
        let start = grabbed ?? (spot, view)
        grabbed = start
        view = start.view.turned(by: CGSize(width: spot.x - start.spot.x, height: spot.y - start.spot.y))
    }
}

/// As vistas prontas e os dois ângulos de uma `OrbitScene`: o mesmo que arrastar, para o teclado e o VoiceOver.
struct OrbitControls: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Binding var view: OrbitView

    var body: some View {
        VStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { hint; presets }
                VStack(spacing: 6) { hint; presets }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { azimuth; elevation }
                VStack(spacing: 6) { azimuth; elevation }
            }
        }
    }

    private var hint: some View {
        Label(lang.t("Drag the drawing to turn it, or", "Arraste o desenho para girar, ou"), systemImage: "rotate.3d")
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .fixedSize()
    }

    private var presets: some View {
        HStack(spacing: 6) {
            preset(lang.t("Isometric", "Isométrica"), .isometric)
            preset(lang.t("From above", "De cima"), .above)
            preset(lang.t("From the front", "De frente"), .front)
        }
        .figureControls()
    }

    private func preset(_ title: String, _ target: OrbitView) -> some View {
        Toggle(title, isOn: Binding(get: { view == target }, set: { _ in withAnimation(still ? nil : .smooth(duration: 0.7)) { view = target } }))
            .toggleStyle(.button)
            .fixedSize()
    }

    private var azimuth: some View {
        FigureSlider(label: lang.t("Orbit", "Órbita"), value: $view.azimuth, range: -180...180, step: 5, text: lang.number(view.azimuth, 0) + "°")
    }

    private var elevation: some View {
        FigureSlider(label: lang.t("Elevation", "Elevação"), value: $view.elevation, range: 0...90, step: 5, text: lang.number(view.elevation, 1) + "°")
    }
}

/// O tom de uma face com luz de uma lâmpada fixa no mundo, para o volume aparecer sem contorno.
enum SolidInk {
    static func face(_ color: Color, normal: [Double]) -> Color {
        let tone = FigureMath.shade(normal, toLight: [0.55, 0.25, 1], ambient: 0.35)
        return color.mix(with: .black, by: (1 - tone) * 0.62)
    }
}

extension FigurePen {
    /// Uma face cheia com contorno, no tom da luz.
    func face(_ ring: [[Double]], _ lens: OrbitLens, _ color: Color, opacity: Double = 0.85, edge: Color = Theme.text) {
        let outline = ring.map(lens.point)
        fill(outline, SolidInk.face(color, normal: FigureMath.faceNormal(ring[0], ring[1], ring[2])).opacity(opacity))
        line(outline, edge, width: 1.5, closed: true)
    }

    /// Os três eixos do mundo, a partir da origem, com a letra na ponta de cada um.
    func axes(_ lens: OrbitLens, _ lengths: [Double], only: Set<Int> = [0, 1, 2]) {
        let from = lens.point([0, 0, 0])
        for (i, ink) in [AxisPalette.x, AxisPalette.y, AxisPalette.z].enumerated() where only.contains(i) {
            var end = [0.0, 0, 0]
            end[i] = lengths[i]
            let to = lens.point(end), length = hypot(to.x - from.x, to.y - from.y)
            // De topo o eixo é um ponto, e a letra ficaria em cima da origem.
            guard length > 6 else { continue }
            arrow(from, to, ink, width: 1.5)
            text(["X", "Y", "Z"][i], CGPoint(x: to.x + (to.x - from.x) / length * 10, y: to.y + (to.y - from.y) / length * 10), ink, strong: true)
        }
    }
}
