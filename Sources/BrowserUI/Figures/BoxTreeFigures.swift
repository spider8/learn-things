import LearnCore
import LearnUI
import SwiftUI

enum BoxTreeFigures: String, FigureGroup {
    case domToBoxes = "dom-to-boxes"

    var body: some View {
        switch self {
        case .domToBoxes: DomToBoxesFigure()
        }
    }
}

/// From the page tree to the box tree, one pass at a time. The test compares the last step with
/// `buildBoxes`, except in the example of the block inside an inline element, which the course
/// engine does not handle: there what counts is what this Mac's WebKit did (`getClientRects` of the
/// `<a>`: a line, the block, another line).
struct BoxTreeSketch {
    enum Example: CaseIterable { case mixed, spaces, split }
    enum Kind { case block, inline, anonymous, text }

    /// A node of either tree, already on the row where it is drawn.
    struct Row: Identifiable, Equatable {
        let id: String
        let label: String
        let kind: Kind
        let depth: Int
        let line: Int
        /// The parent's row, for the stem.
        let parent: Int?
        /// The DOM node the box came from.
        let source: String?
        var hidden = false
    }

    struct Stage {
        enum Name { case boxes, split, anonymous, spaces }
        let name: Name
        let boxes: [Row]
    }

    final class Node {
        let id: String
        let kind: Kind
        var label: String
        var text: String?
        var source: String?
        var hidden = false
        var children: [Node]

        init(_ id: String, _ kind: Kind, _ label: String, text: String? = nil, source: String? = nil, _ children: [Node] = []) {
            self.id = id
            self.kind = kind
            self.label = label
            self.text = text
            self.source = source
            self.children = children
        }
    }

    let dom: [Row]
    let stages: [Stage]
    let html: String

    init(_ example: Example, _ lang: AppLanguage) {
        var count = 0
        func element(_ tag: String, _ children: [Node], kind: Kind = .block, hidden: Bool = false) -> Node {
            let node = Node("n\(count)", kind, tag, children)
            count += 1
            node.hidden = hidden
            return node
        }
        func text(_ value: String) -> Node {
            defer { count += 1 }
            return Node("n\(count)", .text, "\"\(visibleText(value))\"", text: value)
        }
        let page: Node
        switch example {
        case .mixed:
            page = element("div", [text(lang.t("text", "texto")), element("p", [text(lang.t("paragraph", "parágrafo"))]), text(lang.t("more", "mais"))])
        case .spaces:
            page = element("section", [
                text("\n  "), element("h2", [text(lang.t("Hi", "Oi"))]), text("\n  " + lang.t("One", "Um") + " "), element("b", [text(lang.t("two", "dois"))], kind: .inline),
                text("\n  "), element("p", [text(lang.t("Three", "Três"))]), text("\n  "), element("p", [text(lang.t("Four", "Quatro"))], hidden: true), text("\n"),
            ])
        case .split:
            page = element("div", [element("a", [text(lang.t("see ", "veja ")), element("div", [text(lang.t("card", "cartão"))]), text(lang.t(" here", " aqui"))], kind: .inline)])
        }
        html = Self.markup(page)
        dom = Self.rows(page)

        func copy(_ node: Node) -> Node? {
            if node.hidden { return nil }
            let text = node.text.map { $0.replacing(/[ \t\n]+/, with: " ") }
            return Node(node.id, node.kind, text.map { "\"\(visibleText($0))\"" } ?? node.label, text: text, source: node.id, node.children.compactMap(copy))
        }
        let root = copy(page)!
        var stages = [Stage(name: .boxes, boxes: Self.rows(root))]
        if example == .split {
            Self.split(root)
            stages.append(Stage(name: .split, boxes: Self.rows(root)))
        }
        Self.wrap(root)
        stages.append(Stage(name: .anonymous, boxes: Self.rows(root)))
        Self.trim(root)
        // With no space to remove, the pass changes nothing, and the step does not show up.
        if Self.rows(root) != stages.last?.boxes { stages.append(Stage(name: .spaces, boxes: Self.rows(root))) }
        self.stages = stages
    }

    /// An inline box with a block inside splits around it, and the block moves up to the parent.
    private static func split(_ box: Node) {
        box.children = box.children.flatMap { child -> [Node] in
            guard child.kind == .inline, let cut = child.children.firstIndex(where: { $0.kind == .block }) else { return [child] }
            return [
                Node(child.id, .inline, child.label, source: child.source, Array(child.children[..<cut])), child.children[cut],
                Node(child.id + "+", .inline, child.label, source: child.source, Array(child.children[(cut + 1)...])),
            ]
        }
    }

    /// In a block with a block child, each run of other boxes goes into an anonymous block.
    private static func wrap(_ box: Node) {
        box.children.forEach(wrap)
        guard box.kind == .block, box.children.contains(where: { $0.kind == .block }) else { return }
        var out: [Node] = [], run: [Node] = []
        func flush() {
            // The run of only spaces stays loose: it disappears in the next pass.
            if run.contains(where: hasContent) { out.append(Node("anon-" + run[0].id, .anonymous, "", run)) } else { out += run }
            run = []
        }
        for child in box.children {
            if child.kind == .block {
                flush()
                out.append(child)
            } else { run.append(child) }
        }
        flush()
        box.children = out
    }

