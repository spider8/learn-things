import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum ConvexFigures: String, FigureGroup {
    case convexOrNot = "convex-or-not"

    var body: some View {
        switch self {
        case .convexOrNot: ConvexOrNotFigure()
        }
    }
}

/// A piece standing on a floor plan: the box, or the L with an inward corner.
enum StudyPlan: CaseIterable, Hashable {
    case box, ell

    static let height = 30.0

    var plan: [[Double]] {
        switch self {
        case .box: [[0, 0], [40, 0], [40, 40], [0, 40]]
        case .ell: [[0, 0], [40, 0], [40, 15], [15, 15], [15, 40], [0, 40]]
        }
    }

    /// The lid first, then the walls in plan order. The base never shows with the camera above the floor.
    var faces: [[[Double]]] {
        let low = plan.map { $0 + [0] }, high = plan.map { $0 + [Self.height] }
        return [high] + plan.indices.map { i in
            let j = (i + 1) % plan.count
            return [low[i], low[j], high[j], high[i]]
        }
    }

    /// The L's two inner walls, each with the arm that can be in front of it.
    func hider(of face: Int) -> Block? {
        guard self == .ell else { return nil }
        return switch face {
        case 3: Block(origin: [0, 0, 0], size: [15, 40, Self.height])
        case 4: Block(origin: [0, 0, 0], size: [40, 15, Self.height])
        default: nil
        }
    }

    func isFacing(_ face: Int, _ lens: OrbitLens) -> Bool { lens.facing(FigureMath.faceNormal(faces[face][0], faces[face][1], faces[face][2])) > 0 }

    /// The part of the face that the other arm covers on screen.
    func covered(_ face: Int, _ lens: OrbitLens) -> [[Double]] {
        guard let arm = hider(of: face), isFacing(face, lens) else { return [] }
        // The y = 15 wall is covered when the eye is on the negative x side, and the x = 15 one, on
        // the negative y side.
        guard lens.toEye[face == 3 ? 0 : 1] < -1e-9 else { return [] }
        return FigureMath.overlap(outline(face, lens), arm.outline(lens))
    }

    func outline(_ face: Int, _ lens: OrbitLens) -> [[Double]] { faces[face].map { let p = lens.point($0); return [p.x, p.y] } }

    func hiddenShare(_ face: Int, _ lens: OrbitLens) -> Double {
        let covered = covered(face, lens)
        return covered.count < 3 ? 0 : abs(FigureMath.signedArea(covered) / FigureMath.signedArea(outline(face, lens)))
    }
}

