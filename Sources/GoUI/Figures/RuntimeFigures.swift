import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// The garbage collector: what it reaches, and when it runs.
enum RuntimeFigures: String, FigureGroup {
    case gcMarkSweep = "gc-mark-sweep"
    case gcPacing = "gc-pacing"

    var body: some View {
        switch self {
        case .gcMarkSweep: MarkSweepFigure()
        case .gcPacing: PacingFigure()
        }
    }
}

// MARK: Mark and sweep

private struct MarkSweepFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var cuts: Set<HeapSketch.Cut> = []

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                toggle(.global, "cache = nil")
                toggle(.field, "a.next = nil")
            }
            .figureControls()
            MarkSweepSteps(sketch: HeapSketch(cuts: cuts)).id(cuts)
        }
    }

    private func toggle(_ cut: HeapSketch.Cut, _ code: String) -> some View {
        Toggle(isOn: Binding(get: { cuts.contains(cut) }, set: { if $0 { cuts.insert(cut) } else { cuts.remove(cut) } })) {
            Text(verbatim: code).font(.system(size: 12, weight: .medium, design: .monospaced))
        }
        .toggleStyle(.button)
        .accessibilityLabel(cut == .global ? lang.t("Clear the variable cache", "Limpar a variável cache") : lang.t("Cut the arrow from A to B", "Cortar a seta de A para B"))
    }
}

