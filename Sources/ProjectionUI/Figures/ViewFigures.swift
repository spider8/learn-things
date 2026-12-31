import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The camera: measuring and projecting.
enum ViewFigures: String, FigureGroup {
    case cameraAxes = "camera-axes"
    case orthoDepth = "ortho-depth"
    case fieldOfView = "field-of-view"

    var body: some View {
        switch self {
        case .cameraAxes: CameraAxesFigure()
        case .orthoDepth: OrthoDepthFigure()
        case .fieldOfView: FieldOfViewFigure()
        }
    }
}

/// The camera's three measurements, in the same color in all figures.
enum CameraInk {
    static let right = AxisPalette.x
    static let up = AxisPalette.z
    static let depth = AxisPalette.y
}

/// The eye moves and the point stays: seen from above it's the camera that moves, and in the image
/// it's the point.
private struct CameraAxesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var eye = 0.0

    var body: some View {
        let seen = FigureMath.toFrontCamera([3, 4, 5], eye: [eye, 10, 0])
        VStack(spacing: 14) {
            FigureScene(424, 236, label: lang.t(
                "The point is \(lang.number(seen[0])) to the right, 5 up and 6 ahead of the eye.",
                "O ponto está \(lang.number(seen[0])) à direita, 5 acima e 6 adiante do olho.")) { draw($0, seen) }
            FigureSlider(label: lang.t("Eye along X", "Olho em X"), value: $eye, range: -2...4, step: 0.5, text: lang.number(eye))
            LiveCode(["const basis = cameraBasis(0, 0);", "toCamera([3, 4, 5], \(codeList([eye, 10, 0])), basis); // \(codeList(seen))"],
                     reserving: [["toCamera([3, 4, 5], [-1.5, 10, 0], basis); // [-0.5, 5, 6]"]])
        }
    }

    private func draw(_ pen: FigurePen, _ seen: [Double]) {
        let unit = 21.0
        // Seen from above: the camera's forward goes up on the page.
        func above(_ x: Double, _ ahead: Double) -> CGPoint { CGPoint(x: 62 + x * unit, y: 196 - ahead * unit) }
        pen.text(lang.t("from above", "visto de cima"), CGPoint(x: 90, y: 8))
        let camera = above(eye, 0), point = above(3, 6)
        pen.line([camera, above(eye, 7.6)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.arrow(camera, above(eye, 6), CameraInk.depth)
        pen.arrow(above(eye, 6), point, CameraInk.right)
        pen.dot(camera, Theme.link, radius: 7)
        pen.text(lang.t("eye", "olho"), CGPoint(x: camera.x, y: camera.y + 11), Theme.link, anchor: .top, strong: true)
        let side = eye > 3 ? 8.0 : -8.0
        pen.text(lang.t("depth 6", "profundidade 6"), CGPoint(x: camera.x - side, y: above(0, 2.6).y), CameraInk.depth, anchor: side < 0 ? .leading : .trailing, strong: true)
        pen.dot(point, Theme.text, radius: 5.5)

        let frame = CGRect(x: 228, y: 26, width: 190, height: 176), center = CGPoint(x: 313, y: 172)
        pen.text(lang.t("what the camera sees", "o que a câmera vê"), CGPoint(x: frame.midX, y: 8))
        let corners = [CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY), CGPoint(x: frame.minX, y: frame.maxY)]
        pen.fill(corners, Theme.fill)
        pen.line(corners, Theme.tertiary, closed: true)
        pen.line([CGPoint(x: frame.minX, y: center.y), CGPoint(x: frame.maxX, y: center.y)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.line([CGPoint(x: center.x, y: frame.minY), center], Theme.tertiary, width: 1, dash: [4, 4])
        let foot = CGPoint(x: center.x + seen[0] * 18, y: center.y), spot = CGPoint(x: foot.x, y: center.y - seen[1] * 24)
        // Near the right edge of the frame the height's name moves inward.
        let inside = seen[0] < 0 || seen[0] > 3.5
        pen.arrow(center, foot, CameraInk.right)
        pen.arrow(foot, spot, CameraInk.up)
        pen.dot(spot, Theme.text, radius: 5.5)
        pen.text(lang.t("right ", "direita ") + lang.number(seen[0]), CGPoint(x: center.x + seen[0] * 9, y: center.y + 6), CameraInk.right, anchor: .top, strong: true)
        pen.text(lang.t("up 5", "alto 5"), CGPoint(x: foot.x + (inside ? -7 : 7), y: center.y - 60), CameraInk.up, anchor: inside ? .trailing : .leading, strong: true)
    }
}

private struct OrthoDepthFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var depth = 400.0

    var body: some View {
        VStack(spacing: 14) {
            FigureScene(330, 226, label: lang.t(
                "Seen from above, the point at depth \(lang.number(depth)) reaches the screen 20 to the right of the center.",
                "Visto de cima, o ponto na profundidade \(lang.number(depth)) chega à tela 20 à direita do centro."), draw: draw)
            FigureSlider(label: lang.t("Depth", "Profundidade"), value: $depth, range: 100...900, step: 50, text: lang.number(depth))
            LiveCode(["projectOrtho([10, 5, \(codeNumber(depth))], 2, [320, 200]); // [340, 190]"])
            FigureNote(lang.t("The line runs parallel to the axis, so the depth never moves the point on the screen.",
                              "A linha corre paralela ao eixo, e a profundidade nunca move o ponto na tela."), lines: .center)
        }
    }

    private func draw(_ pen: FigurePen) {
        let axis = 130.0, screen = 188.0, hit = CGPoint(x: axis + 60, y: screen)
        let point = CGPoint(x: hit.x, y: screen - depth * 0.175)
        pen.line([CGPoint(x: axis, y: screen), CGPoint(x: axis, y: 20)], Theme.tertiary, width: 1, dash: [4, 4])
        pen.text(lang.t("camera axis", "eixo da câmera"), CGPoint(x: axis, y: 14), anchor: .bottom)
        pen.line([CGPoint(x: 40, y: screen), CGPoint(x: 290, y: screen)], Theme.secondary, width: 3)
        pen.text(lang.t("screen", "tela"), CGPoint(x: 40, y: screen + 8), anchor: .topLeading)
        pen.arrow(point, CGPoint(x: hit.x, y: screen - 3), CameraInk.depth)
        pen.line([CGPoint(x: axis, y: screen), hit], CameraInk.right, width: 5)
        pen.text("2 × 10 = 20", CGPoint(x: (axis + hit.x) / 2, y: screen + 8), CameraInk.right, anchor: .top, strong: true)
        pen.dot(point, Theme.text, radius: 6)
        pen.text(lang.t("point", "ponto"), CGPoint(x: point.x + 12, y: point.y), Theme.text, anchor: .leading, strong: true)
        pen.dot(hit, CameraInk.right, radius: 5)
    }
}

private struct FieldOfViewFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var field = 90.0

    var body: some View {
        let focal = FigureMath.focalLength(height: 400, field: FigureMath.radians(field))
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Field of view", "Campo de visão"), selection: $field, options: [90, 60, 30].map { ($0, "\(Int($0))°") })
            FigureScene(400, 190, label: lang.t(
                "A field of \(Int(field))° puts the screen, 400 tall, \(lang.number(focal, 0)) away from the eye.",
                "Um campo de \(Int(field))° põe a tela, de 400 de altura, a \(lang.number(focal, 0)) do olho.")) { draw($0, focal) }
            FigureSlider(label: lang.t("Field of view", "Campo"), value: $field, range: 30...100, step: 1, text: "\(Int(field))°")
            LiveCode(["focalLength(400, radians(\(codeNumber(field)))); // \(codeNumber(focal, 2))"], reserving: [["focalLength(400, radians(100)); // 746.41"]])
        }
    }

    private func draw(_ pen: FigurePen, _ focal: Double) {
        let unit = 0.4, eye = CGPoint(x: 200 - focal * 0.2, y: 86), x = eye.x + focal * unit, half = 200 * unit
        let top = CGPoint(x: x, y: eye.y - half), foot = CGPoint(x: x, y: eye.y), bottom = CGPoint(x: x, y: eye.y + half)
        pen.fill([eye, top, bottom], CameraInk.depth.opacity(0.1))
        pen.fill([eye, top, foot], CameraInk.depth.opacity(0.16))
        pen.line([bottom, eye, top], CameraInk.depth)
        pen.line([eye, foot], TokenPalette.number, width: 3)
        pen.line([top, bottom], Theme.secondary, width: 3)
        pen.line([top, foot], CameraInk.up, width: 4)
        pen.arc(eye, radius: 18, from: -field / 2, to: field / 2, Theme.text)
        pen.dot(eye, Theme.link, radius: 6)
        pen.text(lang.t("eye", "olho"), CGPoint(x: eye.x - 2, y: eye.y + 12), Theme.link, anchor: .topTrailing, strong: true)
        pen.text("200", CGPoint(x: x + 8, y: eye.y - half / 2), CameraInk.up, anchor: .leading, strong: true)
        pen.text(lang.t("screen", "tela"), CGPoint(x: x + 8, y: eye.y + half / 2), anchor: .leading)
        pen.text("f = " + lang.number(focal, 0), CGPoint(x: x - 6, y: eye.y + 5), TokenPalette.number, anchor: .topTrailing, strong: true)
    }
}
