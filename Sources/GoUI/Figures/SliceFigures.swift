import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O cabeçalho da slice, o array por baixo, e o que o `append` faz com os dois.
enum SliceFigures: String, FigureGroup {
    case window = "slice-window"
    case append = "slice-append"
    case growth = "append-growth"
    case shared = "shared-append"

    var body: some View {
        switch self {
        case .window: SliceWindowFigure()
        case .append: SliceAppendFigure()
        case .growth: AppendGrowthFigure()
        case .shared: SharedAppendFigure()
        }
    }
}

// MARK: - append, um de cada vez

private struct SliceAppendFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @State private var pressed = 0

    private static let last = 12
    private static let cell: CGFloat = 25
    private static let left: CGFloat = 44

    private var count: Int { min(photographed ?? pressed, Self.last) }

    private func slice(_ count: Int) -> GrowingSlice {
        var slice = GrowingSlice(capacity: 3)
        for _ in 0..<count { slice.append() }
        return slice
    }

    var body: some View {
        let slice = slice(count)
        VStack(spacing: 14) {
            FittedSketch(sketch: sketch, size: CGSize(width: 346, height: 190), spoken: spoken(slice))
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("array swaps", "trocas de array"), value: "\(slice.moves)", tint: GoInk.pointer)
                ValueChip(name: lang.t("elements copied", "elementos copiados"), value: "\(slice.copied)", tint: GoInk.value)
            }
            FigureNote(note(count), reserving: (0...Self.last).map(note), lines: .center).frame(maxWidth: 520)
            HStack(spacing: 10) {
                Button { pressed = min(pressed + 1, Self.last) } label: {
                    Text(verbatim: "s = append(s, \(min(count + 1, Self.last)))").monospaced().monospacedDigit()
                }
                .disabled(count == Self.last)
                Button(lang.t("Start over", "Recomeçar")) { pressed = 0 }.disabled(count == 0)
            }
        }
        .glides(pressed)
    }

    private func note(_ count: Int) -> String {
        guard count > 0 else {
            return lang.t("`s := make([]int, 0, 3)`: a header with length 0, over an array with three free places.",
                          "`s := make([]int, 0, 3)`: um cabeçalho com comprimento 0, sobre um array com três lugares livres.")
        }
        let before = slice(count - 1), now = slice(count)
        if now.moves > before.moves {
            return lang.t("It didn't fit. A new array of \(now.capacity), \(lang.many(before.count, "element", "elements", "elemento copiado", "elementos copiados")) copied, and the header points to it. The old one waits for the collector.",
                          "Não cabia. Um array novo de \(now.capacity), \(lang.many(before.count, "element", "elements", "elemento copiado", "elementos copiados")), e o cabeçalho aponta para ele. O velho espera o coletor.")
        }
        if count == Self.last {
            return lang.t("Full again. The next one would go to an array of \(GrowingSlice.capacity(after: now.capacity)).",
                          "Cheio de novo. O próximo iria para um array de \(GrowingSlice.capacity(after: now.capacity)).")
        }
        return lang.t("It fit: one place filled and `len` went up. Nothing was copied.", "Coube: um lugar preenchido, e o `len` subiu. Nada foi copiado.")
    }

    private var sketch: Sketch {
        let now = slice(count), before = count > 0 ? slice(count - 1) : now
        let moved = now.moves > before.moves
        var sketch = Sketch()
        let row = now.moves % 2
        func y(_ row: Int) -> CGFloat { row == 0 ? 92 : 156 }

        // O cabeçalho.
        sketch.labels.append(.init(id: "s", text: "s", at: CGPoint(x: 10, y: 33), anchor: .center, tint: GoInk.function, size: 14, strong: true, mono: true))
        sketch.boxes.append(.init(id: "header", rect: CGRect(x: 24, y: 0, width: 190, height: 56)))
        for (i, field) in [("ptr", "", moved), ("len", "\(now.count)", count > 0), ("cap", "\(now.capacity)", moved)].enumerated() {
            let x = 32 + CGFloat(i) * 59
            sketch.labels.append(.init(id: "name-\(field.0)", text: field.0, at: CGPoint(x: x + 28, y: 11), anchor: .center, size: 11, mono: true))
            sketch.cells.append(.init(id: field.0, text: field.1, rect: CGRect(x: x, y: 20, width: 56, height: 28), tint: i == 0 ? GoInk.pointer : GoInk.value, look: field.2 ? .lit : .plain))
        }
        sketch.wires.append(.init(id: "ptr", from: CGPoint(x: 38, y: 34), to: CGPoint(x: Self.left - 3, y: y(row) + 14), look: moved ? .lit : .plain, bend: .drop, tail: true))

        // O array de agora, e o que acabou de ser abandonado.
        sketch.labels.append(.init(id: "size-\(now.moves)", text: lang.t("array of \(now.capacity)", "array de \(now.capacity)"), at: CGPoint(x: Self.left, y: y(row) - 16), size: 11))
        for i in 0..<now.capacity {
            let rect = CGRect(x: Self.left + CGFloat(i) * Self.cell, y: y(row), width: Self.cell - 2, height: 28)
            sketch.cells.append(.init(id: "place-\(now.moves)-\(i)", text: "", rect: rect, look: .hollow))
            guard i < now.count else { continue }
            sketch.cells.append(.init(id: "value-\(i)", text: "\(i + 1)", rect: rect, look: i == count - 1 ? .lit : .plain, delay: moved && i < before.count ? Double(i) * 0.12 : 0))
        }
        if moved {
            sketch.labels.append(.init(id: "old", text: lang.t("old array, waiting for the collector", "array velho, à espera do coletor"), at: CGPoint(x: Self.left, y: y(1 - row) - 16), tint: Theme.tertiary, size: 11))
            for i in 0..<before.count {
                sketch.cells.insert(.init(id: "old-\(before.moves)-\(i)", text: "\(i + 1)", rect: CGRect(x: Self.left + CGFloat(i) * Self.cell, y: y(1 - row), width: Self.cell - 2, height: 28), look: .lost), at: 0)
            }
        }
        return sketch
    }

    private func spoken(_ slice: GrowingSlice) -> String {
        lang.t("Slice s: length \(slice.count), capacity \(slice.capacity). \(lang.many(slice.moves, "array swap", "array swaps", "troca de array", "trocas de array")), \(lang.many(slice.copied, "element copied", "elements copied", "elemento copiado", "elementos copiados")).",
               "Slice s: comprimento \(slice.count), capacidade \(slice.capacity). \(lang.many(slice.moves, "array swap", "array swaps", "troca de array", "trocas de array")), \(lang.many(slice.copied, "element copied", "elements copied", "elemento copiado", "elementos copiados")).")
    }
}

