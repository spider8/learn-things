import LearnCore
import LearnUI
import SwiftUI

enum MarginFigures: String, FigureGroup {
    case marginCollapse = "margin-collapse"

    var body: some View {
        switch self {
        case .marginCollapse: MarginCollapseFigure()
        }
    }
}

/// The margins that meet on a 300 px page with blocks 18 px tall: where each one starts, how much
/// the gap measures, and where each block lands. The test compares the `y` values with the engine
/// over the whole range of the sliders.
struct MarginSketch {
    enum Scene: CaseIterable { case siblings, parent, empty }
    enum Wall: CaseIterable { case none, border, padding, text, flowRoot }

    var scene = Scene.siblings
    /// Collapsed, as the browser does it, or one after the other, as it would be without the rule.
    var collapsed = true
    var bottom = 20.0, top = 30.0
    var child = 30.0
    var wall = Wall.none
    /// The bottom margin of the empty block; the top one is 10.
    var hollow = 40.0

    /// A margin as a bar, in its own column. A negative one goes up.
    struct Bar: Identifiable, Equatable {
        let id: String
        let value: Double
        let y: Double
        let column: Int
        let wins: Bool
        /// The box's top margin, or the bottom one.
        var top = true
        var end: Double { y + value }
    }

    struct Block: Identifiable, Equatable {
        let id: String
        let y: Double
        let height: Double
        /// How far the box is inset on both sides: the inner one fits inside the outer one.
        let depth: Int
    }

    struct Result {
        let bars: [Bar]
        let blocks: [Block]
        /// The margins that met, for the arithmetic.
        let joined: [Double]
        var gap: Double { MarginSketch.collapse(joined) }
        /// Where the wall is, if there is one.
        var wallY: Double?
    }

    static let block = 18.0
    static let body = 8.0

    /// The largest positive plus the most negative.
    static func collapse(_ margins: [Double]) -> Double { (margins + [0]).max()! + (margins + [0]).min()! }

    var result: Result {
        switch scene {
        case .siblings: between([("margin-bottom", bottom), ("margin-top", top)], hollow: false)
        case .empty: between([("margin-bottom", 20), ("margin-top ", 10), ("margin-bottom ", hollow), ("margin-top", 30)], hollow: true)
        case .parent: inside
        }
    }

    /// The bars starting at `start`: side by side if they collapse, in a staircase if they add up.
    private func stack(_ margins: [(String, Double)], from start: Double, column: Int = 0) -> (bars: [Bar], end: Double) {
        let values = margins.map(\.1)
        let gap = collapsed ? Self.collapse(values) : values.reduce(0, +)
        let high = values.max() ?? 0, low = values.min() ?? 0
        var y = start
        let bars = margins.enumerated().map { index, margin in
            // A negative one pulls from where the largest positive ended.
            let from = collapsed ? (margin.1 < 0 ? start + max(high, 0) : start) : y
            y += margin.1
            let wins = collapsed && margin.1 != 0 && (margin.1 == high || margin.1 == low && low < 0)
            return Bar(id: margin.0, value: margin.1, y: from, column: column + index, wins: wins, top: !margin.0.hasPrefix("margin-bottom"))
        }
        return (bars, start + gap)
    }

    private func between(_ margins: [(String, Double)], hollow: Bool) -> Result {
        let first = Block(id: "1", y: Self.body, height: Self.block, depth: 1)
        let (bars, end) = stack(margins, from: Self.body + Self.block)
        var blocks = [first, Block(id: "2", y: end, height: Self.block, depth: 1)]
        if hollow {
            // The empty block sits where the margin collapsed before it ends.
            let joined = margins.prefix(2).map(\.1)
            let y = Self.body + Self.block + (collapsed ? Self.collapse(joined) : joined.reduce(0, +))
            blocks.insert(Block(id: "0", y: y, height: 0, depth: 1), at: 1)
        }
        return Result(bars: bars, blocks: blocks, joined: margins.map(\.1))
    }

