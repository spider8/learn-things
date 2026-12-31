import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// The number that goes past the limit and the calculation where the order of the conversion
/// changes the result.
enum NumberFigures: String, FigureGroup {
    case convert = "where-to-convert"
    case wrap = "integer-wrap"

    var body: some View {
        switch self {
        case .convert: WhereToConvertFigure()
        case .wrap: IntegerWrapFigure()
        }
    }
}

// MARK: - Wraparound

private struct IntegerWrapFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var played = WrappingByte(250, signed: false)

    private var number: WrappingByte {
        guard let photographed else { return played }
        var number = photographed == 2 ? WrappingByte(125, signed: true) : WrappingByte(250, signed: false)
        if photographed > 0 { number.add(10) }
        return number
    }

    var body: some View {
        let number = number
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Type", "Tipo"), selection: Binding(get: { number.signed }, set: { played = WrappingByte($0 ? 125 : 250, signed: $0) }), options: [
                (false, "uint8"), (true, "int8"),
            ])
            FittedSketch(sketch: sketch(number), size: CGSize(width: 350, height: 152), spoken: "\(number.value)")
            HStack(spacing: 8) {
                button("-10") { played.add(-10) }
                button("-1") { played.add(-1) }
                button("+1") { played.add(1) }
                button("+10") { played.add(10) }
            }
            VStack(spacing: 5) {
                Text(verbatim: number.sum)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(GoInk.value)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                FigureNote(note(number), reserving: notes, lines: .center).frame(maxWidth: 520)
            }
        }
        .glides(number, over: 0.3)
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(verbatim: title).monospacedDigit().frame(minWidth: 30 * scale.figureScale) }
            .figureControls()
            .buttonStyle(.bordered)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
    }

    private var notes: [String] {
        var up = WrappingByte(250, signed: false), over = WrappingByte(125, signed: true), under = WrappingByte(-120, signed: true)
        up.add(10)
        over.add(10)
        under.add(-10)
        return [WrappingByte(250, signed: false), up, over, under].map(note)
    }

    private func note(_ number: WrappingByte) -> String {
        switch number.event {
        case .none:
            lang.t("Each lit bit adds its weight, and the sum is the number.", "Cada bit aceso soma o seu peso, e a soma é o número.")
        case let .above(exact):
            number.signed
                ? lang.t("\(exact) goes past 127. The first bit lit up, and here it is worth -128: the number falls to \(number.value).",
                         "\(exact) passa de 127. O primeiro bit acendeu, e aqui ele vale -128: o número cai para \(number.value).")
                : lang.t("\(exact) needs a ninth bit, worth 256. It is lost, and \(exact) - 256 = \(number.value) is left.",
                         "\(exact) pede um nono bit, que vale 256. Ele se perde, e sobra \(exact) - 256 = \(number.value).")
        case let .below(exact):
            lang.t("\(exact) goes below \(number.range.lowerBound), and wraps around the other side: \(exact) + 256 = \(number.value).",
                   "\(exact) passa de \(number.range.lowerBound) para baixo, e dá a volta pelo outro lado: \(exact) + 256 = \(number.value).")
        }
    }

    private func sketch(_ number: WrappingByte) -> Sketch {
        var sketch = Sketch()
        let pitch: CGFloat = 38, left: CGFloat = 48
        // The ninth bit, which only appears when the sum sets it.
        let lost = number.carry && number.event != .none
        sketch.cells.append(.init(id: "ninth", text: lost ? "1" : "", rect: CGRect(x: 2, y: 22, width: 34, height: 38), tint: Theme.fail, look: lost ? .wrong : .hollow, size: 17))
        if lost { sketch.labels.append(.init(id: "ninth", text: "256", at: CGPoint(x: 19, y: 10), anchor: .center, tint: Theme.fail, size: 11, mono: true)) }
        for (i, on) in number.digits.enumerated() {
            let x = left + CGFloat(i) * pitch, negative = number.weights[i] < 0
            sketch.cells.append(.init(id: "bit-\(i)", text: on ? "1" : "0", rect: CGRect(x: x, y: 22, width: 34, height: 38), tint: negative ? GoInk.type : GoInk.value, look: on ? .plain : .dim, size: 17))
            sketch.labels.append(.init(id: "weight-\(i)", text: "\(number.weights[i])", at: CGPoint(x: x + 17, y: 10), anchor: .center, tint: negative ? GoInk.type : on ? Theme.text : Theme.tertiary, size: 11, strong: negative, mono: true))
        }
        // The number line, with the part the type reaches.
        func x(_ value: Int) -> CGFloat { 14 + CGFloat(value + 128) / 383 * 322 }
        let y: CGFloat = 112
        sketch.boxes.append(.init(id: "line", rect: CGRect(x: x(-128), y: y, width: x(255) - x(-128), height: 12), look: .dim))
        sketch.boxes.append(.init(id: "range", rect: CGRect(x: x(number.range.lowerBound), y: y, width: x(number.range.upperBound) - x(number.range.lowerBound), height: 12), tint: GoInk.value))
        for mark in [-128, 0, 127, 255] {
            sketch.labels.append(.init(id: "mark-\(mark)", text: "\(mark)", at: CGPoint(x: x(mark), y: y + 26), anchor: .center, tint: number.range.contains(mark) ? Theme.secondary : Theme.tertiary, size: 11, mono: true))
        }
        sketch.wires.append(.init(id: "cursor", from: CGPoint(x: x(number.value), y: y - 14), to: CGPoint(x: x(number.value), y: y + 1), look: .lit))
        sketch.labels.append(.init(id: "value", text: "\(number.value)", at: CGPoint(x: x(number.value), y: y - 24), anchor: .center, tint: GoInk.now, size: 15, strong: true, mono: true))
        return sketch
    }
}