// MARK: - Dois append na mesma base

private struct SharedAppendFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var base = SharedAppend.room

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Base", "Base"), selection: $base, options: [
                (.room, lang.t("room to spare", "sobra lugar")),
                (.full, lang.t("full", "cheia")),
                (.capped, lang.t("capacity cut", "capacidade cortada")),
            ])
            FigureSteps(notes: notes) { step in
                SketchStage(program: base.program.code, line: step + 1, sketch: sketch(step), size: CGSize(width: 340, height: 152),
                            spoken: notes[step], output: step == 3 ? base.program.output : "", outputs: [base.program.output])
            }
            .id(base)
        }
    }

    private var notes: [String] {
        switch base {
        case .room: [
            lang.t("`base` shows three places of an array of five.", "`base` mostra três lugares de um array de cinco."),
            lang.t("There is room: `append` writes 4 in the fourth place and returns a slice over the **same** array.",
                   "Cabe: o `append` escreve 4 no quarto lugar e devolve uma slice sobre o **mesmo** array."),
            lang.t("`base` still has length 3, so the second `append` finds the same place free, and writes 9 over the 4.",
                   "`base` continua com comprimento 3: o segundo `append` acha o mesmo lugar livre, e escreve 9 por cima do 4."),
            lang.t("`a[3]` and `b[3]` are the same place in memory. The 4 is gone.", "`a[3]` e `b[3]` são o mesmo lugar da memória. O 4 sumiu."),
        ]
        case .full: [
            lang.t("`base` shows the whole array: length 3, capacity 3.", "`base` mostra o array inteiro: comprimento 3, capacidade 3."),
            lang.t("There is no room: `append` copies the three to a new array of six, and `a` points to it.",
                   "Não cabe: o `append` copia os três para um array novo de seis, e `a` aponta para ele."),
            lang.t("`base` is still full, so `b` gets an array of its own too.", "`base` continua cheia, e `b` também ganha um array só dele."),
            lang.t("Three arrays, and nobody writes over anybody.", "Três arrays, e ninguém escreve por cima de ninguém."),
        ]
        case .capped: [
            lang.t("The same array of five, with two places to spare.", "O mesmo array de cinco, com dois lugares sobrando."),
            lang.t("`base[:3:3]` has capacity 3: for this `append`, the spare places don't exist, and it copies.",
                   "`base[:3:3]` tem capacidade 3: para este `append` as sobras não existem, e ele copia."),
            lang.t("The same for `b`. The array of `base` stays as it was.", "O mesmo com `b`. O array de `base` fica como estava."),
            lang.t("Each one with its own array, as if `base` were full.", "Cada um com o seu array, como se `base` estivesse cheia."),
        ]
        }
    }

    private func sketch(_ step: Int) -> Sketch {
        var sketch = Sketch()
        let cell: CGFloat = 26, left: CGFloat = 178
        func header(_ name: String, _ row: Int, len: Int, cap: Int, target: CGFloat, look: Sketch.Look) {
            let y = 10 + CGFloat(row) * 54
            sketch.labels.append(.init(id: name, text: name, at: CGPoint(x: 0, y: y + 14), anchor: .leading, tint: GoInk.function, size: 13, strong: true, mono: true))
            sketch.boxes.append(.init(id: "box-\(name)", rect: CGRect(x: 38, y: y - 4, width: 104, height: 36), look: look == .lit ? .lit : .plain))
            for (i, field) in [("len", len), ("cap", cap)].enumerated() {
                sketch.labels.append(.init(id: "\(name)-\(field.0)", text: "\(field.0) \(field.1)", at: CGPoint(x: 65 + CGFloat(i) * 50, y: y + 14), anchor: .center, tint: Theme.text, size: 12, mono: true))
            }
            sketch.wires.append(.init(id: "wire-\(name)", from: CGPoint(x: 142, y: y + 14), to: CGPoint(x: left - 3, y: target), look: look, bend: .across))
        }
        func array(_ id: String, _ row: Int, _ values: [Int], places: Int, lit: Int? = nil, wrong: Int? = nil) {
            let y = 10 + CGFloat(row) * 54
            for i in 0..<places {
                let filled = i < values.count
                sketch.cells.append(.init(id: "\(id)-\(i)", text: filled ? "\(values[i])" : "", rect: CGRect(x: left + CGFloat(i) * cell, y: y, width: cell - 2, height: 28),
                                          look: i == wrong ? .wrong : i == lit ? .lit : filled ? .plain : .hollow))
            }
        }
        let middle: (Int) -> CGFloat = { 24 + CGFloat($0) * 54 }
        let shares = base.shares
        // O array da base: numa partilha, é nele que os dois escrevem.
        let shown = shares ? base.base + (step == 0 ? [] : [step == 1 ? 4 : 9]) : base.base
        array("base", 0, shown, places: base.baseCapacity, lit: shares && step > 0 && step < 3 ? 3 : nil, wrong: shares && step == 3 ? 3 : nil)
        header("base", 0, len: 3, cap: base.baseCapacity, target: middle(0), look: step == 0 ? .lit : .plain)
        for (name, row, value) in [("a", 1, 4), ("b", 2, 9)] where step >= row {
            if !shares { array(name, row, base.base + [value], places: 6, lit: step == row ? 3 : nil) }
            header(name, row, len: 4, cap: shares ? 5 : 6, target: shares ? middle(0) : middle(row), look: step == row ? .lit : .plain)
        }
        return sketch
    }
}