private struct MarkSweepSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: HeapSketch

    /// The center of each object, in fractions of the drawing.
    private static let places: [CGPoint] = [
        .init(x: 0.33, y: 0.24), .init(x: 0.49, y: 0.09), .init(x: 0.65, y: 0.24), .init(x: 0.49, y: 0.4),
        .init(x: 0.33, y: 0.76), .init(x: 0.49, y: 0.64), .init(x: 0.49, y: 0.92),
        .init(x: 0.7, y: 0.76), .init(x: 0.88, y: 0.76), .init(x: 0.85, y: 0.24),
    ]

    private static func rootPlace(_ root: HeapSketch.Root) -> CGPoint { CGPoint(x: 0.1, y: root == .stack ? 0.24 : 0.76) }

    var body: some View {
        let steps = sketch.steps
        FigureSteps(notes: steps.indices.map { note($0, steps) }, pace: .milliseconds(1100)) { index in
            VStack(spacing: 12) {
                drawing(steps[index], index: index)
                legend(steps[index])
            }
        }
    }

    private func drawing(_ step: HeapSketch.Step, index: Int) -> some View {
        let s = scale.figureScale, side = 34 * s
        return GeometryReader { box in
            let rootSize = CGSize(width: min(box.size.width * 0.19, 104 * s), height: 46 * s)
            ZStack {
                ForEach(HeapSketch.Root.allCases, id: \.self) { root in
                    if let target = sketch.roots.first(where: { $0.root == root })?.target {
                        let from = point(Self.rootPlace(root), box.size), to = point(Self.places[target], box.size)
                        arrow(from: boxEdge(from, rootSize, toward: to, gap: 1), to: circleEdge(to, side, toward: from), lit: index == 1)
                    }
                    rootBox(root).frame(width: rootSize.width, height: rootSize.height).position(point(Self.rootPlace(root), box.size))
                }
                ForEach(sketch.edges.indices, id: \.self) { index in
                    let edge = sketch.edges[index]
                    let shift = twin(edge) ? 5 * s : 0
                    let from = point(Self.places[edge.from], box.size), to = point(Self.places[edge.to], box.size)
                    let dead = step.colors[edge.from] == .freed
                    arrow(from: circleEdge(from, side, toward: to, shift: shift), to: circleEdge(to, side, toward: from, shift: -shift), lit: step.scanning == edge.from)
                        .opacity(dead ? 0.15 : 1)
                }
                ForEach(HeapSketch.names.indices, id: \.self) { object in
                    circle(object, step: step, side: side).position(point(Self.places[object], box.size))
                }
            }
        }
        .frame(maxWidth: 560 * s)
        .frame(height: 250 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Ten objects on the heap and two roots", "Dez objetos no heap e duas raízes"))
        .accessibilityValue(HeapSketch.names.indices.map { "\(HeapSketch.names[$0]): \(word(step.colors[$0]))" }.joined(separator: ", "))
    }

    private func point(_ place: CGPoint, _ size: CGSize) -> CGPoint { CGPoint(x: place.x * size.width, y: place.y * size.height) }

    /// Two arrows between the same objects run side by side.
    private func twin(_ edge: (from: Int, to: Int)) -> Bool { sketch.edges.contains { $0.from == edge.to && $0.to == edge.from } }

    private func circleEdge(_ center: CGPoint, _ side: CGFloat, toward other: CGPoint, shift: CGFloat = 0) -> CGPoint {
        let angle = atan2(other.y - center.y, other.x - center.x), reach = side / 2 + 3
        return CGPoint(x: center.x + cos(angle) * reach - sin(angle) * shift, y: center.y + sin(angle) * reach + cos(angle) * shift)
    }

    private func arrow(from: CGPoint, to: CGPoint, lit: Bool) -> some View {
        StraightArrow(from: from, to: to, head: 6 * scale.figureScale)
            .stroke(lit ? Theme.text : Theme.secondary.opacity(0.7), style: StrokeStyle(lineWidth: lit ? 2.4 : 1.4, lineCap: .round))
    }

    private func rootBox(_ root: HeapSketch.Root) -> some View {
        let empty = root == .global && sketch.cuts.contains(.global)
        return VStack(spacing: 1) {
            Text(root == .stack ? lang.t("stack", "pilha") : "global")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(verbatim: root == .stack ? "a" : empty ? "nil" : "cache")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(empty ? Theme.secondary : TokenPalette.identifier)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .tintedBox(TokenPalette.identifier, lit: !empty, dashed: empty)
    }

    /// Actual white, gray and black, in light and dark: they are the names the text uses.
    private func fill(_ color: HeapSketch.Color) -> Color {
        switch color {
        case .white: Color(white: 1)
        case .gray: Color(white: 0.62)
        case .black: Color(white: 0.08)
        case .freed: .clear
        }
    }

    private func ink(_ color: HeapSketch.Color) -> Color {
        switch color {
        case .white, .gray: Color(white: 0.08)
        case .black: Color(white: 1)
        case .freed: Theme.secondary
        }
    }

    private func word(_ color: HeapSketch.Color) -> String {
        switch color {
        case .white: lang.t("not reached", "não alcançado")
        case .gray: lang.t("reached, arrows to follow", "alcançado, setas por seguir")
        case .black: lang.t("done", "percorrido")
        case .freed: lang.t("freed", "liberado")
        }
    }

    private func circle(_ object: Int, step: HeapSketch.Step, side: CGFloat) -> some View {
        let color = step.colors[object]
        return Text(verbatim: HeapSketch.names[object])
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(ink(color))
            .strikethrough(color == .freed)
            .frame(width: side, height: side)
            .background { Circle().fill(fill(color)) }
            .overlay { Circle().strokeBorder(Theme.secondary, style: StrokeStyle(lineWidth: 1.4, dash: color == .freed ? [3, 3] : [])) }
            .overlay { if step.scanning == object { Circle().strokeBorder(Theme.text, lineWidth: 2).padding(-4) } }
            .opacity(color == .freed ? 0.55 : 1)
    }

    private func legend(_ step: HeapSketch.Step) -> some View {
        FlowLayout(spacing: 14) {
            ForEach(Array([HeapSketch.Color.white, .gray, .black].enumerated()), id: \.offset) { index, color in
                let count = step.colors.count { $0 == color || (color == .white && $0 == .freed) }
                HStack(spacing: 5) {
                    Circle().fill(fill(color)).overlay { Circle().strokeBorder(Theme.secondary, lineWidth: 1.2) }
                        .frame(width: 11 * scale.figureScale, height: 11 * scale.figureScale)
                    Text([lang.t("white", "branco"), lang.t("gray", "cinza"), lang.t("black", "preto")][index] + ": " + word(color == .white && step.sweeping ? .freed : color))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    Text(verbatim: "\(count)")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.text)
                        .contentTransition(.numericText())
                }
                .fixedSize()
            }
        }
        .accessibilityHidden(true)
    }

    private func list(_ objects: [Int]) -> String {
        let names = objects.map { "`\(HeapSketch.names[$0])`" }
        guard names.count > 1 else { return names.first ?? "" }
        return names.dropLast().joined(separator: ", ") + lang.t(" and ", " e ") + names.last!
    }

    private func note(_ index: Int, _ steps: [HeapSketch.Step]) -> String {
        let step = steps[index]
        if index == 0 {
            return lang.t("The collector doesn't know who is in use. At the start, every object is white.", "O coletor não sabe quem está em uso. No começo, todo objeto é branco.")
        }
        if index == 1 {
            let reached = list(sketch.roots.map(\.target))
            return sketch.roots.count > 1
                ? lang.t("It starts from the roots, which the program can use directly: the variables on the stacks and the global ones. \(reached) turn gray.", "Ele parte das raízes, o que o programa alcança direto: as variáveis das pilhas e as globais. \(reached) ficam cinza.")
                : lang.t("It starts from the roots. `cache` is `nil` and leads nowhere: only \(reached) turns gray.", "Ele parte das raízes. O `cache` é `nil` e não leva a lugar nenhum: só o \(reached) fica cinza.")
        }
        if let object = step.scanning {
            let name = "`\(HeapSketch.names[object])`"
            let new = step.colors.indices.filter { step.colors[$0] != .white && steps[index - 1].colors[$0] == .white }
            if !new.isEmpty {
                return lang.t("It follows the arrows from \(name) and reaches \(list(new)). \(name) has nothing left to follow and turns black.", "Ele segue as setas de \(name) e alcança \(list(new)). O \(name) não tem mais o que seguir e fica preto.")
            }
            return sketch.edges.contains { $0.from == object }
                ? lang.t("\(name) only points to objects already reached. It turns black.", "O \(name) só aponta para quem já foi alcançado. Fica preto.")
                : lang.t("\(name) points to nobody. It turns black.", "O \(name) não aponta para ninguém. Fica preto.")
        }
        return lang.t("No gray left: the white ones are garbage, and their slots are free. `H` and `I` point to each other, but nobody gets to them. `J` points to a live object, and that doesn't save it.",
                      "Acabaram os cinzas: os brancos são lixo, e as casas deles ficam livres. `H` e `I` apontam um para o outro, mas ninguém chega neles. O `J` aponta para um objeto vivo, e isso não o salva.")
    }
}

