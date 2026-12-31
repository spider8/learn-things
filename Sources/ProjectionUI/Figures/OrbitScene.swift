import LearnCore
import LearnUI
import SwiftUI

// The figures' 3D scene: dragging rotates the camera, as in the pocket projector, and the
// calculation is that of stage 10.

/// Where a scene is seen from, in degrees.
struct OrbitView: Hashable {
    var azimuth = 45.0
    var elevation = FigureMath.isoElevation

    static let isometric = OrbitView()
    static let above = OrbitView(azimuth: 0, elevation: 90)
    static let front = OrbitView(azimuth: 0, elevation: 0)

    /// The lab's gesture: 0.4 degrees per unit dragged, with the turn wrapping at ±180° and the
    /// camera above the floor.
    func turned(by drag: CGSize) -> OrbitView {
        let turn = (azimuth - drag.width * 0.4 + 180).truncatingRemainder(dividingBy: 360)
        return OrbitView(azimuth: (turn < 0 ? turn + 360 : turn) - 180, elevation: min(90, max(0, elevation + drag.height * 0.4)))
    }
}

/// How the world reaches the drawing: the orthographic camera, with `target` landing on `middle`.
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

    /// A camera built in some way other than orbit and elevation.
    init(basis: CameraBasis, target: [Double] = [0, 0, 0], scale: Double, middle: CGPoint) {
        self.target = target
        self.scale = scale
        self.middle = middle
        self.basis = basis
    }

    /// The same lens, moved away and shifted just enough for the points to fit in the drawing.
    func fitting(_ points: [[Double]], in size: CGSize, margin: CGFloat) -> OrbitLens {
        let spots = points.map(OrbitLens(basis: basis, target: target, scale: 1, middle: .zero).point)
        guard let left = spots.map(\.x).min(), let right = spots.map(\.x).max(), let top = spots.map(\.y).min(), let bottom = spots.map(\.y).max() else { return self }
        let scale = min(scale, (size.width - margin * 2) / max(right - left, 1), (size.height - margin * 2) / max(bottom - top, 1))
        return OrbitLens(basis: basis, target: target, scale: scale, middle: CGPoint(
            x: min(max(middle.x, margin - left * scale), size.width - margin - right * scale),
            y: min(max(middle.y, margin - top * scale), size.height - margin - bottom * scale)))
    }

    /// From the scene to the eye, with length 1.
    var toEye: [Double] { FigureMath.scale(basis.forward, -1) }

    func point(_ p: [Double]) -> CGPoint {
        let spot = FigureMath.projectOrtho(FigureMath.toCamera(p, eye: target, basis: basis), scale: scale, center: [middle.x, middle.y])
        return CGPoint(x: spot[0], y: spot[1])
    }

    /// How far the point is beyond the target; larger is farther from the eye.
    func depth(_ p: [Double]) -> Double { FigureMath.dot(FigureMath.subtract(p, target), basis.forward) }

    /// The product of the normal with the eye direction. The tolerance is that of `isFacing`.
    func facing(_ normal: [Double]) -> Double {
        let product = FigureMath.dot(normal, toEye)
        return abs(product) < 1e-9 ? 0 : product
    }
}

/// The numbers a figure takes from one value to another during an animation.
nonisolated struct FigureValues: VectorArithmetic {
    var numbers: [Double]

    static var zero: FigureValues { FigureValues(numbers: []) }

    static func + (a: FigureValues, b: FigureValues) -> FigureValues { combine(a, b, +) }
    static func - (a: FigureValues, b: FigureValues) -> FigureValues { combine(a, b, -) }
    mutating func scale(by factor: Double) { numbers = numbers.map { $0 * factor } }
    var magnitudeSquared: Double { numbers.reduce(0) { $0 + $1 * $1 } }

    /// The zero SwiftUI uses doesn't know how many numbers there are: whatever is missing counts as zero.
    private static func combine(_ a: FigureValues, _ b: FigureValues, _ join: (Double, Double) -> Double) -> FigureValues {
        let count = max(a.numbers.count, b.numbers.count)
        return FigureValues(numbers: (0..<count).map { i in
            join(i < a.numbers.count ? a.numbers[i] : 0, i < b.numbers.count ? b.numbers[i] : 0)
        })
    }
}

/// A drawing redone with the in-between values: in an animated change the shape rotates or slides
/// to its new place.
struct MovingScene<Content: View>: View, Animatable {
    nonisolated var animatableData: FigureValues
    let content: ([Double]) -> Content

    init(_ values: [Double], @ViewBuilder content: @escaping ([Double]) -> Content) {
        animatableData = FigureValues(numbers: values)
        self.content = content
    }

    var body: some View { content(animatableData.numbers) }
}

/// A scene the learner rotates by dragging. Everything that depends on the view comes from
/// `OrbitLens` inside `draw`.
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

    /// - scale: drawing units per world unit. - target: the world point that sits at `middle`, the
    ///   center of the drawing if nothing is said. - moving: other numbers the figure animates,
    ///   handed to `draw`.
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

/// The ready-made views and the two angles of an `OrbitScene`: the same as dragging, for the
/// keyboard and VoiceOver.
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

/// The tone of a face lit by a lamp fixed in the world, so the volume shows without an outline.
enum SolidInk {
    static func face(_ color: Color, normal: [Double]) -> Color {
        let tone = FigureMath.shade(normal, toLight: [0.55, 0.25, 1], ambient: 0.35)
        return color.mix(with: .black, by: (1 - tone) * 0.62)
    }
}

extension FigurePen {
    /// A filled face with an outline, in the light's tone.
    func face(_ ring: [[Double]], _ lens: OrbitLens, _ color: Color, opacity: Double = 0.85, edge: Color = Theme.text) {
        let outline = ring.map(lens.point)
        fill(outline, SolidInk.face(color, normal: FigureMath.faceNormal(ring[0], ring[1], ring[2])).opacity(opacity))
        line(outline, edge, width: 1.5, closed: true)
    }

    /// The three world axes, from the origin, with the letter at the tip of each.
    func axes(_ lens: OrbitLens, _ lengths: [Double], only: Set<Int> = [0, 1, 2]) {
        let from = lens.point([0, 0, 0])
        for (i, ink) in [AxisPalette.x, AxisPalette.y, AxisPalette.z].enumerated() where only.contains(i) {
            var end = [0.0, 0, 0]
            end[i] = lengths[i]
            let to = lens.point(end), length = hypot(to.x - from.x, to.y - from.y)
            // Seen end-on the axis is a point, and the letter would sit on top of the origin.
            guard length > 6 else { continue }
            arrow(from, to, ink, width: 1.5)
            text(["X", "Y", "Z"][i], CGPoint(x: to.x + (to.x - from.x) / length * 10, y: to.y + (to.y - from.y) / length * 10), ink, strong: true)
        }
    }
}
