import LearnCore
import LearnUI
import SwiftUI

/// An element's box and the width it takes from the parent.
enum BoxFigures: String, FigureGroup {
    case boxModel = "box-model"
    case widthEquation = "width-equation"
    case widthsDown = "widths-down-heights-up"

    var body: some View {
        switch self {
        case .boxModel: BoxModelFigure()
        case .widthEquation: WidthEquationFigure()
        case .widthsDown: WidthsDownFigure()
        }
    }
}

// MARK: - As quatro camadas

/// The measures of a box along one axis. The test compares the border box with the engine.
struct BoxModelSketch {
    var width = 200.0, padding = 10.0, border = 5.0, margin = 16.0
    /// `box-sizing: border-box`, which the course engine does not have.
    var borderBox = false

    var content: Double { borderBox ? max(0, width - 2 * (padding + border)) : width }
    var outside: Double { content + 2 * (padding + border) }
    var taken: Double { outside + 2 * margin }
    static let contentHeight = 40.0
}

private struct BoxModelFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var box = BoxModelSketch()
    @State private var painted = false

    private var names: (margin: String, border: String, padding: String, content: String) {
        (lang.t("margin", "margem"), lang.t("border", "borda"), lang.t("padding", "preenchimento"), lang.t("content", "conteúdo"))
    }

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: "box-sizing", selection: $box.borderBox, options: [(false, "content-box"), (true, "border-box")])
                FigurePicker(label: lang.t("View", "Vista"), selection: $painted, options: [
                    (false, lang.t("the layers", "as camadas")), (true, lang.t("on the screen", "na tela")),
                ])
            }
            FigureWidth { width in
                drawing(zoom: min(width / 420, 1.4))
            }
            .animation(still ? nil : .smooth(duration: 0.35), value: box.borderBox)
            .animation(still ? nil : .smooth(duration: 0.35), value: painted)
            sum
            TileGrid(minimum: 290) {
                PageKnob(label: "width", value: $box.width, range: 80...300, text: "\(Int(box.width))px", tint: BoxInk.content)
                PageKnob(label: "padding", value: $box.padding, range: 0...24, text: "\(Int(box.padding))px", tint: BoxInk.padding)
                PageKnob(label: "border", value: $box.border, range: 0...12, text: "\(Int(box.border))px", tint: BoxInk.border)
                PageKnob(label: "margin", value: $box.margin, range: 0...24, text: "\(Int(box.margin))px", tint: BoxInk.margin)
            }
        }
    }

    /// The box and, below it, the cross section of the width at the same scale.
    private func drawing(zoom k: CGFloat) -> some View {
        let full: CGFloat = 420
        let tall = CGFloat(BoxModelSketch.contentHeight) + 2 * (24 + 12 + 24)
        let bar = tall * k + 12
        let edges = [box.margin, box.border, box.padding].map { CGFloat($0) }
        // From outside in: margin, border, padding, content.
        let rects = (0...3).map { level -> CGRect in
            let inset = edges.prefix(level).reduce(0, +)
            let size = CGSize(width: CGFloat(box.taken) - 2 * inset, height: CGFloat(BoxModelSketch.contentHeight) + 2 * (edges.reduce(0, +) - inset))
            return CGRect(x: (full - size.width) / 2 * k, y: (tall - size.height) / 2 * k, width: size.width * k, height: size.height * k)
        }
        let cuts = [rects[0].minX, rects[1].minX, rects[2].minX, rects[3].minX, rects[3].maxX, rects[2].maxX, rects[1].maxX, rects[0].maxX]
        let inks = [BoxInk.margin, BoxInk.border, BoxInk.padding, BoxInk.content, BoxInk.padding, BoxInk.border, BoxInk.margin]
        return PageBoard(full * k, bar + 62) {
            layers(rects, k)
            ForEach(cuts.indices, id: \.self) { i in
                PageDash()
                    .stroke(Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .pinned(CGRect(x: cuts[i], y: rects[min(i, 7 - i)].maxY, width: 1, height: bar - rects[min(i, 7 - i)].maxY))
            }
            ForEach(inks.indices, id: \.self) { i in
                let segment = CGRect(x: cuts[i], y: bar, width: cuts[i + 1] - cuts[i], height: 14)
                if i == 0 || i == 6 {
                    PageHatch(gap: 5).stroke(inks[i], lineWidth: 1).background(inks[i].opacity(0.12)).pinned(segment)
                } else {
                    Rectangle().fill(inks[i].opacity(0.75)).pinned(segment)
                }
            }
            PageSpan().stroke(Theme.text, lineWidth: 1.2).pinned(CGRect(x: rects[1].minX, y: bar + 19, width: rects[1].width, height: 8))
            PageLabel(lang.t("the box: \(Int(box.outside))", "a caixa: \(Int(box.outside))"), color: Theme.text, size: 12, strong: true)
                .pinned(rects[1].midX, bar + 28, .top)
            PageLabel(lang.t("with the margins, \(Int(box.taken))", "com as margens, \(Int(box.taken))"))
                .pinned(rects[1].midX, bar + 45, .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t(
            "A box \(Int(box.outside)) pixels wide: content \(Int(box.content)), padding \(Int(box.padding)) and border \(Int(box.border)) on each side, and a margin of \(Int(box.margin)) outside it",
            "Uma caixa de \(Int(box.outside)) pixels de largura: conteúdo de \(Int(box.content)), preenchimento de \(Int(box.padding)) e borda de \(Int(box.border)) de cada lado, e margem de \(Int(box.margin)) do lado de fora"))
    }

    @ViewBuilder private func layers(_ rects: [CGRect], _ k: CGFloat) -> some View {
        if painted {
            // On screen the margin has no color, and the background runs under the border: dashed,
            // the border lets it show.
            Color.white.pinned(rects[0].insetBy(dx: -8, dy: -8))
            Rectangle().fill(Color(hex: 0xCFE3FF)).pinned(rects[1])
            Rectangle().inset(by: CGFloat(box.border) * k / 2)
                .stroke(Color(hex: 0x1F3A5F), style: StrokeStyle(lineWidth: CGFloat(box.border) * k, dash: [10 * k, 7 * k]))
                .opacity(box.border > 0 ? 1 : 0)
                .pinned(rects[1])
            PageText(text: lang.t("Content", "Conteúdo"), size: 17 * k).pinned(rects[3].minX, rects[3].minY + 15 * k, baseline: true)
        } else {
            PageHatch().stroke(BoxInk.margin.opacity(0.75), lineWidth: 1)
                .overlay(Rectangle().stroke(BoxInk.margin.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .pinned(rects[0])
            Rectangle().fill(Theme.panel).overlay(BoxInk.border.opacity(0.7)).pinned(rects[1])
            Rectangle().fill(Theme.panel).overlay(BoxInk.padding.opacity(0.32)).pinned(rects[2])
            Rectangle().fill(Theme.panel).overlay(BoxInk.content.opacity(0.22))
                .overlay(Rectangle().stroke(BoxInk.content, lineWidth: 1))
                .pinned(rects[3])
            PageLabel("\(names.content) \(Int(box.content))", color: BoxInk.content, size: 12, strong: true).pinned(rects[3].midX, rects[3].midY, .center)
            band(names.margin, BoxInk.margin, rects[0], rects[1])
            band(names.border, BoxInk.border, rects[1], rects[2])
            band(names.padding, BoxInk.padding, rects[2], rects[3])
        }
    }

    /// The layer name, on top, when its band is tall enough for it.
    @ViewBuilder private func band(_ name: String, _ color: Color, _ outer: CGRect, _ inner: CGRect) -> some View {
        if inner.minY - outer.minY >= 15 * scale.figureScale {
            PageLabel(name, color: color, size: 10.5, strong: true)
                .padding(.horizontal, 5)
                .background(Theme.panel.opacity(0.85), in: Capsule())
                .pinned(outer.midX, (outer.minY + inner.minY) / 2, .center)
        }
    }

    private var sum: some View {
        let sides: [(text: String, color: Color?)] = [("\(Int(box.border))", BoxInk.border), (" + ", nil), ("\(Int(box.padding))", BoxInk.padding), (" + ", nil)]
        return VStack(spacing: 5) {
            PageSum(terms: sides + [("\(Int(box.content))", BoxInk.content), (" + ", nil), ("\(Int(box.padding))", BoxInk.padding), (" + ", nil),
                                    ("\(Int(box.border))", BoxInk.border), (" = ", nil), ("\(Int(box.outside))", Theme.text)])
            FigureNote(note(box.borderBox), reserving: [note(true), note(false)], lines: .center).frame(maxWidth: 520)
        }
    }

    private func note(_ borderBox: Bool) -> String {
        borderBox
            ? lang.t("`width` is the size of the border box: more padding leaves less room for the content.",
                     "`width` é o tamanho da caixa da borda: mais preenchimento deixa menos lugar para o conteúdo.")
            : lang.t("`width` is only the content: padding and border are added outside it.",
                     "`width` é só o conteúdo: preenchimento e borda se somam do lado de fora.")
    }
}

/// A stroke from top to bottom of the rectangle.
struct PageDash: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.midX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.midX, y: rect.maxY)) }
    }
}

