import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum PaintFigures: String, FigureGroup {
    case painterOrder = "painter-order"
    case painterCycle = "painter-cycle"

    var body: some View {
        switch self {
        case .painterOrder: PainterOrderFigure()
        case .painterCycle: PainterCycleFigure()
        }
    }
}

/// A world box with its sides along the axes.
struct Block: Equatable {
    let origin, size: [Double]

    var end: [Double] { FigureMath.add(origin, size) }
    var center: [Double] { FigureMath.add(origin, FigureMath.scale(size, 0.5)) }
    var corners: [[Double]] { FigureMath.boxVertices(size[0], size[1], size[2]).map { FigureMath.add($0, origin) } }

    func outline(_ lens: OrbitLens) -> [[Double]] { FigureMath.hull(corners.map { let p = lens.point($0); return [p.x, p.y] }) }

    /// Whether this box is in front of the other where the two overlap. Two boxes that don't
    /// intersect have a gap along some axis, and the one on the eye's side of that axis is in
    /// front.
    func isInFront(of other: Block, toEye: [Double]) -> Bool {
        (0..<3).contains { i in
            (toEye[i] > 1e-9 && origin[i] >= other.end[i] - 1e-9) || (toEye[i] < -1e-9 && end[i] <= other.origin[i] + 1e-9)
        }
    }
}

/// The painter's algorithm and where it goes wrong.
enum Painter {
    struct Mistake {
        /// Who should have shown, who was painted on top, and the patch of screen where that happens.
        let hidden, over: Int
        let patch: [[Double]]
    }

    /// From the farthest center to the nearest; on a tie the list order holds, as in `paintOrder`.
    static func byCenter(_ blocks: [Block], _ lens: OrbitLens) -> [Int] {
        let depths = blocks.map { lens.depth($0.center) }
        return blocks.indices.sorted { abs(depths[$0] - depths[$1]) < 1e-9 ? $0 < $1 : depths[$0] > depths[$1] }
    }

    static func mistakes(_ blocks: [Block], order: [Int], _ lens: OrbitLens) -> [Mistake] {
        order.indices.flatMap { below in
            order.indices.dropFirst(below + 1).compactMap { above -> Mistake? in
                let a = blocks[order[below]], b = blocks[order[above]]
                guard a.isInFront(of: b, toEye: lens.toEye) else { return nil }
                let patch = FigureMath.overlap(a.outline(lens), b.outline(lens))
                return abs(FigureMath.signedArea(patch)) > 1 ? Mistake(hidden: order[below], over: order[above], patch: patch) : nil
            }
        }
    }

    /// An order with no errors at all, when there is one: each goes in after all those it covers.
    static func safeOrder(_ blocks: [Block], _ lens: OrbitLens) -> [Int]? {
        var left = Array(blocks.indices), order: [Int] = []
        while !left.isEmpty {
            guard let next = left.first(where: { i in mistakes(blocks, order: [i] + left.filter { $0 != i }, lens).allSatisfy { $0.hidden != i } }) else { return nil }
            order.append(next)
            left.removeAll { $0 == next }
        }
        return order
    }
}

private extension FigurePen {
    /// A box's front faces. In a single box none covers another.
    func block(_ block: Block, _ lens: OrbitLens, _ color: Color, opacity: Double = 1) {
        let corners = block.corners
        for ring in FigureMath.boxFaces.map({ $0.map { corners[$0] } }) where lens.facing(FigureMath.faceNormal(ring[0], ring[1], ring[2])) > 0 {
            face(ring, lens, color, opacity: opacity, edge: Theme.text.opacity(opacity))
        }
    }
}

private func spots(_ patch: [[Double]]) -> [CGPoint] { patch.map { CGPoint(x: $0[0], y: $0[1]) } }

// MARK: The bar and the cube

/// The lab's two-piece scene: the long bar and the cube standing in front of one end of it.
enum BarAndCube {
    static let cube = Block(origin: [-92, 22, 0], size: [30, 30, 30])
    static let bar = Block(origin: [-100, -20, 0], size: [200, 26, 34])
    static let slices = (0..<4).map { Block(origin: [-100 + 50 * Double($0), -20, 0], size: [50, 26, 34]) }

    /// The bar comes before the cube in the list, as in the lab scene.
    static func blocks(split: Bool) -> [Block] { (split ? slices : [bar]) + [cube] }

    /// The text's depth: the product of the center with the eye direction of length √3, with the
    /// sign flipped.
    static func depth(_ block: Block, _ lens: OrbitLens) -> Double { lens.depth(block.center) * 3.0.squareRoot() }
}