// MARK: - A janela

private struct SliceWindowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var window = SliceWindow(start: 2, end: 5, again: 6)
    @State private var capped = false
    @State private var limit = 6

    private var shown: SliceWindow {
        var window = window
        window.limit = capped ? max(limit, window.end) : nil
        return window
    }

    var body: some View {
        let window = shown
        VStack(spacing: 14) {
            MeasuredWidth { width in
                WindowBoard(window: window, side: min(width / 8.6, 44 * scale.figureScale), move: move)
            }
            GoSnippet(code: "s := \(lang.t("letters", "letras"))[\(window.start):\(window.end)\(window.limit.map { ":\($0)" } ?? "")]")
            Toggle(isOn: $capped) { Text(lang.t("cut the capacity with a third number", "cortar a capacidade com um terceiro número")) }
                .toggleStyle(.namedSwitch)
                .controlSize(.small)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            GoKnob(label: lang.t("slice it again, up to", "fatiar de novo, até"), value: $window.again, range: 0...8, tint: GoInk.pointer)
            HStack(spacing: 10) {
                GoSnippet(code: "s[:\(window.again)]")
                switch window.reslice {
                case .success(let text): FigureNote(lang.t("shows `\"\(text)\"`", "mostra `\"\(text)\"`"), color: Theme.text)
                case .failure(let panic): FigureNote("panic: \(panic.message)", color: Theme.fail)
                }
            }
            .frame(minHeight: 40 * scale.figureScale)
        }
        .glides(window, over: 0.2)
    }

    private func move(_ handle: WindowBoard.Handle, to place: Int) {
        switch handle {
        case .start: window.start = min(max(place, 0), window.end)
        case .end:
            window.end = min(max(place, window.start), capped ? shown.limit ?? 8 : 8)
        case .limit: limit = min(max(place, window.end), 8)
        }
    }
}