// MARK: - The width sum

/// The width equation of a block with no border or padding: margin, width and margin add up to the
/// container width, and one of the terms gives way. The test compares `x` and the width with the
/// engine.
struct WidthEquation {
    enum Rule: CaseIterable { case auto, centered, pushed, fixed }
    enum Term { case left, width, right }

    static let container = 784.0
    var rule = Rule.centered
    /// The declared `width`; `Rule.auto` does not use it.
    var asked = 300.0

    var width: Double { rule == .auto ? Self.container : asked }
    private var free: Double { Self.container - width }

    var left: Double {
        guard free > 0 else { return 0 }
        switch rule {
        case .auto, .fixed: return 0
        case .centered: return free / 2
        case .pushed: return free
        }
    }

    /// By the specification, when over-constrained it is the right margin that makes the sum work out.
    var right: Double { Self.container - width - left }

    var overflows: Bool { free < 0 }

    /// Which one was recalculated for the sum to work out.
    var yields: Set<Term> {
        switch rule {
        case .auto: [.width]
        case _ where free < 0: [.right]
        case .centered: [.left, .right]
        case .pushed: [.left]
        case .fixed: [.right]
        }
    }

    var css: String {
        switch rule {
        case .auto: "width: auto"
        case .centered: "width: \(Int(asked))px; margin: 0 auto"
        case .pushed: "width: \(Int(asked))px; margin-left: auto"
        case .fixed: "width: \(Int(asked))px"
        }
    }
}

