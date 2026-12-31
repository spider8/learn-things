import LearnCore
import LearnUI
import SwiftUI

/// The cost of a change: the steps it redoes and the layout a loop forces.
enum ChangeFigures: String, FigureGroup {
    case changeCost = "change-cost"
    case forcedLayout = "forced-layout"

    var body: some View {
        switch self {
        case .changeCost: ChangeCostFigure()
        case .forcedLayout: ForcedLayoutFigure()
        }
    }
}

/// A page and what each engine step produces differently when one thing changes on it.
struct ChangeSketch {
    enum Change: CaseIterable { case base, width, hidden, text, color, transform }

    struct Result {
        /// The indices of what comes out different, on the previous page.
        let styles, boxes, lines, items: [ClosedRange<Int>]
        /// The painted rectangles: `x`, `y`, width and height.
        let rects: [[Int]]
        /// The lines: which one it was before, `x`, `y`, width, height and 1 if it comes out with
        /// different ink.
        let drawn: [[Int]]
    }

    let styles, boxes, lines, items: Int
    let results: [Change: Result]

    static func count(_ ranges: [ClosedRange<Int>]) -> Int { ranges.reduce(0) { $0 + $1.count } }

    /// The engine has no `transform`: it changes the `h1` style and, by definition, nothing else
    /// until compositing.
    func result(_ change: Change) -> Result {
        guard change == .transform, let base = results[.base] else { return results[change]! }
        return Result(styles: [11...11], boxes: [], lines: [], items: [], rects: base.rects, drawn: base.drawn)
    }
}

private struct ChangeCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var change = ChangeSketch.Change.width

    var body: some View {
        let sketch = ChangeSketch.data(lang), result = sketch.result(change)
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("Change", "Mudança"), selection: $change, options: [
                (.width, "width"), (.hidden, "display: none"), (.text, lang.t("text", "texto")), (.color, "color"), (.transform, "transform"),
            ])
            FigureWidth { width in
                let wide = width > 600
                let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: 26)) : AnyLayout(VStackLayout(spacing: 16))
                layout {
                    ChangedPage(result: result, moved: change == .transform, zoom: 0.33)
                    stages(sketch, result, width: wide ? width - 800 * 0.33 - 26 : width)
                }
            }
            FigureNote(note(change, sketch), reserving: ChangeSketch.Change.allCases.map { note($0, sketch) }, lines: .center).frame(maxWidth: 600)
        }
        .animation(still ? nil : .smooth(duration: 0.5), value: change)
    }

    private func stages(_ sketch: ChangeSketch, _ result: ChangeSketch.Result, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            StageRow(name: lang.t("style", "estilo"), color: EngineInk.css, runs: !result.styles.isEmpty, width: width,
                     fields: [.init(name: lang.t("elements", "elementos"), count: sketch.styles, lit: result.styles)])
            StageRow(name: "layout", color: EngineInk.layout, runs: !result.boxes.isEmpty, width: width,
                     fields: [.init(name: lang.t("boxes", "caixas"), count: sketch.boxes, lit: result.boxes), .init(name: lang.t("lines", "linhas"), count: sketch.lines, lit: result.lines)])
            StageRow(name: lang.t("paint", "pintura"), color: EngineInk.paint, runs: !result.items.isEmpty, width: width,
                     fields: [.init(name: lang.t("items", "itens"), count: sketch.items, lit: result.items)])
            StageRow(name: lang.t("compositing", "composição"), color: EngineInk.click, runs: true, width: width,
                     fields: [.init(name: change == .transform ? lang.t("layers", "camadas") : lang.t("layer", "camada"), count: change == .transform ? 2 : 1, lit: change == .transform ? [1...1] : [0...0])])
        }
        .frame(width: width)
    }

    private func note(_ change: ChangeSketch.Change, _ sketch: ChangeSketch) -> String {
        let result = sketch.result(change)
        let boxes = ChangeSketch.count(result.boxes), items = ChangeSketch.count(result.items), styles = ChangeSketch.count(result.styles)
        return switch change {
        case .base: ""
        case .width: lang.t("The content goes down to 500 px: the lines break somewhere else, everything below moves down, and \(items) of \(sketch.items) items are painted again.",
                            "O conteúdo passa a ter 500 px: as linhas quebram em outro lugar, o que está abaixo desce, e \(items) dos \(sketch.items) itens são pintados de novo.")
        case .hidden: lang.t("One paragraph disappears and everything below it moves up: \(boxes) of \(sketch.boxes) boxes change.",
                           "Um parágrafo some, e tudo abaixo dele sobe: mudam \(boxes) das \(sketch.boxes) caixas.")
        case .text: lang.t("The heading gains a “2”. Layout has to run to find out, but the line is still one line tall and nothing below moves.",
                           "O título ganha um “2”. O layout precisa rodar para saber, mas a linha continua uma só, e nada abaixo se mexe.")
        case .color: lang.t("The `body` color reaches \(styles) elements by inheritance. No box changes place, and layout does not run.",
                            "A cor do `body` chega a \(styles) elementos por herança. Nenhuma caixa sai do lugar, e o layout não roda.")
        case .transform: lang.t("The heading has a layer of its own, already painted. The GPU draws it 200 px to the side, and nothing else is redone.",
                                "O título tem uma camada só dele, já pintada. A GPU a desenha 200 px ao lado, e nada mais é refeito.")
        }
    }
}