private struct PainterOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @Environment(\.figureStep) private var photographed
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var view = OrbitView.isometric
    @State private var split = false
    @State private var step = 2
    private let cubeInk = TokenPalette.op

    private var blocks: [Block] { BarAndCube.blocks(split: split) }
    private var painted: Int { min(photographed ?? step, blocks.count) }

    var body: some View {
        let lens = OrbitLens(view, scale: 1.25, middle: CGPoint(x: 170, y: 118)), order = Painter.byCenter(blocks, lens)
        let wrong = Painter.mistakes(blocks, order: Array(order.prefix(painted)), lens)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Bar", "Barra"), selection: Binding(get: { split }, set: { split = $0; step = $0 ? 5 : 2 }), options: [
                (false, lang.t("whole bar", "barra inteira")), (true, lang.t("split in four", "dividida em quatro")),
            ])
            scene(wrong)
            chips(order, lens)
            FigureNote(note(order, wrong), color: wrong.isEmpty ? Theme.secondary : Theme.fail, reserving: allNotes, lines: .center).frame(maxWidth: 560)
            FigurePlayer(step: Binding(get: { painted }, set: { next in withAnimation(still ? nil : .smooth(duration: 0.5)) { step = next } }), count: blocks.count + 1, pace: .milliseconds(1100))
            OrbitControls(view: $view)
        }
    }

    private func name(_ i: Int) -> String {
        i == blocks.count - 1 ? lang.t("cube", "cubo") : split ? lang.t("piece \(i + 1)", "pedaço \(i + 1)") : lang.t("bar", "barra")
    }

    private func ink(_ i: Int) -> Color { i == blocks.count - 1 ? cubeInk : accent }

    private func scene(_ wrong: [Painter.Mistake]) -> some View {
        OrbitScene(340, 236, view: $view, scale: 1.25, middle: CGPoint(x: 170, y: 118), moving: [Double(painted)], label: lang.t(
            "The long bar and the small cube, \(painted) of \(blocks.count) parts painted. \(wrong.isEmpty ? "Nothing is covered by mistake." : "The bar covers part of the cube by mistake.")",
            "A barra comprida e o cubo pequeno, \(painted) de \(blocks.count) peças pintadas. \(wrong.isEmpty ? "Nada foi coberto por engano." : "A barra cobre parte do cubo por engano.")")) { pen, lens, moving in
            let order = Painter.byCenter(blocks, lens)
            for block in blocks { pen.line(spots(block.outline(lens)), Theme.tertiary, width: 1, dash: [3, 4], closed: true) }
            for (turn, i) in order.enumerated() {
                let entry = min(max(moving[0] - Double(turn), 0), 1)
                guard entry > 0 else { continue }
                // The piece settles into place: it comes from slightly above and gains paint.
                let lifted = Block(origin: FigureMath.add(blocks[i].origin, [0, 0, (1 - entry) * 26]), size: blocks[i].size)
                pen.block(lifted, lens, ink(i), opacity: entry)
            }
            let landed = Int(moving[0].rounded(.down))
            for mistake in Painter.mistakes(blocks, order: Array(order.prefix(landed)), lens) { pen.hatch(spots(mistake.patch), Theme.fail) }
        }
    }

    private func chips(_ order: [Int], _ lens: OrbitLens) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Array(order.enumerated()), id: \.element) { turn, i in
                    let done = turn < painted
                    VStack(spacing: 2) {
                        Text(lang.t("\(turn + 1)", "\(turn + 1)º")).foregroundStyle(Theme.secondary)
                        Text(name(i)).fontWeight(.semibold).foregroundStyle(ink(i))
                        Text(lang.number(BarAndCube.depth(blocks[i], lens), 0)).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                    }
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: 92 * scale.figureScale)
                    .background(ink(i).opacity(done ? 0.2 : 0.05), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(ink(i).opacity(done ? 0.7 : 0.25)))
                    .accessibilityElement(children: .combine)
                }
            }
            .animation(still ? nil : .smooth(duration: 0.35), value: order)
            HStack {
                Text(lang.t("farther, painted first", "mais longe, pintado primeiro"))
                Spacer(minLength: 12)
                Text(lang.t("nearer, painted last", "mais perto, pintado por último"))
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
            .frame(maxWidth: CGFloat(order.count) * 98 * scale.figureScale)
            .frame(minWidth: 0)
        }
    }

    private var allNotes: [String] { [text(false, []), text(true, []), text(false, [0]), text(true, [0])] }

    private func note(_ order: [Int], _ wrong: [Painter.Mistake]) -> String { text(painted == blocks.count, wrong.map(\.over)) }

    private func text(_ complete: Bool, _ over: [Int]) -> String {
        if !over.isEmpty {
            return lang.t("The cube stands in front of the bar and got covered. The red patch is where the cube should be showing.",
                          "O cubo está na frente da barra e foi coberto. A mancha vermelha é onde ele deveria aparecer.")
        }
        guard complete else { return lang.t("Each part goes on top of what is already painted, from the largest depth to the smallest.", "Cada peça entra por cima do que já foi pintado, da maior profundidade para a menor.") }
        return lang.t("In this view the order by center gets everything right.", "Nesta vista a ordem pelo centro acerta tudo.")
    }
}