// MARK: The pacing

private struct PacingFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var gogc = 100
    @State private var live = 16
    @State private var limit: Int?

    /// The top of the chart, in MB: the target for 24 MB live with `GOGC` 200.
    private static let top = 80.0

    var body: some View {
        let pace = PaceSketch(live: live, gogc: gogc, limit: limit)
        VStack(spacing: 14) {
            FlowLayout(spacing: 16) {
                HStack(spacing: 8) {
                    FigureNote("GOGC").fixedSize()
                    FigurePicker(label: "GOGC", selection: $gogc, options: [50, 100, 200].map { ($0, "\($0)") })
                }
                HStack(spacing: 8) {
                    FigureNote("GOMEMLIMIT").fixedSize()
                    FigurePicker(label: "GOMEMLIMIT", selection: $limit, options: [(nil, lang.t("none", "sem")), (40, "40 MB"), (24, "24 MB")])
                }
                StepSlider(label: lang.t("live", "vivo"), value: $live, range: 4...24, text: "\(live) MB", widest: "24 MB")
            }
            .figureControls()
            chart(pace)
            HStack(spacing: 28) {
                CountLabel(value: "\(Int(pace.target.rounded())) MB", name: lang.t("heap at its peak", "heap no pico"))
                CountLabel(value: "\(pace.collections)", name: lang.t("collections", "coletas"), tint: pace.collections > 40 ? Theme.fail : Theme.text)
                CountLabel(value: "\(pace.marked) MB", name: lang.t("marked in total", "marcados no total"), tint: Theme.warn)
            }
            FigureNote(note(pace), reserving: samples.map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: pace)
    }

    private func chart(_ pace: PaceSketch) -> some View {
        let s = scale.figureScale
        return VStack(spacing: 4) {
            GeometryReader { box in
                let y = { (value: Double) in box.size.height * (1 - value / Self.top) }
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Theme.pass.opacity(0.22)).frame(height: box.size.height - y(Double(pace.live))).offset(y: y(Double(pace.live)))
                    Sawtooth(live: Double(pace.live), target: pace.target, top: Self.top, allocated: Double(PaceSketch.allocated), closed: true)
                        .fill(TokenPalette.identifier.opacity(0.18))
                    Sawtooth(live: Double(pace.live), target: pace.target, top: Self.top, allocated: Double(PaceSketch.allocated), closed: false)
                        .stroke(TokenPalette.identifier, style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
                    level(lang.t("target \(Int(pace.target.rounded())) MB", "alvo \(Int(pace.target.rounded())) MB"), tint: Theme.warn, y: y(pace.target))
                    Text(lang.t("live \(pace.live) MB", "vivo \(pace.live) MB"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.pass)
                        .fixedSize()
                        .padding(.leading, 6)
                        .offset(y: box.size.height - 18 * s)
                }
            }
            .frame(height: 190 * s)
            .background(Theme.fill.opacity(0.5))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            Text(lang.t("\(PaceSketch.allocated) MB allocated, from start to finish", "\(PaceSketch.allocated) MB alocados, do começo ao fim"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
        }
        .frame(maxWidth: 560 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Heap over time", "O heap ao longo do tempo"))
        .accessibilityValue(lang.t("rises from \(pace.live) to \(Int(pace.target.rounded())) megabytes and falls, \(lang.many(pace.collections, "time", "times", "vez", "vezes"))", "sobe de \(pace.live) a \(Int(pace.target.rounded())) megabytes e cai, \(lang.many(pace.collections, "time", "times", "vez", "vezes"))"))
    }

    private func level(_ text: String, tint: Color, y: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Line().stroke(tint, style: StrokeStyle(lineWidth: 1.4, dash: [5, 4])).frame(height: 1)
            Text(text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(tint)
                .fixedSize().padding(.leading, 6).padding(.bottom, 3)
        }
        .frame(height: 0, alignment: .bottom)
        .offset(y: y)
    }

    private var samples: [PaceSketch] {
        [.init(live: 24, gogc: 100), .init(live: 24, gogc: 200, limit: 40), .init(live: 24, gogc: 100, limit: 24)]
    }

    private func note(_ pace: PaceSketch) -> String {
        if pace.target < pace.plain {
            return pace.room < 4
                ? lang.t("Almost everything under the limit is live, and the collector runs nonstop. In practice Go caps it at about half of the CPU, and lets memory go past the limit.",
                         "Quase tudo o que cabe no limite está vivo, e o coletor roda sem parar. Na prática o Go o segura em cerca de metade da CPU, e deixa a memória passar do limite.")
                : lang.t("`GOGC` alone would let it reach \(Int(pace.plain.rounded())) MB. The limit also counts the \(PaceSketch.roots) MB of stacks and globals, so the heap stops at \(Int(pace.target.rounded())).",
                         "Só com o `GOGC`, iria até \(Int(pace.plain.rounded())) MB. O limite conta também os \(PaceSketch.roots) MB de pilhas e globais, e por isso o heap para em \(Int(pace.target.rounded())).")
        }
        return lang.t("\(pace.live) live + (\(pace.live) + \(PaceSketch.roots) of stacks and globals) × \(pace.gogc)% = \(Int(pace.target.rounded())) MB. Each collection marks what is live, and never what is dead.",
                      "\(pace.live) vivos + (\(pace.live) + \(PaceSketch.roots) de pilhas e globais) × \(pace.gogc)% = \(Int(pace.target.rounded())) MB. Cada coleta marca o que está vivo, e nunca o que morreu.")
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}

/// The heap rises from live to target, falls back to live, and starts over.
private struct Sawtooth: Shape {
    var live: Double
    var target: Double
    let top: Double
    let allocated: Double
    let closed: Bool

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(live, target) }
        set { (live, target) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        func at(_ time: Double, _ heap: Double) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * time / allocated, y: rect.maxY - rect.height * heap / top)
        }
        let room = max(target - live, 0.5)
        var path = Path(), time = 0.0
        path.move(to: at(0, live))
        while time < allocated {
            let step = min(room, allocated - time)
            time += step
            path.addLine(to: at(time, live + step))
            if step == room { path.addLine(to: at(time, live)) }
        }
        if closed {
            path.addLine(to: at(allocated, live))
            path.closeSubpath()
        }
        return path
    }
}