private struct WidthEquationFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var equation = WidthEquation()

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rule", "Regra"), selection: $equation.rule, options: [
                (.auto, "width: auto"), (.centered, "margin: 0 auto"), (.pushed, "margin-left: auto"), (.fixed, lang.t("no auto", "sem auto")),
            ])
            PageKnob(label: "width", value: $equation.asked, range: 100...1000, step: 4, text: equation.rule == .auto ? "auto" : "\(Int(equation.asked))px", tint: BoxInk.content)
                .disabled(equation.rule == .auto)
            FigureWidth { width in drawing(zoom: min(width / 1000, 0.82)) }
                .animation(still ? nil : .smooth(duration: 0.4), value: equation.rule)
            PageSum(terms: [
                (term(equation.left), BoxInk.margin), (" + ", nil), (term(equation.width), BoxInk.content), (" + ", nil),
                (term(equation.right), BoxInk.margin), (" = ", nil), ("784", EngineInk.layout),
            ])
            FigureNote(note(equation), reserving: allNotes, lines: .center).frame(maxWidth: 540)
        }
    }

    private func term(_ value: Double) -> String { value < 0 ? "(\(lang.pixels(value)))" : lang.pixels(value) }

    private func drawing(zoom k: CGFloat) -> some View {
        let container = CGFloat(WidthEquation.container) * k
        let left = CGFloat(equation.left) * k, box = CGFloat(equation.width) * k, right = CGFloat(max(equation.right, 0)) * k
        let top: CGFloat = 24, height: CGFloat = 58
        // What is in view stays in the center: the container, or the box that overflowed it.
        let shift = (1000 * k - max(container, box)) / 2
        return PageBoard(1000 * k, top + height + 46) {
            PageLabel(lang.t("the container's content", "o conteúdo do contêiner"), color: EngineInk.layout, strong: true).pinned(shift, 0)
            RoundedRectangle(cornerRadius: 3).fill(EngineInk.layout.opacity(0.07))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(EngineInk.layout.opacity(0.8), lineWidth: 1.2))
                .pinned(CGRect(x: shift, y: top, width: container, height: height))
            margin(equation.left, CGRect(x: shift, y: top + 9, width: left, height: height - 18), lit: equation.yields.contains(.left))
            margin(equation.right, CGRect(x: shift + left + box, y: top + 9, width: right, height: height - 18), lit: equation.yields.contains(.right))
            Rectangle().fill(Theme.panel)
                .overlay(BoxInk.content.opacity(0.3))
                .overlay(Rectangle().stroke(BoxInk.content, lineWidth: equation.yields.contains(.width) ? 2.5 : 1))
                .pinned(CGRect(x: shift + left, y: top + 9, width: box, height: height - 18))
            // What goes past the container's edge.
            Rectangle().fill(Theme.fail.opacity(0.35))
                .opacity(equation.overflows ? 1 : 0)
                .pinned(CGRect(x: shift + container, y: top + 9, width: max(box - container, 0), height: height - 18))
            PageLabel(lang.pixels(equation.width), color: BoxInk.content, size: 12.5, strong: true).pinned(shift + left + box / 2, top + height / 2, .center)
            PageSpan().stroke(EngineInk.layout, lineWidth: 1.2).pinned(CGRect(x: shift, y: top + height + 6, width: container, height: 8))
            PageLabel("784", color: EngineInk.layout, size: 12, strong: true).pinned(shift + container / 2, top + height + 16, .top)
            PageLabel(lang.t("sticks out by \(Int(-equation.right))", "sobra \(Int(-equation.right)) para fora"), color: Theme.fail, strong: true)
                .opacity(equation.overflows ? 1 : 0)
                .pinned(shift + max(container, box), top + height + 16, .topTrailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(equation.css): x = \(lang.pixels(8 + equation.left)), " + lang.t("width", "largura") + " \(lang.pixels(equation.width))")
    }

    private func margin(_ value: Double, _ rect: CGRect, lit: Bool) -> some View {
        PageHatch().stroke(BoxInk.margin.opacity(lit ? 0.9 : 0.4), lineWidth: 1)
            .background(BoxInk.margin.opacity(lit ? 0.16 : 0.05))
            .overlay {
                if rect.width > 40 {
                    PageLabel(lang.pixels(value), color: BoxInk.margin, size: 12, strong: true)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Theme.panel, in: Capsule())
                }
            }
            .pinned(rect)
    }

    private var allNotes: [String] {
        WidthEquation.Rule.allCases.flatMap { rule in [300.0, 900].map { note(WidthEquation(rule: rule, asked: $0)) } }
    }

    private func note(_ equation: WidthEquation) -> String {
        if equation.rule == .fixed, equation.overflows {
            return lang.t("The box does not fit: the right margin, 0 in the CSS, goes negative and the box sticks out on the right.",
                          "A caixa não cabe: a margem da direita, 0 no CSS, fica negativa e a caixa transborda para a direita.")
        }
        if equation.rule != .auto, equation.overflows {
            return lang.t("The box does not fit: `auto` margins count as 0, the right margin goes negative and the box sticks out on the right.",
                          "A caixa não cabe: margens `auto` valem 0, a margem da direita fica negativa e a caixa transborda para a direita.")
        }
        return switch equation.rule {
        case .auto: lang.t("The **width** gives way: it takes everything the margins leave.", "A **largura** cede: ela pega tudo o que as margens deixam.")
        case .centered: lang.t("The two **margins** give way and split what is left: the box is centered.", "As duas **margens** cedem e dividem a sobra: a caixa fica no centro.")
        case .pushed: lang.t("The **left margin** gives way and takes everything that is left.", "A **margem da esquerda** cede e leva toda a sobra.")
        case .fixed: lang.t("Nobody said `auto`: the **right margin**, 0 in the CSS, is ignored and closes the sum.", "Ninguém disse `auto`: a **margem da direita**, 0 no CSS, é ignorada e fecha a soma.")
        }
    }
}