// MARK: Three bars in a cycle

enum BarCycle {
    static let bars = [Block(origin: [-60, 14, -6], size: [120, 12, 12]), Block(origin: [-6, -60, 14], size: [12, 120, 12]), Block(origin: [14, -6, -60], size: [12, 12, 120])]
    /// The X bar cut at x = 10; the second part goes to the end of the list.
    static let cut = [Block(origin: [-60, 14, -6], size: [70, 12, 12]), bars[1], bars[2], Block(origin: [10, 14, -6], size: [50, 12, 12])]
    static let orders = [[0, 1, 2], [1, 2, 0], [2, 0, 1], [0, 2, 1], [1, 0, 2], [2, 1, 0]]

    /// The order in which one of the screen patches covered by two bars has to be redone: that of
    /// the one in front.
    static func owner(_ blocks: [Block], among group: [Int], _ lens: OrbitLens) -> Int? {
        group.first { i in group.allSatisfy { $0 == i || blocks[i].isInFront(of: blocks[$0], toEye: lens.toEye) } }
    }
}

private struct PainterCycleFigure: View {
    enum Mode { case order, cut, pixel }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var view = OrbitView.isometric
    @State private var mode = Mode.order
    @State private var order = BarCycle.orders[0]

    private var blocks: [Block] { mode == .cut ? BarCycle.cut : BarCycle.bars }