// MARK: - Before or after dividing

private struct WhereToConvertFigure: View {
    @Environment(\.appLanguage) private var lang

    private var notes: [String] {
        [
            lang.t("Both sides start with the same two `int`s.", "Os dois lados começam com os mesmos dois `int`."),
            lang.t("On the left, the division comes first, between integers: 3. On the right, first the conversions.", "À esquerda, a divisão vem primeiro, entre inteiros: 3. À direita, primeiro as conversões."),
            lang.t("Converting the 3 gives 3. The decimal place was lost in the division, before the conversion.", "Converter o 3 dá 3. A casa decimal se perdeu na divisão, antes da conversão."),
        ]
    }

    var body: some View {
        FigureSteps(notes: notes) { step in
            FittedSketch(sketch: sketch(step), size: CGSize(width: 350, height: 222), growth: 1.2, spoken: notes[step])
        }
    }

    private func sketch(_ step: Int) -> Sketch {
        var sketch = Sketch()
        func node(_ id: String, _ text: String, _ type: String, x: CGFloat, y: CGFloat, look: Sketch.Look = .plain) {
            sketch.cells.append(.init(id: id, text: text, rect: CGRect(x: x - 27, y: y, width: 54, height: 30), tint: type == "int" ? GoInk.value : GoInk.function, look: look, size: 15))
            sketch.labels.append(.init(id: id, text: type, at: CGPoint(x: x, y: y + 39), anchor: .center, tint: GoInk.type, size: 11, mono: true))
        }
        func wire(_ id: String, _ from: CGPoint, _ to: CGPoint) { sketch.wires.append(.init(id: id, from: from, to: to, tint: GoInk.spare, bend: from.x == to.x ? .straight : .down)) }
        func label(_ id: String, _ text: String, x: CGFloat, y: CGFloat) { sketch.labels.append(.init(id: id, text: text, at: CGPoint(x: x, y: y), anchor: .center, tint: GoInk.function, size: 12, strong: true, mono: true)) }

        for (side, x) in [CGFloat(0), 180].enumerated() {
            sketch.boxes.append(.init(id: "side-\(side)", rect: CGRect(x: x, y: 0, width: 170, height: 222), look: .plain))
            sketch.labels.append(.init(id: "title-\(side)", text: side == 0 ? lang.t("divide, then convert", "dividir e converter") : lang.t("convert, then divide", "converter e dividir"), at: CGPoint(x: x + 85, y: 13), anchor: .center, tint: Theme.text, size: 12, strong: true))
            node("a-\(side)", "7", "int", x: x + 45, y: 28)
            node("b-\(side)", "2", "int", x: x + 125, y: 28)
        }
        if step >= 1 {
            let look: Sketch.Look = step == 1 ? .lit : .plain
            wire("l-a", CGPoint(x: 45, y: 74), CGPoint(x: 66, y: 95))
            wire("l-b", CGPoint(x: 125, y: 74), CGPoint(x: 104, y: 95))
            node("l-1", "3", "int", x: 85, y: 98, look: look)
            label("l-op", "/", x: 85, y: 84)
            for (id, x) in [("a", CGFloat(225)), ("b", 305)] {
                wire("r-\(id)", CGPoint(x: x, y: 74), CGPoint(x: x, y: 95))
                node("r-\(id)", id == "a" ? "7" : "2", "float64", x: x, y: 98, look: look)
            }
        }
        if step >= 2 {
            wire("l-2", CGPoint(x: 85, y: 144), CGPoint(x: 85, y: 165))
            node("l-2", "3", "float64", x: 85, y: 168, look: .wrong)
            wire("r-2a", CGPoint(x: 225, y: 144), CGPoint(x: 246, y: 165))
            wire("r-2b", CGPoint(x: 305, y: 144), CGPoint(x: 284, y: 165))
            label("r-op", "/", x: 265, y: 154)
            node("r-2", "3.5", "float64", x: 265, y: 168, look: .right)
        }
        return sketch
    }
}