    /// `body` with a margin of 8, `section` with no margin, and the child inside it.
    private var inside: Result {
        let outer = [("body", Self.body), ("section", 0.0)]
        guard wall != .none else {
            let (bars, end) = stack(outer + [("div", child)], from: 0)
            let top = collapsed ? end : Self.body
            return Result(bars: bars, blocks: [
                Block(id: "body", y: top, height: end - top + Self.block, depth: 0), Block(id: "section", y: top, height: end - top + Self.block, depth: 1),
                Block(id: "div", y: end, height: Self.block, depth: 2),
            ], joined: outer.map(\.1) + [child])
        }
        let (bars, section) = stack(outer, from: 0)
        let edge = switch wall {
        case .none, .flowRoot: 0.0
        case .border, .padding: 1.0
        case .text: Self.block
        }
        let y = section + edge + child
        let alone = Bar(id: "div", value: child, y: section + edge, column: 2, wins: child > 0)
        var blocks = [
            Block(id: "body", y: section, height: y + Self.block - section, depth: 0), Block(id: "section", y: section, height: y + Self.block - section, depth: 1),
            Block(id: "div", y: y, height: Self.block, depth: 2),
        ]
        if wall == .text { blocks.append(Block(id: "text", y: section, height: Self.block, depth: 2)) }
        return Result(bars: bars + [alone], blocks: blocks, joined: outer.map(\.1), wallY: section)
    }

    /// The middle of each block's name, in page px, so that a name doesn't land on the other one or
    /// on the empty block's line. `room` is the height of a name.
    func nameCenters(room: Double) -> [String: Double] {
        let blocks = result.blocks
        guard scene != .parent, let first = blocks.first(where: { $0.id == "1" }), let second = blocks.first(where: { $0.id == "2" }) else { return [:] }
        var centers = ["1": first.y + Self.block / 2, "2": second.y + Self.block / 2]
        guard let line = blocks.first(where: { $0.id == "0" })?.y else {
            // Going up, the second one passes the first: the two names move away from the middle.
            let middle = (centers["1"]! + centers["2"]!) / 2, half = max(abs(centers["1"]! - centers["2"]!), room) / 2
            centers["1"] = middle + (second.y > first.y ? -half : half)
            centers["2"] = middle + (second.y > first.y ? half : -half)
            return centers
        }
        let end = second.y + Self.block
        if second.y < line, line < end {
            centers["2"] = line - second.y > end - line ? (second.y + line) / 2 : (line + end) / 2
        }
        // The line's name sits right above it, and leaves the second block when the block rises to there.
        let above = line - 0.5 - room / 2
        centers["0"] = second.y >= line ? above : second.y >= first.y + Self.block + room ? second.y - 0.5 - room / 2 : max(line, end) + 0.5 + room / 2
        return centers
    }

    /// Only the part of the page that the slider changes, for the test.
    var markup: String {
        let box = "height: 18px"
        switch scene {
        case .siblings: return "<div style=\"\(box); margin-bottom: \(Int(bottom))px\"></div><div style=\"\(box); margin-top: \(Int(top))px\"></div>"
        case .empty: return "<div style=\"\(box); margin-bottom: 20px\"></div><div style=\"margin-top: 10px; margin-bottom: \(Int(hollow))px\"></div><div style=\"\(box); margin-top: 30px\"></div>"
        case .parent:
            let style = switch wall {
            case .border: " style=\"border-top: 1px solid\""
            case .padding: " style=\"padding-top: 1px\""
            case .flowRoot: " style=\"display: flow-root\""
            case .none, .text: ""
            }
            return "<section\(style)>\(wall == .text ? "x" : "")<div style=\"\(box); margin-top: \(Int(child))px\"></div></section>"
        }
    }
}