// MARK: - Widths go down, heights go up

/// `body` › `section` (20 px of padding on each side) › `div` (half) › `p`, in a window that
/// changes width. The test compares each box with the engine.
struct WidthsDown {
    static let names = ["html", "body", "section", "div", "p"]
    let window: Double
    let text: MeasuredText

    /// The border box of each element, in the order of `names`.
    var widths: [Double] {
        let body = window - 16
        let half = ((body - 40) / 2 * 64).rounded(.down) / 64
        return [window, body, body, half, half]
    }

    var lines: [MeasuredText.Line] { text.greedy(widths[4]) }
    static let lineHeight = 18.0

    /// Only `html` is taller than its child: the `body` margin of 8 stays above and below it.
    var heights: [Double] {
        let inside = Double(lines.count) * Self.lineHeight
        return [inside + 16, inside, inside, inside, inside]
    }
}

private struct WidthsDownFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var window = 800.0

    var body: some View {
        let page = WidthsDown(window: window, text: .paragraph(lang))
        VStack(spacing: 14) {
            PageKnob(label: lang.t("window", "janela"), value: $window, range: 420...1000, step: 4, text: "\(Int(window))px", tint: EngineInk.layout)
            FigureSteps(notes: notes(page), pace: .milliseconds(1800)) { step in
                FigureWidth { width in NestedBoxes(page: page, step: step, zoom: min((width - 58) / 1000, 0.66)) }
            }
        }
    }

    private func notes(_ page: WidthsDown) -> [String] {
        let w = page.widths.map { lang.pixels($0) }, h = page.heights.map { lang.pixels($0) }
        let count = page.lines.count
        return [
            lang.t("**Going down.** The `html` takes the window: \(w[0]).", "**Descendo.** O `html` pega a janela: \(w[0])."),
            lang.t("The `body` leaves its margins out: \(w[0]) − 8 − 8 = \(w[1]).", "O `body` desconta as margens: \(w[0]) − 8 − 8 = \(w[1])."),
            lang.t("The `section` takes all of it. Its padding leaves \(lang.pixels(page.window - 56)) for the content.",
                   "A `section` pega tudo. O preenchimento dela deixa \(lang.pixels(page.window - 56)) para o conteúdo."),
            lang.t("The `div` asked for `50%` of that content: \(w[3]).", "O `div` pediu `50%` desse conteúdo: \(w[3])."),
            lang.t("The `p` takes the `div`'s width. Only now can its text be broken: \(lang.many(count, "line", "lines", "linha", "linhas")).",
                   "O `p` pega a largura do `div`. Só agora dá para quebrar o texto: \(lang.many(count, "line", "lines", "linha", "linhas"))."),
            lang.t("**Coming back.** The `p` is as tall as its lines: \(count) × 18 = \(h[4]).", "**Voltando.** O `p` tem a altura das linhas: \(count) × 18 = \(h[4])."),
            lang.t("The `div` holds only the `p`: \(h[3]).", "O `div` só tem o `p` dentro: \(h[3])."),
            lang.t("The `section` has no padding above or below: \(h[2]).", "A `section` não tem preenchimento em cima nem embaixo: \(h[2])."),
            lang.t("The `body` is \(h[1]) tall, and the `html` adds its margins, 8 + 8: \(h[0]).", "O `body` tem \(h[1]) de altura, e o `html` soma as margens dele, 8 + 8: \(h[0])."),
        ]
    }
}