    var body: some View {
        let lens = OrbitLens(view, scale: 1.7, middle: .zero), used = sequence(lens), wrong = mode == .pixel ? [] : Painter.mistakes(blocks, order: used, lens)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Way out", "Saída"), selection: $mode, options: [
                (.order, lang.t("three whole bars", "três barras inteiras")), (.cut, lang.t("bar X cut in two", "barra X cortada")), (.pixel, lang.t("pixel by pixel", "pixel por pixel")),
            ])
            scene(wrong)
            ZStack {
                orders.opacity(mode == .order ? 1 : 0).allowsHitTesting(mode == .order).accessibilityHidden(mode != .order)
                if mode == .cut {
                    HStack(spacing: 8) {
                        ForEach(Array(used.enumerated()), id: \.element) { turn, i in
                            if turn > 0 { FigureArrow() }
                            Text(name(i)).fontWeight(.bold).foregroundStyle(ink(i))
                        }
                    }
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .accessibilityElement(children: .combine)
                }
            }
            FigureNote(note(wrong.count, solvable: Painter.safeOrder(blocks, lens) != nil), color: wrong.isEmpty ? Theme.secondary : Theme.fail, reserving: notes, lines: .center).frame(maxWidth: 560)
            OrbitControls(view: $view)
        }
    }

    /// With the bar cut the order is the one that makes no errors; if there isn't one, the center's.
    private func sequence(_ lens: OrbitLens) -> [Int] {
        mode == .cut ? Painter.safeOrder(blocks, lens) ?? Painter.byCenter(blocks, lens) : order
    }

    private func name(_ i: Int) -> String { mode == .cut ? ["X₁", "Y", "Z", "X₂"][i] : ["X", "Y", "Z"][i] }
    private func ink(_ i: Int) -> Color { [AxisPalette.x, AxisPalette.y, AxisPalette.z, AxisPalette.x][i] }

    private var orders: some View {
        TileGrid(minimum: 92) {
            ForEach(BarCycle.orders, id: \.self) { option in
                let chosen = option == order
                Button { order = option } label: {
                    HStack(spacing: 5) {
                        ForEach(Array(option.enumerated()), id: \.element) { turn, i in
                            if turn > 0 { Image(systemName: "chevron.right").font(Theme.scaled(10, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.tertiary) }
                            Text(["X", "Y", "Z"][i]).fontWeight(.bold).foregroundStyle(ink(i))
                        }
                    }
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(Theme.text.opacity(chosen ? 0.16 : 0.05), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(Theme.text.opacity(chosen ? 0.6 : 0.12)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.t("Paint ", "Pintar ") + option.map { ["X", "Y", "Z"][$0] }.joined(separator: ", "))
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .frame(maxWidth: 340 * scale.figureScale)
    }

    private func scene(_ wrong: [Painter.Mistake]) -> some View {
        OrbitScene(300, 266, view: $view, scale: 1.7, moving: [mode == .cut ? 9 : 0], label: lang.t(
            "Three bars, each one crossing over the next. Wrong crossings: \(wrong.count).",
            "Três barras, cada uma passando por cima da seguinte. Cruzamentos errados: \(wrong.count).")) { pen, lens, moving in
            let used = sequence(lens)
            for i in used { pen.block(apart(i, moving[0]), lens, ink(i)) }
            let wrong = Painter.mistakes(blocks, order: used, lens)
            if mode == .pixel {
                for mistake in wrong { pen.inside(spots(mistake.patch)).block(blocks[mistake.hidden], lens, ink(mistake.hidden)) }
                // Where all three overlap, the one in front of the other two wins.
                let all = FigureMath.overlap(FigureMath.overlap(blocks[0].outline(lens), blocks[1].outline(lens)), blocks[2].outline(lens))
                if all.count > 2, let top = BarCycle.owner(blocks, among: [0, 1, 2], lens) { pen.inside(spots(all)).block(blocks[top], lens, ink(top)) }
            } else {
                for mistake in wrong { pen.hatch(spots(mistake.patch), Theme.fail) }
            }
            for i in blocks.indices { tag(pen, lens, i, apart(i, moving[0])) }
        }
    }

    /// The two parts of the cut bar move slightly apart, only in the drawing, so the cut shows.
    private func apart(_ i: Int, _ gap: Double) -> Block {
        guard mode == .cut, i == 0 || i == 3 else { return blocks[i] }
        return Block(origin: FigureMath.add(blocks[i].origin, [i == 0 ? 0 : gap / 3, 0, 0]), size: blocks[i].size)
    }

    private func tag(_ pen: FigurePen, _ lens: OrbitLens, _ i: Int, _ block: Block) {
        let axis = [0, 1, 2, 0][i]
        var tip = block.center
        tip[axis] = i == 0 && mode == .cut ? block.origin[axis] : block.end[axis]
        let a = lens.point(block.center), b = lens.point(tip), length = hypot(b.x - a.x, b.y - a.y)
        guard length > 12 else { return }
        pen.text(name(i), CGPoint(x: b.x + (b.x - a.x) / length * 19, y: b.y + (b.y - a.y) / length * 19), ink(i), strong: true)
    }

    private var notes: [String] {
        [lang.t("**1 wrong crossing.** Try the other orders: from this side none of them gets all three right.",
                "**1 cruzamento errado.** Tente as outras ordens: deste lado nenhuma acerta os três."),
         lang.t("**2 wrong crossings.** This order is even worse.", "**2 cruzamentos errados.** Esta ordem é ainda pior."),
         lang.t("**No wrong crossing** from this side. Turn the scene: with another view the same order fails.",
                "**Nenhum cruzamento errado** deste lado. Gire a cena: de outra vista a mesma ordem falha."),
         lang.t("Cut at x = 10, the bar becomes two parts, and an order that works exists again.", "Cortada em x = 10, a barra vira duas peças, e volta a existir uma ordem que serve."),
         lang.t("Each pixel keeps whoever is nearest at that spot. There is no order to choose.", "Cada pixel fica com quem está mais perto naquele ponto. Não há ordem para escolher.")]
            + [1, 3].map(reachable)
    }

    /// From above or head-on one bar leaves the cycle, and then there is an order that works.
    private func reachable(_ wrong: Int) -> String {
        wrong == 1
            ? lang.t("**1 wrong crossing**, but from this side there is an order that gets all of them right. Try the others.",
                     "**1 cruzamento errado**, mas deste lado existe uma ordem que acerta todos. Tente as outras.")
            : lang.t("**\(wrong) wrong crossings**, but from this side there is an order that gets all of them right. Try the others.",
                     "**\(wrong) cruzamentos errados**, mas deste lado existe uma ordem que acerta todos. Tente as outras.")
    }

    private func note(_ wrong: Int, solvable: Bool) -> String {
        switch mode {
        case .order where wrong > 0 && solvable: reachable(wrong)
        case .order: notes[wrong == 0 ? 2 : wrong == 1 ? 0 : 1]
        case .cut: notes[3]
        case .pixel: notes[4]
        }
    }
}