private struct MarginCollapseFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var sketch = MarginSketch()

    var body: some View {
        let result = sketch.result
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Situation", "Situação"), selection: $sketch.scene, options: [
                    (.siblings, lang.t("siblings", "irmãos")), (.parent, lang.t("parent and child", "pai e filho")), (.empty, lang.t("empty block", "bloco vazio")),
                ])
                FigurePicker(label: lang.t("Rule", "Regra"), selection: $sketch.collapsed, options: [
                    (false, lang.t("if they added up", "se somassem")), (true, lang.t("collapsed", "colapsadas")),
                ])
            }
            ZStack { knobs }.frame(minHeight: 52)
            FigureWidth { width in
                MarginScene(sketch: sketch, result: result, width: min(width, 560))
            }
            .animation(still ? nil : .smooth(duration: 0.5), value: sketch.collapsed)
            .animation(still ? nil : .smooth(duration: 0.5), value: sketch.wall)
            sum(result)
            FigureNote(note(sketch), reserving: allNotes, lines: .center).frame(maxWidth: 560)
        }
    }

    @ViewBuilder private var knobs: some View {
        switch sketch.scene {
        case .siblings:
            TileGrid(minimum: 300) {
                PageKnob(label: "margin-bottom", value: $sketch.bottom, range: -30...40, text: "\(lang.pixels(sketch.bottom))px", tint: BoxInk.margin)
                PageKnob(label: "margin-top", value: $sketch.top, range: -30...40, text: "\(lang.pixels(sketch.top))px", tint: BoxInk.margin)
            }
        case .parent:
            VStack(spacing: 10) {
                FigurePicker(label: lang.t("What separates them", "O que os separa"), selection: $sketch.wall, options: [
                    (.none, lang.t("nothing", "nada")), (.border, "border-top: 1px"), (.padding, "padding-top: 1px"),
                    (.text, lang.t("text", "texto")), (.flowRoot, "flow-root"),
                ])
                PageKnob(label: "margin-top", value: $sketch.child, range: 0...40, text: "\(Int(sketch.child))px", tint: BoxInk.margin)
            }
        case .empty:
            PageKnob(label: "margin-bottom", value: $sketch.hollow, range: -30...50, text: "\(lang.pixels(sketch.hollow))px", tint: BoxInk.margin)
        }
    }

    private func sum(_ result: MarginSketch.Result) -> some View {
        let margins = result.joined
        let up = margins.filter { $0 > 0 }, down = margins.filter { $0 < 0 }
        let list = { (values: [Double]) in values.isEmpty ? "0" : values.map { lang.pixels($0) }.joined(separator: ", ") }
        var terms: [(text: String, color: Color?)] = sketch.collapsed
            ? [("max(", nil), (list(up), BoxInk.margin), (")", nil), (" + min(", nil), (list(down), Theme.fail), (") = ", nil), (lang.pixels(result.gap), Theme.text)]
            : [(margins.map { lang.pixels($0) }.joined(separator: " + "), BoxInk.margin), (" = ", nil), (lang.pixels(margins.reduce(0, +)), Theme.text)]
        if sketch.scene == .parent, sketch.wall != .none {
            terms += [(lang.t("  and, alone, ", "  e, sozinha, "), nil), (lang.pixels(sketch.child), BoxInk.margin)]
        }
        return PageSum(terms: terms)
    }

    private var allNotes: [String] {
        MarginSketch.Scene.allCases.flatMap { scene in
            [true, false].flatMap { collapsed in
                MarginSketch.Wall.allCases.map { note(MarginSketch(scene: scene, collapsed: collapsed, wall: $0)) }
            }
        } + [note(MarginSketch(bottom: 20, top: -10)), note(MarginSketch(bottom: -20, top: -10)), note(MarginSketch(bottom: 0, top: -10)),
             note(MarginSketch(scene: .parent, child: 0))]
    }

    private func note(_ sketch: MarginSketch) -> String { sketch.note(lang) }
}