/// O array de oito letras com as alças da fatia: a janela acesa, a capacidade embaixo, e as casas que
/// `s[:n]` alcança.
private struct WindowBoard: View {
    enum Handle: String, CaseIterable { case start = "i", end = "j", limit = "k" }

    @Environment(\.appLanguage) private var lang
    let window: SliceWindow
    let side: CGFloat
    let move: (Handle, Int) -> Void

    private var margin: CGFloat { side * 0.3 }
    private var top: CGFloat { 30 }
    private var bottom: CGFloat { top + side + 6 }

    var body: some View {
        let capacityEnd = window.limit ?? 8
        PinBoard(size: CGSize(width: side * 8 + margin * 2, height: bottom + 60)) {
            ForEach(0..<8, id: \.self) { i in
                let inside = i >= window.start && i < window.end
                let reachable = i >= window.start && i < capacityEnd
                let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                Text(String(SliceWindow.letters[i]))
                    .font(.system(size: max(side * 0.42, Theme.minimumSize), weight: inside ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(inside ? Theme.text : reachable ? Theme.secondary : Theme.tertiary)
                    .frame(width: side - 3, height: side)
                    .background((inside ? GoInk.value : GoInk.pointer).opacity(inside ? 0.3 : reachable ? 0.08 : 0), in: shape)
                    .overlay(shape.strokeBorder((inside ? GoInk.value : reachable ? GoInk.pointer : Theme.tertiary).opacity(inside ? 1 : 0.5),
                                                style: StrokeStyle(lineWidth: inside ? 1.5 : 1, dash: reachable ? [] : [4, 3])))
                    .pinned(CGPoint(x: x(i) + 1.5, y: top))
            }
            span(window.start, window.end, "len \(window.length)", GoInk.value, y: bottom)
            span(window.start, capacityEnd, "cap \(window.capacity)", GoInk.pointer, y: bottom + 28)
            handle(.start, at: window.start)
            handle(.end, at: window.end)
            if let limit = window.limit { handle(.limit, at: limit) }
        }
        .coordinateSpace(.named("window"))
    }

    private func x(_ place: Int) -> CGFloat { margin + CGFloat(place) * side }

    /// Uma régua embaixo do array, do começo da janela até onde a medida vai.
    @ViewBuilder private func span(_ from: Int, _ to: Int, _ text: String, _ tint: Color, y: CGFloat) -> some View {
        let width = max(CGFloat(to - from) * side - 3, 2)
        Capsule().fill(tint).frame(width: width, height: 4).pinned(CGPoint(x: x(from) + 1.5, y: y))
        Text(verbatim: text)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .fixedSize()
            .pinned(CGPoint(x: min(max(x(from) + width / 2, margin + 24), x(8) - 24), y: y + 6), .top)
    }

    /// `i` e `j` pendem do alto; quando se encontram, a `k` desce para não cobrir a `j`.
    private func handle(_ handle: Handle, at place: Int) -> some View {
        let tint = handle == .limit ? GoInk.pointer : GoInk.value
        return VStack(spacing: 0) {
            Text(verbatim: handle.rawValue)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.panel)
                .frame(width: 20, height: 20)
                .background(tint, in: Circle())
            Rectangle().fill(tint).frame(width: 2, height: side + 10)
        }
        .frame(width: 26)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("window")).onChanged { drag in
            move(handle, Int(((drag.location.x - margin) / side).rounded()))
        })
        .pinned(CGPoint(x: x(place) + shift(handle), y: 0), .top)
        .accessibilityElement()
        .accessibilityLabel(lang.t("edge \(handle.rawValue)", "borda \(handle.rawValue)"))
        .accessibilityValue("\(place)")
        .accessibilityAdjustableAction { move(handle, place + ($0 == .increment ? 1 : -1)) }
    }

    /// Duas alças no mesmo lugar se afastam o bastante para pegar cada uma.
    private func shift(_ handle: Handle) -> CGFloat {
        let end = window.end
        switch handle {
        case .start: return window.start == end ? -11 : 0
        case .end: return window.start == end && window.limit == end ? 0 : window.start == end ? 11 : window.limit == end ? -11 : 0
        case .limit: return window.limit == end ? (window.start == end ? 22 : 11) : 0
        }
    }
}