private struct ConvexOrNotFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var view = OrbitView(azimuth: 120, elevation: 20)
    @State private var shape = StudyPlan.ell
    @State private var listed = false
    private let innerInk = TokenPalette.number

    private var lens: OrbitLens { OrbitLens(view, target: [20, 20, 15], scale: 3.9, middle: CGPoint(x: 140, y: 125)) }

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { shapes; paints }
                VStack(spacing: 8) { shapes; paints }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) { scene.frame(width: 280 * scale.figureScale); table }
                VStack(spacing: 14) { scene; table }
            }
            FigureNote(note, color: listed && worst > 0 ? Theme.fail : Theme.secondary, reserving: notes, lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    private var shapes: some View {
        FigurePicker(label: lang.t("Shape", "Forma"), selection: $shape, options: [(.box, lang.t("box", "caixa")), (.ell, lang.t("L shape", "peça em L"))])
    }

    private var paints: some View {
        FigurePicker(label: lang.t("Drawing", "Desenho"), selection: $listed, options: [
            (false, lang.t("as it is", "como ela é")), (true, lang.t("culling alone", "só com o descarte")),
        ])
    }

    /// How much of the most hidden wall disappears.
    private var worst: Double { shape.faces.indices.map { shape.hiddenShare($0, lens) }.max() ?? 0 }

    private var scene: some View {
        OrbitScene(280, 250, view: $view, scale: 3.9, target: [20, 20, 15], middle: CGPoint(x: 140, y: 125), label: lang.t(
            "\(shape == .box ? "A box" : "An L-shaped part") from azimuth \(Int(view.azimuth)), elevation \(Int(view.elevation)). Hidden share of the wall most covered: \(percent(worst)).",
            "\(shape == .box ? "Uma caixa" : "Uma peça em L") vista do azimute \(Int(view.azimuth)), elevação \(Int(view.elevation)). Parte escondida da parede mais coberta: \(percent(worst)).")) { pen, lens, _ in
            let facing = shape.faces.indices.filter { shape.isFacing($0, lens) }
            let inner = facing.filter { shape.hider(of: $0) != nil }, outer = facing.filter { shape.hider(of: $0) == nil && $0 > 0 }
            // The inner ones underneath, then the outer ones, and the lid, which nothing covers:
            // that way the piece comes out right. With culling alone, the inner ones land on top.
            for face in (listed ? [0] + outer + inner : inner + outer + [0]) where facing.contains(face) {
                pen.face(shape.faces[face], lens, inner.contains(face) ? innerInk : accent, opacity: 1)
            }
            guard !listed else { return }
            for face in inner {
                let patch = shape.covered(face, lens).map { CGPoint(x: $0[0], y: $0[1]) }
                guard patch.count > 2 else { continue }
                pen.fill(patch, innerInk.opacity(0.22))
                pen.line(patch, innerInk, width: 1.4, dash: [4, 4], closed: true)
            }
        }
    }

    private var table: some View {
        let order = shape == .ell ? [4, 3, 2, 5, 1, 6, 0] : [2, 3, 1, 4, 0]
        return ZStack(alignment: .top) {
            // The L has more rows: the box keeps its height.
            if shape == .box { rows([4, 3, 2, 5, 1, 6, 0], .ell).hidden().accessibilityHidden(true) }
            rows(order, shape)
        }
    }

    private func rows(_ order: [Int], _ shape: StudyPlan) -> some View {
        Grid(horizontalSpacing: 16, verticalSpacing: 7) {
            GridRow {
                Text(lang.t("face", "face")).gridColumnAlignment(.leading)
                Text(lang.t("side", "lado")).gridColumnAlignment(.leading)
                Text(lang.t("hidden", "escondida")).gridColumnAlignment(.trailing)
            }
            .fontWeight(.semibold)
            .foregroundStyle(Theme.secondary)
            ForEach(order, id: \.self) { face in
                let facing = shape.isFacing(face, lens), share = shape.hiddenShare(face, lens), isInner = shape.hider(of: face) != nil
                GridRow {
                    Text(name(face, shape)).fontWeight(.medium).foregroundStyle(isInner ? innerInk : Theme.text)
                    ZStack(alignment: .leading) {
                        Text(lang.t("turned away", "de costas")).hidden()
                        Text(facing ? lang.t("facing", "de frente") : lang.t("turned away", "de costas")).foregroundStyle(facing ? Theme.pass : Theme.secondary)
                    }
                    Text(facing ? percent(share) : lang.t("culled", "descartada")).monospacedDigit()
                        .fontWeight(share > 0.005 ? .bold : .regular)
                        .foregroundStyle(share > 0.005 ? Theme.fail : Theme.secondary)
                        .frame(width: 74 * scale.figureScale, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
        .fixedSize()
    }

    private func name(_ face: Int, _ shape: StudyPlan) -> String {
        guard face > 0 else { return lang.t("top", "tampo") }
        let a = shape.plan[face - 1], b = shape.plan[face % shape.plan.count]
        return lang.t("wall ", "parede ") + (a[0] == b[0] ? "x = \(Int(a[0]))" : "y = \(Int(a[1]))")
    }

    private func percent(_ share: Double) -> String { lang.number(share * 100, 0) + (lang == .pt ? " %" : "%") }

    private var notes: [String] {
        [lang.t("On the box, every face turned toward you shows whole, from any side.", "Na caixa, toda face de frente aparece inteira, de qualquer lado."),
         lang.t("From this side no arm covers an inner wall. Keep turning.", "Deste lado nenhum braço cobre uma parede de dentro. Continue girando."),
         lang.t("The inner wall faces you and passes the test, and even so the other arm hides part of it.",
                "A parede de dentro está de frente e passa no teste, e mesmo assim o outro braço esconde um pedaço dela."),
         lang.t("With culling alone, the inner wall is painted over the arm that should hide it.",
                "Só com o descarte, a parede de dentro é pintada por cima do braço que devia escondê-la.")]
    }

    private var note: String {
        guard shape == .ell else { return notes[0] }
        return worst < 0.005 ? notes[1] : notes[listed ? 3 : 2]
    }
}