/// The boxes one inside another, to scale in width. The bottom edge of each one only closes on the way back.
private struct NestedBoxes: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let page: WidthsDown
    let step: Int
    let zoom: CGFloat

    private static let count = WidthsDown.names.count
    /// The largest number of lines, in the narrowest window.
    private var most: Int { WidthsDown(window: 420, text: page.text).lines.count }

    var body: some View {
        let head = 21 * scale.figureScale, line: CGFloat = 11
        let lefts: [CGFloat] = [0, 8, 8, 28, 28]
        let text = CGFloat(page.lines.count) * line + 8
        let height = { (level: Int) in text + CGFloat(Self.count - level) * head + CGFloat(Self.count - 1 - level) * 7 }
        let side: CGFloat = 46
        let origin = side / 2 + (1000 - CGFloat(page.window)) / 2 * zoom
        PageBoard(1000 * zoom + side, CGFloat(most) * line + 8 + 5 * head + 4 * 7) {
            ForEach(0..<Self.count, id: \.self) { level in
                let x = origin + lefts[level] * zoom, y = CGFloat(level) * head
                let width = CGFloat(page.widths[level]) * zoom
                NestedBox(open: closing(level) ? 0 : 1)
                    .stroke(EngineInk.layout.opacity(known(level) ? 1 : 0.25), style: StrokeStyle(lineWidth: level == lit ? 2.4 : 1.2, lineCap: .round))
                    .background(EngineInk.layout.opacity(level == lit ? 0.14 : 0.04))
                    .opacity(known(level) ? 1 : 0.35)
                    .pinned(CGRect(x: x, y: y, width: width, height: height(level)))
                HStack(spacing: 7) {
                    PageLabel(WidthsDown.names[level], color: known(level) ? Theme.text : Theme.tertiary, size: 11.5, strong: true, mono: true)
                    measure("arrow.left.and.right", page.widths[level], EngineInk.layout).opacity(known(level) ? 1 : 0)
                    if closing(level) { measure("arrow.up.and.down", page.heights[level], EngineInk.paint) }
                }
                .pinned(x + 6, y + head / 2, .leading)
            }
            ForEach(Array(page.lines.enumerated()), id: \.offset) { index, item in
                words(item)
                    .opacity(step >= 4 ? 1 : 0)
                    .pinned(origin + lefts[4] * zoom + 4, CGFloat(Self.count) * head + CGFloat(index) * line + 2)
            }
            flow(down: true).opacity(step < 5 ? 1 : 0.25)
                .pinned(CGRect(x: origin - 20, y: 4, width: 14, height: CGFloat(min(step, 4)) * head + head - 8))
            flow(down: false).opacity(step >= 5 ? 1 : 0)
                .pinned(upward(origin, head: head, height: height(0)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidthsDown.names.indices.filter(known).map { level in
            "\(WidthsDown.names[level]) \(lang.pixels(page.widths[level]))" + (closing(level) ? " × \(lang.pixels(page.heights[level]))" : "")
        }.joined(separator: ", "))
    }

    private func measure(_ symbol: String, _ value: Double, _ color: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(color)
            PageLabel(lang.pixels(value), color: color, size: 11.5, strong: true)
        }
    }

    /// From the `p`, on the way back, up to the box this step closes.
    private func upward(_ origin: CGFloat, head: CGFloat, height: CGFloat) -> CGRect {
        let top = CGFloat(max(lit, 0)) * head + 4
        return CGRect(x: origin + CGFloat(page.window) * zoom + 6, y: top, width: 14, height: max(height - top - 24, 12))
    }

    private var lit: Int { step < 5 ? step : 9 - step }
    private func known(_ level: Int) -> Bool { level <= step }
    private func closing(_ level: Int) -> Bool { step >= 8 || (step >= 5 && level >= 9 - step) }

    /// The words as strokes: at the drawing's scale the letters would not be readable.
    private func words(_ line: MeasuredText.Line) -> some View {
        HStack(spacing: 3 * zoom + 1) {
            ForEach(line.range, id: \.self) { index in
                Capsule().fill(Theme.secondary.opacity(0.7))
                    .frame(width: max(CGFloat(page.text.words[index].width - 4) * zoom - 1, 2), height: 4)
            }
        }
    }

    private func flow(down: Bool) -> some View {
        PageArrow(down: down).stroke(down ? EngineInk.layout : EngineInk.paint, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
    }
}

/// A box with the bottom edge open: `open` at 1 leaves only its ends.
private struct NestedBox: Shape {
    var open: CGFloat
    var animatableData: CGFloat { get { open } set { open = newValue } }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let gap = rect.width / 2 * open
            path.move(to: CGPoint(x: rect.midX - gap, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX + gap, y: rect.maxY))
        }
    }
}

/// A vertical arrow that fills the whole rectangle.
struct PageArrow: Shape {
    var down = true

    func path(in rect: CGRect) -> Path {
        Path { path in
            let tip = down ? rect.maxY : rect.minY, tail = down ? rect.minY : rect.maxY, back = down ? -6.0 : 6.0
            path.move(to: CGPoint(x: rect.midX, y: tail))
            path.addLine(to: CGPoint(x: rect.midX, y: tip))
            path.move(to: CGPoint(x: rect.midX - 5, y: tip + back))
            path.addLine(to: CGPoint(x: rect.midX, y: tip))
            path.addLine(to: CGPoint(x: rect.midX + 5, y: tip + back))
        }
    }
}