// MARK: - Mil append

private struct AppendGrowthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var count = 1000

    /// A slice depois de cada `append`, de 0 a 3000.
    private static let history: [GrowingSlice] = {
        var slice = GrowingSlice()
        return [slice] + (0..<3000).map { _ in
            slice.append()
            return slice
        }
    }()

    var body: some View {
        let slice = Self.history[count]
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                legend(GoInk.pointer, lang.t("capacity", "capacidade"))
                legend(GoInk.value, lang.t("length", "comprimento"))
                legend(GoInk.now, lang.t("array swap", "troca de array"))
            }
            MeasuredWidth { width in
                GrowthPlot(history: Self.history, count: count)
                    .frame(width: min(width, 620), height: 230 * scale.figureScale)
            }
            GoKnob(label: lang.t("appends", "chamadas de append"), value: $count, range: 0...3000, text: lang.number(count))
            FlowLayout(spacing: 8) {
                ValueChip(name: "cap", value: lang.number(slice.capacity), tint: GoInk.pointer)
                ValueChip(name: lang.t("array swaps", "trocas de array"), value: "\(slice.moves)", tint: GoInk.now)
                ValueChip(name: lang.t("elements copied", "elementos copiados"), value: lang.number(slice.copied), tint: GoInk.value)
                ValueChip(name: lang.t("copies per element", "cópias por elemento"), value: count == 0 ? "0" : lang.decimal(Double(slice.copied) / Double(count), 2), tint: GoInk.value)
            }
        }
    }

    private func legend(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 10, height: 10)
            Text(verbatim: text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.text).fixedSize()
        }
    }
}