    private static func hasContent(_ box: Node) -> Bool { box.text?.contains { $0 != " " } ?? box.children.contains(where: hasContent) }

    /// The spaces at the ends of each text block disappear, and with them the boxes that end up empty.
    private static func trim(_ box: Node) {
        box.children.forEach(trim)
        guard box.kind == .block || box.kind == .anonymous else { return }
        if box.children.contains(where: { $0.kind == .block || $0.kind == .anonymous }) {
            box.children.removeAll { $0.kind == .text }
            return
        }
        var texts: [Node] = []
        func collect(_ node: Node) { if node.text != nil { texts.append(node) } else { node.children.forEach(collect) } }
        box.children.forEach(collect)
        if let first = texts.first, first.text!.hasPrefix(" ") { first.text!.removeFirst() }
        if let last = texts.last, last.text!.hasSuffix(" ") { last.text!.removeLast() }
        texts.forEach { $0.label = "\"\(visibleText($0.text!))\"" }
        prune(box)
    }

    private static func prune(_ box: Node) {
        box.children.removeAll { $0.text == "" }
        box.children.forEach(prune)
    }

    private static func rows(_ root: Node) -> [Row] {
        var out: [Row] = []
        func walk(_ node: Node, _ depth: Int, _ parent: Int?, hidden: Bool) {
            let line = out.count
            let hidden = hidden || node.hidden
            out.append(Row(id: node.id, label: node.label, kind: node.kind, depth: depth, line: line, parent: parent, source: node.source, hidden: hidden))
            node.children.forEach { walk($0, depth + 1, line, hidden: hidden) }
        }
        walk(root, 0, nil, hidden: false)
        return out
    }

    private static func markup(_ node: Node) -> String {
        if let text = node.text { return text }
        return "<\(node.label)\(node.hidden ? " style=\"display: none\"" : "")>\(node.children.map(markup).joined())</\(node.label)>"
    }

    /// A step's tree in the format of `shownBoxes`, from the piece tests.
    static func shown(_ rows: [Row]) -> [String] {
        rows.map { row in
            let name = switch row.kind {
            case .text: "text " + row.label.replacingOccurrences(of: "·", with: " ")
            case .anonymous: "anonymous"
            case .block: "block " + row.label
            case .inline: "inline " + row.label
            }
            return String(repeating: "  ", count: row.depth) + name
        }
    }
}

private struct DomToBoxesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = BoxTreeSketch.Example.mixed

    var body: some View {
        let sketch = BoxTreeSketch(example, lang)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Page", "Página"), selection: $example, options: [
                (.mixed, lang.t("text beside a block", "texto ao lado de um bloco")), (.spaces, lang.t("spaces and display: none", "espaços e display: none")),
                (.split, lang.t("block inside an <a>", "bloco dentro de um <a>")),
            ])
            FigureSteps(notes: sketch.stages.map { note($0.name) }, pace: .milliseconds(2400)) { step in
                FigureWidth { width in TwoTrees(sketch: sketch, step: step, width: min(width, 640)) }
            }
            .id(example)
        }
    }

    private func note(_ stage: BoxTreeSketch.Stage.Name) -> String {
        switch stage {
        case .boxes where example == .spaces: lang.t("One box per node, and a run of spaces becomes one: `·` is a space, `↵` a line break. The `p` with `display: none` gets no box.",
                                                     "Uma caixa por nó, e uma sequência de espaços vira um só: `·` é um espaço, `↵` uma quebra de linha. O `p` com `display: none` não ganha caixa.")
        case .boxes where example == .split: lang.t("One box per node, and the `div` is now inside an inline box, where no block can be. `·` is a space.",
                                                    "Uma caixa por nó, e o `div` fica dentro de uma caixa em linha, onde nenhum bloco pode estar. `·` é um espaço.")
        case .boxes: lang.t("One box per node. Here a block and inline content are side by side, and that cannot stay.",
                            "Uma caixa por nó. Aqui um bloco e conteúdo em linha estão lado a lado, e isso não pode ficar.")
        case .split: lang.t("What a browser does and the course does not: the `a` is cut in two, and the block goes up between the halves.",
                            "O que um navegador faz e o curso não: o `a` é partido em dois, e o bloco sobe para o meio das metades.")
        case .anonymous: lang.t("Each run of inline content goes into an **anonymous block**, a box with no node.",
                                "Cada sequência de conteúdo em linha vai para um **bloco anônimo**, uma caixa sem nó.")
        case .spaces: lang.t("The spaces at the ends of each block of text go away, and with them the boxes left empty.",
                             "Somem os espaços das pontas de cada bloco de texto e, com eles, as caixas que ficam vazias.")
        }
    }
}