/// The page in miniature: one bar per line of text, highlighted when it comes out with different ink.
private struct ChangedPage: View {
    @Environment(\.appLanguage) private var lang
    let result: ChangeSketch.Result
    let moved: Bool
    let zoom: CGFloat

    var body: some View {
        PageBoard(800 * zoom, 830 * zoom) {
            ForEach(result.rects.indices, id: \.self) { index in
                Rectangle().fill(Color(hex: [0x1F3A5F, 0xC9B88A, 0xDDDDDD][index])).pinned(rect(result.rects[index][...]))
            }
            ForEach(result.drawn, id: \.first) { line in
                let slot = rect(line[1...4]), layer = moved && line[0] == 2
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(line[5] == 1 ? Color(hex: 0xB4531F) : line[0] == 0 ? Color(hex: 0xE8EEF6) : Color(hex: 0x9AA0A6))
                    .padding(.vertical, slot.height * 0.2)
                    .overlay {
                        if layer {
                            RoundedRectangle(cornerRadius: 3).strokeBorder(Color(hex: 0x9C2F6B), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).padding(-3)
                        }
                    }
                    .pinned(slot.offsetBy(dx: layer ? 200 * zoom : 0, dy: 0))
                    .transition(.opacity)
            }
        }
        .pagePaper()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The page in miniature, with the lines painted again lit up", "A página em miniatura, com as linhas pintadas de novo acesas"))
    }

    private func rect(_ v: ArraySlice<Int>) -> CGRect {
        let v = v.map { CGFloat($0) * zoom }
        return CGRect(x: v[0], y: v[1], width: v[2], height: max(v[3], 1))
    }
}

/// A step: whether it runs, and one little square per result of it, highlighted when it comes out different.
private struct StageRow: View {
    struct Field {
        let name: String
        let count: Int
        let lit: [ClosedRange<Int>]
    }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let name: String
    let color: Color
    let runs: Bool
    let width: CGFloat
    let fields: [Field]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Circle().fill(runs ? color : .clear).overlay(Circle().strokeBorder(runs ? color : Theme.tertiary, lineWidth: 1.5)).frame(width: 10, height: 10)
                PageLabel(name, color: runs ? color : Theme.tertiary, size: 13, strong: true)
                Spacer(minLength: 0)
                PageLabel(runs ? counts : lang.t("does not run", "não roda"), color: runs ? Theme.text : Theme.tertiary, size: 11.5)
            }
            ForEach(fields, id: \.name) { field in
                let columns = max(Int((width + 2) / 10), 1), height = CGFloat((field.count + columns - 1) / columns) * 10 - 2
                ZStack {
                    Cells(columns: columns, ranges: [0...(field.count - 1)]).fill(Theme.text.opacity(0.13))
                    Cells(columns: columns, ranges: field.lit).fill(color).id(field.lit.description).transition(.opacity)
                }
                .frame(width: width, height: height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name): " + (runs ? counts : lang.t("does not run", "não roda")))
    }

    private var counts: String {
        fields.map { lang.t("\(ChangeSketch.count($0.lit)) of \($0.count) \($0.name)", "\(ChangeSketch.count($0.lit)) de \($0.count) \($0.name)") }.joined(separator: ", ")
    }

    private struct Cells: Shape {
        let columns: Int
        let ranges: [ClosedRange<Int>]

        func path(in rect: CGRect) -> Path {
            Path { path in
                for index in ranges.joined() {
                    path.addRoundedRect(in: CGRect(x: CGFloat(index % columns) * 10, y: CGFloat(index / columns) * 10, width: 8, height: 8), cornerSize: CGSize(width: 2, height: 2))
                }
            }
        }
    }
}

// MARK: - Forced layout

/// A loop that measures and changes paragraphs, and when the browser has to redo layout.
struct ForcedLayout {
    enum Action: Equatable { case read(Int), write(Int), frame }

    struct Step {
        let action: Action
        /// Layout runs before the action answers.
        let layout: Bool
    }

    static let paragraphs = 5
    /// Reads everything and then writes everything.
    let apart: Bool

    var steps: [Step] {
        let all = 1...Self.paragraphs
        let actions = apart ? all.map(Action.read) + all.map(Action.write) : all.flatMap { [Action.read($0), .write($0)] }
        // The page starts laid out. Writing only marks it dirty; reading, or reaching the end of
        // the frame, charges the layout.
        var dirty = false
        return (actions + [.frame]).map { action in
            if case .write = action {
                dirty = true
                return Step(action: action, layout: false)
            }
            defer { dirty = false }
            return Step(action: action, layout: dirty)
        }
    }