extension MarginSketch {
    func note(_ lang: AppLanguage) -> String {
        guard collapsed else {
            return lang.t("One after the other, each margin gets a stretch of its own. No browser does this between blocks.",
                          "Uma depois da outra, cada margem ganha um trecho só dela. Nenhum navegador faz isso entre blocos.")
        }
        switch scene {
        case .siblings:
            if bottom < 0, top < 0 {
                return lang.t("Two negative margins: only the most negative one counts, and the second block climbs over the first.",
                              "Duas negativas: só a mais negativa conta, e o segundo bloco sobe por cima do primeiro.")
            }
            if bottom == 0, top == 0 {
                return lang.t("Neither block has a margin: they touch.", "Nenhum dos blocos tem margem: eles se encostam.")
            }
            if bottom == top {
                return lang.t("Side by side from the same edge: the two are equal, and the gap is the size of one.", "Lado a lado a partir da mesma borda: as duas são iguais, e o vão tem o tamanho de uma.")
            }
            if max(bottom, top) == 0, min(bottom, top) < 0 {
                return lang.t("Alone, the negative one pulls the second block over the first.", "Sozinha, a negativa puxa o segundo bloco para cima do primeiro.")
            }
            return min(bottom, top) < 0
                ? lang.t("The negative one pulls back from where the positive one ends.", "A negativa puxa de volta a partir de onde a positiva termina.")
                : lang.t("Side by side from the same edge: the taller one sets the gap.", "Lado a lado a partir da mesma borda: a mais alta dá o tamanho do vão.")
        case .empty:
            return lang.t("The empty block has no height, so its two margins touch, and all four become one.",
                          "O bloco vazio não tem altura: as duas margens dele se encostam, e as quatro viram uma só.")
        case .parent where child == 0:
            return lang.t("The child has no margin: nothing leaves the `section`, and only the 8 px of the `body` are left.",
                          "O filho está sem margem: nada sai da `section`, e só restam os 8 px do `body`.")
        case .parent:
            return switch wall {
            case .none: lang.t("Nothing stands between the two: the child's margin leaves the `section` and pushes the whole page down.",
                               "Nada separa os dois: a margem do filho sai da `section` e empurra a página inteira para baixo.")
            case .border, .padding: lang.t("One pixel is a wall. The `section` goes back up, and the margin stays inside it.",
                                           "Um pixel já é uma parede. A `section` volta para cima, e a margem fica dentro dela.")
            case .text: lang.t("A line of text comes first, and the child's margin starts below it.", "Uma linha de texto vem antes, e a margem do filho começa embaixo dela.")
            case .flowRoot: lang.t("`display: flow-root` opens a new context: margins do not cross it, and no pixel is spent.",
                                   "`display: flow-root` abre um contexto novo: as margens não o atravessam, e nenhum pixel é gasto.")
            }
        }
    }
}