/// A escada da capacidade por cima da reta do comprimento: o que sobra entre as duas é lugar livre.
private struct GrowthPlot: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let history: [GrowingSlice]
    let count: Int

    private static let top = 3600.0

    var body: some View {
        GeometryReader { box in
            let plot = CGRect(x: 44, y: 8, width: box.size.width - 56, height: box.size.height - 32)
            let x = { (n: Int) in plot.minX + plot.width * CGFloat(n) / 3000 }
            let y = { (n: Int) in plot.maxY - plot.height * CGFloat(Double(n) / Self.top) }
            ZStack(alignment: .topLeading) {
                ForEach([0, 1000, 2000, 3000], id: \.self) { mark in
                    Path { $0.move(to: CGPoint(x: plot.minX, y: y(mark))); $0.addLine(to: CGPoint(x: plot.maxX, y: y(mark))) }
                        .stroke(Theme.hairline)
                    label(lang.number(mark)).position(x: 20, y: y(mark))
                    label(lang.number(mark)).position(x: min(x(mark), plot.maxX - 8), y: plot.maxY + 14)
                }
                stairs(to: 3000, x, y).stroke(GoInk.pointer.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                spare(x, y).fill(GoInk.pointer.opacity(0.14))
                Path { path in
                    path.move(to: CGPoint(x: x(0), y: y(0)))
                    path.addLine(to: CGPoint(x: x(count), y: y(count)))
                    path.addLine(to: CGPoint(x: x(count), y: y(0)))
                    path.closeSubpath()
                }
                .fill(GoInk.value.opacity(0.3))
                stairs(to: count, x, y).stroke(GoInk.pointer, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                ForEach(swaps, id: \.self) { n in
                    Circle().fill(n <= count ? GoInk.now : Theme.tertiary.opacity(0.5))
                        .frame(width: 6, height: 6)
                        .position(x: x(n), y: y(history[n].capacity))
                }
                Path { $0.move(to: CGPoint(x: x(count), y: plot.minY)); $0.addLine(to: CGPoint(x: x(count), y: plot.maxY)) }
                    .stroke(Theme.text.opacity(0.6), lineWidth: 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Capacity in steps above the length, up to \(lang.many(count, "append", "appends", "append", "appends")): \(lang.number(history[count].capacity)).",
                                   "A capacidade em degraus acima do comprimento, até \(lang.many(count, "append", "appends", "append", "appends")): \(lang.number(history[count].capacity))."))
    }

    private var swaps: [Int] { history.indices.dropFirst().filter { history[$0].moves > history[$0 - 1].moves } }

    private func stairs(to last: Int, _ x: (Int) -> CGFloat, _ y: (Int) -> CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: x(0), y: y(0)))
            for n in history.indices.dropFirst() where n <= last && history[n].capacity != history[n - 1].capacity {
                path.addLine(to: CGPoint(x: x(n), y: y(history[n - 1].capacity)))
                path.addLine(to: CGPoint(x: x(n), y: y(history[n].capacity)))
            }
            path.addLine(to: CGPoint(x: x(last), y: y(history[last].capacity)))
        }
    }

    private func spare(_ x: (Int) -> CGFloat, _ y: (Int) -> CGFloat) -> Path {
        var path = stairs(to: count, x, y)
        path.addLine(to: CGPoint(x: x(count), y: y(count)))
        path.addLine(to: CGPoint(x: x(0), y: y(0)))
        path.closeSubpath()
        return path
    }

    private func label(_ text: String) -> some View {
        Text(verbatim: text).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit()).foregroundStyle(Theme.secondary).fixedSize()
    }
}