    var layouts: Int { steps.filter(\.layout).count }
}

private struct ForcedLayoutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var apart = false

    var body: some View {
        let steps = ForcedLayout(apart: apart).steps
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Loop", "Laço"), selection: $apart, options: [
                (false, lang.t("read and write in turns", "ler e escrever em cada volta")), (true, lang.t("read everything first", "ler tudo antes")),
            ])
            FigureSteps(notes: steps.map(note), start: steps.count - 1, pace: .milliseconds(1100)) { step in
                VStack(spacing: 16) {
                    paragraphs(steps[...step])
                    timeline(steps, step)
                    PageLabel("layouts: \(steps[...step].filter(\.layout).count)", color: EngineInk.layout, size: 15, strong: true)
                }
            }
            .id(apart)
        }
    }

    private static func written(_ steps: ArraySlice<ForcedLayout.Step>) -> [Int] {
        steps.compactMap { step -> Int? in if case .write(let index) = step.action { index } else { nil } }
    }

    private func paragraphs(_ done: ArraySlice<ForcedLayout.Step>) -> some View {
        let written = Self.written(done)
        let settled = done.lastIndex(where: \.layout).map { Self.written(done[..<$0]) } ?? []
        return HStack(alignment: .top, spacing: 8) {
            ForEach(1...ForcedLayout.paragraphs, id: \.self) { index in
                let tall = settled.contains(index), waiting = written.contains(index) && !tall
                let reading = done.last?.action == .read(index), shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                VStack(alignment: .leading, spacing: 4) {
                    PageLabel("p\(index)", color: reading ? EngineInk.click : Theme.secondary, size: 10.5, strong: true, mono: true)
                    ForEach(0..<2, id: \.self) { _ in Capsule().fill(Theme.text.opacity(0.22)).frame(height: 4) }
                }
                .padding(7)
                .frame(maxWidth: 92, minHeight: (tall ? 68 : 48) * scale.figureScale, alignment: .top)
                .background(EngineInk.layout.opacity(tall ? 0.16 : 0.05), in: shape)
                .overlay(shape.strokeBorder(reading ? EngineInk.click : tall ? EngineInk.layout : Theme.hairline, lineWidth: reading ? 2 : 1))
                .frame(minHeight: 68 * scale.figureScale, alignment: .top)
                .overlay {
                    // The height already requested, which layout has not delivered yet.
                    shape.strokeBorder(EngineInk.css, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).opacity(waiting ? 1 : 0)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(settled.count) of 5 paragraphs already have the new height", "\(settled.count) dos 5 parágrafos já têm a altura nova"))
    }

    private func timeline(_ steps: [ForcedLayout.Step], _ current: Int) -> some View {
        FlowLayout(spacing: 5) {
            ForEach(steps.indices, id: \.self) { index in
                let step = steps[index]
                HStack(spacing: 5) {
                    if step.layout { chip("layout", EngineInk.layout, solid: true) }
                    switch step.action {
                    case .read(let p): chip(lang.t("read p\(p)", "lê p\(p)"), EngineInk.click)
                    case .write(let p): chip(lang.t("write p\(p)", "escreve p\(p)"), EngineInk.css)
                    case .frame: chip(lang.t("paint", "pinta"), EngineInk.paint)
                    }
                }
                .opacity(index <= current ? 1 : 0.28)
            }
        }
        .frame(maxWidth: 600)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ text: String, _ color: Color, solid: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return PageLabel(text, color: solid ? Theme.panel : color, size: 11.5, strong: true)
            .padding(.horizontal, solid ? 14 : 7).padding(.vertical, 4)
            .background(color.opacity(solid ? 1 : 0.13), in: shape)
    }

    private func note(_ step: ForcedLayout.Step) -> String {
        switch step.action {
        case .read(let p) where step.layout:
            lang.t("The height of p\(p) is asked for, and the layout is out of date. The browser **redoes it now**, in the middle of the script, to answer.",
                   "O script pede a altura de p\(p), e o layout está velho. O navegador **o refaz na hora**, no meio do script, para responder.")
        case .read(let p):
            lang.t("The height of p\(p) is asked for. The layout is up to date, and the answer is ready.", "O script pede a altura de p\(p). O layout está em dia, e a resposta está pronta.")
        case .write(let p):
            lang.t("The script changes the height of p\(p). The browser only marks it: the layout is out of date.", "O script muda a altura de p\(p). O navegador só anota: o layout ficou velho.")
        case .frame:
            apart
                ? lang.t("It is time for the frame. One layout settles the five paragraphs, and the page is painted.", "Chega a hora do quadro. Um layout acerta os cinco parágrafos, e a página é pintada.")
                : lang.t("It is time for the frame. The last change asks for one more layout, the fifth, and the page is painted.", "Chega a hora do quadro. A última mudança pede mais um layout, o quinto, e a página é pintada.")
        }
    }
}