/// The page, with each margin in a column. The vertical scale is larger than the screen's, so that
/// 1 px shows.
private struct MarginScene: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: MarginSketch
    let result: MarginSketch.Result
    let width: CGFloat

    private static let zoom: CGFloat = 2
    /// The end of the tallest page the sliders give in each situation.
    private var floor: Double {
        switch sketch.scene {
        case .siblings: 26 + 80 + 18 + 4
        case .parent: 8 + 18 + 40 + 18 + 4
        case .empty: 26 + 110 + 18 + 4
        }
    }

    var body: some View {
        let s = scale.figureScale
        let head = 32 * s, ruler = 48 * s, page = width - ruler - 4
        let tall = CGFloat(floor) * Self.zoom
        let names = sketch.nameCenters(room: Double(15 * s / Self.zoom)), marks = marks(apart: 14 * s)
        VStack(spacing: 0) {
            PageBoard(width, head) {
                ForEach(result.bars) { bar in
                    VStack(spacing: 0) {
                        PageLabel(owner(bar), color: BoxInk.margin, size: 10.5, strong: true)
                        PageLabel(bar.top ? lang.t("top", "em cima") : lang.t("bottom", "embaixo"), size: 10.5)
                    }
                    .pinned(column(bar, ruler: ruler, page: page).midX, head - 3, .bottom)
                }
            }
            // A negative margin goes above the top of the page: the column titles get out of the way.
            PageBoard(width, tall + 6) {
                RoundedRectangle(cornerRadius: Theme.rowRadius).fill(Theme.fill)
                    .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).stroke(Theme.hairline))
                    .pinned(CGRect(x: ruler, y: 0, width: page, height: tall + 6))
                if let ghost {
                    let place = rect(ghost, ruler: ruler, page: page)
                    RoundedRectangle(cornerRadius: 3).stroke(Theme.tertiary.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).pinned(place)
                    PageLabel(lang.t("if they added up: y \(lang.pixels(ghost.y))", "se somassem: y \(lang.pixels(ghost.y))"))
                        .pinned(place.minX + 7, place.maxY - 3, .bottomLeading)
                }
                ForEach(result.blocks) { block in
                    let place = rect(block, ruler: ruler, page: page)
                    shape(block).pinned(place)
                    if block.height == 0, let center = names[block.id] {
                        // The name can end up far from the line: a stroke connects the two.
                        Path { $0.move(to: CGPoint(x: place.minX + 2, y: place.midY)); $0.addLine(to: CGPoint(x: place.minX + 2, y: CGFloat(center) * Self.zoom)) }
                            .stroke(EngineInk.layout, lineWidth: 1.2)
                    }
                    if shows(block) {
                        PageLabel("y \(lang.pixels(block.y))", size: 11, strong: true, mono: true).pinned(ruler - 5, marks[block.id] ?? place.minY, .trailing)
                    }
                }
                ForEach(result.blocks) { block in
                    PageLabel(name(block), color: Theme.text, size: 11.5, strong: true, mono: sketch.scene == .parent)
                        .pinned(rect(block, ruler: ruler, page: page).minX + 7, names[block.id].map { CGFloat($0) * Self.zoom } ?? labelY(block), .leading)
                }
                if let wall = result.wallY, sketch.wall != .text {
                    Rectangle().fill(sketch.wall == .flowRoot ? EngineInk.layout : BoxInk.border)
                        .pinned(CGRect(x: ruler + 14, y: CGFloat(wall) * Self.zoom - (sketch.wall == .flowRoot ? 1 : 0), width: page - 28, height: Self.zoom))
                }
                ForEach(result.bars) { bar in
                    let place = column(bar, ruler: ruler, page: page)
                    stripe(bar).pinned(place)
                    if bar.value != 0 { value(bar).pinned(place.midX, place.midY, .center) }
                }
            }
            .padding(.top, max(8, -CGFloat(highest) * Self.zoom + 2))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(result.blocks.filter { !name($0).isEmpty }.map { "\(name($0)): y \(lang.pixels($0.y))" }.joined(separator: ", "))
    }

    /// Where the last block would be if the margins added up, when that isn't on top of the block itself.
    private var ghost: MarginSketch.Block? {
        guard sketch.collapsed, let block = MarginSketch(scene: sketch.scene, collapsed: false, bottom: sketch.bottom, top: sketch.top, child: sketch.child, wall: sketch.wall, hollow: sketch.hollow)
            .result.blocks.last(where: { $0.id == "2" || $0.id == "div" }), let now = result.blocks.last(where: { $0.id == block.id }), block.y >= now.y + now.height else { return nil }
        return block
    }

    private func rect(_ block: MarginSketch.Block, ruler: CGFloat, page: CGFloat) -> CGRect {
        let inset = CGFloat(block.depth) * 9 + 5
        return CGRect(x: ruler + inset, y: CGFloat(block.y) * Self.zoom, width: page - 2 * inset, height: max(CGFloat(block.height) * Self.zoom, 2))
    }

    /// Each margin in its column, to the right of the block names: one that passes over a block
    /// shows through.
    private func column(_ bar: MarginSketch.Bar, ruler: CGFloat, page: CGFloat) -> CGRect {
        let step = min(page * 0.63 / CGFloat(result.bars.count), 92 * scale.figureScale)
        let wide = min(step - 8, 64 * scale.figureScale)
        let start = ruler + page - 20 - step * CGFloat(result.bars.count)
        return CGRect(x: start + step * CGFloat(bar.column) + (step - wide) / 2, y: CGFloat(min(bar.y, bar.end)) * Self.zoom,
                      width: wide, height: abs(CGFloat(bar.value)) * Self.zoom)
    }

    /// The highest point the sliders reach in this scene. It is fixed, so the drawing doesn't move
    /// down while dragging.
    private var highest: Double {
        var worst = sketch
        (worst.bottom, worst.top, worst.hollow) = (-30, -30, -30)
        let result = worst.result
        return (result.bars.map { min($0.y, $0.end) } + result.blocks.map(\.y)).min() ?? 0
    }

    /// Where each `y` sits in the left column. Two that are nearly together move apart, and two
    /// equal ones become one.
    private func marks(apart: CGFloat) -> [String: CGFloat] {
        let shown = result.blocks.filter(shows).sorted { $0.y < $1.y }
        var marks = Dictionary(uniqueKeysWithValues: shown.map { ($0.id, CGFloat($0.y) * Self.zoom) })
        for (upper, lower) in zip(shown, shown.dropFirst()) where upper.y != lower.y {
            let gap = CGFloat(lower.y - upper.y) * Self.zoom
            guard gap < apart else { continue }
            marks[upper.id]! -= (apart - gap) / 2
            marks[lower.id]! += (apart - gap) / 2
        }
        return marks
    }

    private func labelY(_ block: MarginSketch.Block) -> CGFloat {
        let y = CGFloat(block.y) * Self.zoom
        return sketch.scene == .parent && block.depth < 2 ? y + 13 : y + CGFloat(block.height) * Self.zoom / 2
    }

    private var childY: Double? { result.blocks.first { $0.id == "div" }?.y }

    /// With all the boxes at the same `y`, one label is enough.
    private func shows(_ block: MarginSketch.Block) -> Bool {
        sketch.scene != .parent || block.id == "div" || block.id == "section" && block.y != childY
    }

    private func name(_ block: MarginSketch.Block) -> String {
        switch block.id {
        case "1": lang.t("first block", "primeiro bloco")
        case "2": lang.t("second block", "segundo bloco")
        case "0": lang.t("empty block", "bloco vazio")
        case "text": lang.t("text", "texto")
        case "body": ""
        case "section": block.y == childY || sketch.wall == .text ? "" : "section"
        default: block.y == childY && result.blocks.first(where: { $0.id == "section" })?.y == childY ? "body, section, div" : "div"
        }
    }

    private func owner(_ bar: MarginSketch.Bar) -> String {
        guard sketch.scene != .parent else { return bar.id }
        return switch (sketch.scene, bar.column) {
        case (_, 0): lang.t("first", "primeiro")
        case (.siblings, _), (_, 3): lang.t("second", "segundo")
        default: lang.t("empty", "vazio")
        }
    }

    private func shape(_ block: MarginSketch.Block) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3)
        let ink = block.depth == 0 ? Theme.tertiary : EngineInk.layout
        return shape.fill(ink.opacity(block.depth == 0 ? 0.05 : block.height == 0 ? 0.9 : sketch.scene == .parent && block.depth == 1 ? 0.12 : 0.26))
            .overlay(shape.stroke(ink.opacity(0.85), style: StrokeStyle(lineWidth: 1.2, dash: block.depth == 0 ? [4, 3] : [])))
    }

    private func ink(_ bar: MarginSketch.Bar) -> Color { bar.value < 0 ? Theme.fail : BoxInk.margin }

    private func stripe(_ bar: MarginSketch.Bar) -> some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        return PageHatch(gap: bar.value < 0 ? 4 : 7).stroke(ink(bar).opacity(bar.wins ? 0.8 : 0.5), lineWidth: 1)
            .background(ink(bar).opacity(bar.wins ? 0.32 : 0.12), in: shape)
            .overlay(shape.stroke(ink(bar), style: StrokeStyle(lineWidth: bar.wins ? 2 : 1, dash: bar.wins ? [] : [3, 3])))
    }

    private func value(_ bar: MarginSketch.Bar) -> some View {
        HStack(spacing: 3) {
            if bar.value < 0 { Image(systemName: "arrow.up").font(.system(size: 10, weight: .bold)).foregroundStyle(ink(bar)) }
            PageLabel(lang.pixels(bar.value), color: ink(bar), size: 12, strong: true)
        }
        .padding(.horizontal, 5)
        .background(Theme.panel.opacity(0.9), in: Capsule())
    }
}