/// The two trees side by side, linked node by node. Hovering a node highlights the pair.
private struct TwoTrees: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var lit: String?
    let sketch: BoxTreeSketch
    let step: Int
    let width: CGFloat

    var body: some View {
        let s = scale.figureScale
        let line = 27 * s, indent = min(18 * s, width * 0.045), head = 24 * s
        let gutter = width * 0.13, left = width * 0.4, right = left + gutter
        let boxes = sketch.stages[step].boxes
        let most = max(sketch.dom.count, sketch.stages.map(\.boxes.count).max() ?? 0)
        let place = Dictionary(uniqueKeysWithValues: sketch.dom.map { ($0.id, $0.line) })
        let found = Set(boxes.compactMap(\.source))
        PageBoard(width, head + CGFloat(most) * line) {
            FigureTitle(lang.t("DOM", "DOM"), color: EngineInk.html).fixedSize().pinned(0, 0)
            FigureTitle(lang.t("boxes", "caixas"), color: EngineInk.layout).fixedSize().pinned(right, 0)
            ForEach(sketch.dom) { row in
                rail(row, x: 0, head: head, line: line, indent: indent)
                let gone = !found.contains(row.id)
                HStack(spacing: 5) {
                    chip(row, dim: gone)
                    if gone {
                        PageLabel(lang.t("no box", "sem caixa"), color: Theme.tertiary, size: 10.5)
                    } else {
                        Rectangle().fill(ink(row.kind).opacity(0.35)).frame(height: 1)
                    }
                }
                .frame(width: left - CGFloat(row.depth) * indent, alignment: .leading)
                .contentShape(Rectangle())
                .onHover { lit = $0 ? row.id : nil }
                .onTapGesture { lit = lit == row.id ? nil : row.id }
                .pinned(CGFloat(row.depth) * indent, y(row.line, head, line), .leading)
            }
            ForEach(boxes) { row in
                rail(row, x: right, head: head, line: line, indent: indent)
                if let source = row.source, let from = place[source] {
                    TreeLink(from: y(from, head, line), to: y(row.line, head, line), reach: gutter + CGFloat(row.depth) * indent - 3)
                        .stroke(ink(row.kind).opacity(lit == nil ? 0.55 : lit == source ? 1 : 0.12), style: StrokeStyle(lineWidth: lit == source ? 2.4 : 1.4, lineCap: .round))
                        .pinned(CGRect(x: left, y: 0, width: gutter, height: head + CGFloat(most) * line))
                        .allowsHitTesting(false)
                }
                chip(row, dim: false)
                    .contentShape(Rectangle())
                    .onHover { lit = $0 ? row.source ?? row.id : nil }
                    .transition(.opacity)
                    .pinned(right + CGFloat(row.depth) * indent, y(row.line, head, line), .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Box tree: ", "Árvore de caixas: ") + BoxTreeSketch.shown(boxes).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: ", "))
    }

    private func y(_ row: Int, _ head: CGFloat, _ line: CGFloat) -> CGFloat { head + (CGFloat(row) + 0.5) * line }

    private func ink(_ kind: BoxTreeSketch.Kind) -> Color {
        switch kind {
        case .block: EngineInk.layout
        case .inline: EngineInk.css
        case .anonymous: EngineInk.paint
        case .text: TokenPalette.string
        }
    }

    private func chip(_ row: BoxTreeSketch.Row, dim: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = ink(row.kind)
        let on = lit == nil || lit == row.id || lit == row.source
        return PageLabel(row.kind == .anonymous ? lang.t("anonymous", "anônimo") : row.label, color: dim ? Theme.tertiary : Theme.text, size: 12, strong: true, mono: row.kind != .anonymous)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(dim ? 0.03 : 0.16), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(dim ? 0.3 : 0.65), style: StrokeStyle(lineWidth: 1, dash: row.kind == .anonymous || dim ? [4, 3] : [])))
            .opacity(on ? 1 : 0.4)
    }

    /// From the parent to the node: down, then in.
    @ViewBuilder private func rail(_ row: BoxTreeSketch.Row, x: CGFloat, head: CGFloat, line: CGFloat, indent: CGFloat) -> some View {
        if let parent = row.parent {
            let top = y(parent, head, line) + line * 0.4, bottom = y(row.line, head, line)
            TreeElbowDown().stroke(Theme.tertiary.opacity(0.7), lineWidth: 1.2)
                .pinned(CGRect(x: x + CGFloat(row.depth - 1) * indent + indent * 0.45, y: top, width: indent * 0.45, height: bottom - top))
                .allowsHitTesting(false)
        }
    }
}

private struct TreeElbowDown: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.addLines([CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)]) }
    }
}

/// The link between a node and its box, a curve that follows the box when it changes row.
private struct TreeLink: Shape {
    var from: CGFloat
    var to: CGFloat
    var reach: CGFloat

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(from, .init(to, reach)) }
        set { (from, to, reach) = (newValue.first, newValue.second.first, newValue.second.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: from))
            path.addCurve(to: CGPoint(x: rect.minX + reach, y: to), control1: CGPoint(x: rect.minX + reach * 0.5, y: from),
                          control2: CGPoint(x: rect.minX + reach * 0.5, y: to))
        }
    }
}
