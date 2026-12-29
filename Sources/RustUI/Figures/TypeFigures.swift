import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Tipos, funções e expressões".
enum TypeFigures: String, FigureGroup {
    case cast = "cast-bits"
    case overflow = "overflow-ring"
    case block = "block-value"

    var body: some View {
        switch self {
        case .cast: CastFigure()
        case .overflow: OverflowFigure()
        case .block: BlockValueFigure()
        }
    }
}

// MARK: - as

/// O que o `as` faz com um número. O teste compara cada conta com a do rustc.
nonisolated enum CastSteps {
    enum Target: String, CaseIterable {
        case u8, i8, u16

        var bits: Int { self == .u16 ? 16 : 8 }

        /// Os bits de baixo de um `i32`, lidos neste tipo.
        func keeping(_ value: Int32) -> Int {
            switch self {
            case .u8: Int(UInt8(truncatingIfNeeded: value))
            case .i8: Int(Int8(truncatingIfNeeded: value))
            case .u16: Int(UInt16(truncatingIfNeeded: value))
            }
        }

        var range: ClosedRange<Int> {
            switch self {
            case .u8: 0...255
            case .i8: -128...127
            case .u16: 0...65_535
            }
        }

        /// Um decimal neste tipo: a parte inteira, parada nos limites. `NaN` vira zero.
        func saturating(_ value: Double) -> Int {
            value.isNaN ? 0 : Int(min(max(value.rounded(.towardZero), Double(range.lowerBound)), Double(range.upperBound)))
        }

        /// Quanto vale o bit na posição `index`, da direita para a esquerda.
        func weight(_ index: Int) -> Int { self == .i8 && index == 7 ? -128 : 1 << index }
    }

    static let integers: [Int32] = [300, 255, 200, -1, -56]
    static let decimals: [Double] = [8.7, 300, -1, .nan]

    static func code(_ value: Double) -> String { value.isNaN ? "f64::NAN" : "\(value)_f64" }
}

private struct CastFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var fromDecimal = false

    var body: some View {
        VStack(spacing: 16) {
            FigurePicker(label: lang.t("From", "De"), selection: $fromDecimal, options: [
                (false, lang.t("from an i32", "de um i32")), (true, lang.t("from an f64", "de um f64")),
            ])
            if fromDecimal { DecimalCast() } else { IntegerCast() }
        }
    }
}

private struct IntegerCast: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var value: Int32 = 300
    @State private var target = CastSteps.Target.u8

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Value", "Valor"), selection: $value, options: CastSteps.integers.map { ($0, "\($0)") })
            FigurePicker(label: lang.t("Type", "Tipo"), selection: $target, options: CastSteps.Target.allCases.map { ($0, "as \($0.rawValue)") })
            WithWidth { board($0) }
                .moves(target)
                .moves(value, .smooth(duration: 0.25))
            HStack(spacing: 10) {
                CodeLabel("\(value)i32 as \(target.rawValue)", size: 14)
                FigureArrow()
                CodeLabel("\(target.keeping(value))", color: survives ? Theme.pass : Theme.fail, size: 17, strong: true).contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private var survives: Bool { target.keeping(value) == Int(value) }
    private func isOn(_ index: Int) -> Bool { UInt32(bitPattern: value) >> UInt32(index) & 1 == 1 }

    // MARK: Os bits

    /// Em cima, os 32 bits do valor. Os que ficam descem, ampliados, para o tipo de destino.
    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let gap = 5 * s
        let small = min((width - gap * 3) / 32, 19 * s), tall = 24 * s
        let whole = small * 32 + gap * 3
        let kept = target.bits
        let big = min(whole / CGFloat(max(kept, 8)), 40 * s)
        let left = (whole - big * CGFloat(kept)) / 2
        let first = 20 * s, second = first + tall + 58 * s
        func x(_ index: Int) -> CGFloat { CGFloat(31 - index) * small + CGFloat(3 - index / 8) * gap }
        return PinBoard(whole, second + big * 0.9 + 22 * s) {
            SmallLabel(lang.t("the 32 bits of \(value)", "os 32 bits de \(value)"), strong: true).pin(0, 0)
            // O feixe que liga os bits que ficam ao lugar deles no tipo de destino.
            Beam(top: x(kept - 1)...x(0) + small, bottom: left...left + big * CGFloat(kept))
                .fill(RustInk.data.opacity(0.13))
                .pin(CGRect(x: 0, y: first + tall, width: whole, height: second - first - tall))
            ForEach(0..<32, id: \.self) { index in
                bit(index, dropped: index >= kept, size: small < 13 ? 10 : 12)
                    .pin(CGRect(x: x(index) + 0.5, y: first, width: small - 1, height: tall))
            }
            SmallLabel(lang.t("thrown away", "jogados fora"), color: Theme.fail, strong: true)
                .pin((x(31) + x(kept) + small) / 2, first + tall + 5 * s, .top)
            ForEach(0..<kept, id: \.self) { index in
                Button { value ^= Int32(bitPattern: 1 << UInt32(index)) } label: { bit(index, dropped: false, size: kept > 8 ? 12 : 16).contentShape(.rect) }
                    .buttonStyle(.plain)
                    .help(lang.t("Flip this bit", "Virar este bit"))
                    .accessibilityLabel(lang.t("Bit worth \(target.weight(index)): \(isOn(index) ? 1 : 0)", "Bit que vale \(target.weight(index)): \(isOn(index) ? 1 : 0)"))
                    .pin(CGRect(x: left + CGFloat(kept - 1 - index) * big + 1, y: second, width: big - 2, height: big * 0.9))
                if kept == 8 {
                    SmallLabel("\(target.weight(index))", color: target.weight(index) < 0 ? RustInk.tag : isOn(index) ? RustInk.data : Theme.tertiary, strong: isOn(index))
                        .pin(left + (CGFloat(kept - 1 - index) + 0.5) * big, second + big * 0.9 + 4 * s, .top)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func bit(_ index: Int, dropped: Bool, size: CGFloat) -> some View {
        let on = isOn(index)
        let sign = target == .i8 && index == 7 && !dropped
        let tint = dropped ? Theme.fail : sign ? RustInk.tag : RustInk.data
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        return ZStack {
            shape.fill(tint.opacity(on ? (dropped ? 0.2 : 0.3) : 0.05))
            if dropped { Hatching(gap: 5).stroke(Theme.fail.opacity(0.35), lineWidth: 0.8) }
            shape.strokeBorder(tint.opacity(on ? 0.7 : 0.3), lineWidth: 1)
            CodeLabel(on ? "1" : "0", color: on ? Theme.text : Theme.tertiary, size: size, strong: on)
        }
        .clipShape(shape)
    }

    // MARK: A leitura

    /// A soma dos bits ligados, com o peso de cada um.
    private var sum: String {
        let terms = (0..<target.bits).reversed().filter(isOn).map { target.weight($0) }
        guard terms.count <= 9, let first = terms.first else { return "" }
        guard terms.count > 1 else { return "" }
        return terms.dropFirst().reduce("\(first)") { $0 + " + \($1)" } + " = \(target.keeping(value))"
    }

    private var note: String {
        let sum = sum.isEmpty ? "" : " `\(sum)`."
        let result = target.keeping(value)
        if result == Int(value) {
            return lang.t("The \(target.bits) low bits read as `\(target.rawValue)` give back the same number: nothing was lost.",
                          "Os \(target.bits) bits de baixo, lidos como `\(target.rawValue)`, dão o mesmo número: nada se perdeu.") + sum
        }
        if target == .i8, isOn(7) {
            return lang.t("In an `i8`, the leftmost bit is worth −128 instead of 128, and the same bits read as another number.",
                          "Num `i8`, o bit da esquerda vale −128 em vez de 128, e os mesmos bits se leem como outro número.") + sum
        }
        if value < 0 {
            return lang.t("A negative number has its high bits on. Without the sign, the bits that stayed read as a positive one.",
                          "Um número negativo tem os bits de cima ligados. Sem o sinal, os que ficaram se leem como um positivo.") + sum
        }
        return lang.t("The 1s that were up there are gone, and nobody warns you.", "Os 1 que estavam lá em cima se perderam, e ninguém avisa.") + sum
    }

    private var notes: [String] {
        let full = " `-128 + 64 + 32 + 16 + 8 + 4 + 2 + 1 = -1`."
        return [
            lang.t("In an `i8`, the leftmost bit is worth −128 instead of 128, and the same bits read as another number.",
                   "Num `i8`, o bit da esquerda vale −128 em vez de 128, e os mesmos bits se leem como outro número.") + full,
            lang.t("A negative number has its high bits on. Without the sign, the bits that stayed read as a positive one.",
                   "Um número negativo tem os bits de cima ligados. Sem o sinal, os que ficaram se leem como um positivo.") + full,
        ]
    }
}

/// Um feixe que abre ou fecha de cima para baixo.
private struct Beam: Shape {
    var top: ClosedRange<CGFloat>
    var bottom: ClosedRange<CGFloat>

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(top.lowerBound, top.upperBound), .init(bottom.lowerBound, bottom.upperBound)) }
        set {
            top = min(newValue.first.first, newValue.first.second)...max(newValue.first.first, newValue.first.second)
            bottom = min(newValue.second.first, newValue.second.second)...max(newValue.second.first, newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: top.lowerBound, y: rect.minY))
            path.addLine(to: CGPoint(x: top.upperBound, y: rect.minY))
            path.addLine(to: CGPoint(x: bottom.upperBound, y: rect.maxY))
            path.addLine(to: CGPoint(x: bottom.lowerBound, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

private struct DecimalCast: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var chosen = 1
    @State private var target = CastSteps.Target.u8

    private var value: Double { CastSteps.decimals[chosen] }

    var body: some View {
        let result = target.saturating(value)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Value", "Valor"), selection: $chosen, options: CastSteps.decimals.enumerated().map { ($0.offset, name($0.element)) })
            FigurePicker(label: lang.t("Type", "Tipo"), selection: $target, options: [(.u8, "as u8"), (.i8, "as i8")])
            WithWidth { board(min($0, 620 * scale.figureScale), result: result) }
                .moves(chosen)
                .moves(target)
            HStack(spacing: 10) {
                CodeLabel("\(name(value)) as \(target.rawValue)", size: 14)
                FigureArrow()
                CodeLabel("\(result)", color: Double(result) == value ? Theme.pass : Theme.fail, size: 17, strong: true).contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func name(_ value: Double) -> String { value.isNaN ? "NaN" : "\(value)" }

    /// A reta do tipo: quem cai fora anda até o limite.
    private func board(_ width: CGFloat, result: Int) -> some View {
        let s = scale.figureScale
        let low = CGFloat(target.range.lowerBound), high = CGFloat(target.range.upperBound)
        // Sobra dos dois lados, para o 300 e o -1 aparecerem fora.
        let margin: CGFloat = 60 * s
        func x(_ value: CGFloat) -> CGFloat { margin + (value - low) / (high - low) * (width - margin * 2) }
        let y = 72 * s
        let from = value.isNaN ? width / 2 : min(max(x(CGFloat(value)), 20 * s), width - 20 * s)
        let to = x(CGFloat(result))
        return PinBoard(width, 112 * s) {
            Capsule().fill(RustInk.data.opacity(0.25)).pin(CGRect(x: x(low), y: y - 3, width: x(high) - x(low), height: 6))
            ForEach([Int(low), 0, Int(high)], id: \.self) { mark in
                Capsule().fill(RustInk.data).pin(CGRect(x: x(CGFloat(mark)) - 1, y: y - 8, width: 2, height: 16))
                SmallLabel("\(mark)", strong: mark == result).pin(x(CGFloat(mark)), y + 14 * s, .top)
            }
            PointerArrow(from: CGPoint(x: from, y: 30 * s), to: CGPoint(x: to, y: y - 9))
                .stroke(Theme.fail, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                .pin(CGRect(x: 0, y: 0, width: width, height: 112 * s))
            CodeLabel(name(value), size: 13, strong: true)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .inkBox(value.isNaN || !target.range.contains(Int(value)) ? Theme.fail : RustInk.data)
                .pin(from, 28 * s, .bottom)
            Circle().fill(Theme.fail).pin(CGRect(x: to - 5, y: y - 5, width: 10, height: 10))
        }
        .accessibilityHidden(true)
    }

    private var note: String { notes[chosen] }

    private var notes: [String] {
        [
            lang.t("The fraction is cut off, not rounded: 8.7 becomes 8.", "A parte decimal é cortada, e não arredondada: 8.7 vira 8."),
            lang.t("No bits are cut here. A decimal that does not fit stops at the largest value of the type.",
                   "Aqui não há corte de bits. Um decimal que não cabe para no maior valor do tipo."),
            lang.t("On the other side it is the same: below the smallest value, it stops there. In an `i8`, −1 fits.",
                   "Do outro lado é igual: abaixo do menor valor, ele para ali. Num `i8`, o −1 cabe."),
            lang.t("`NaN`, the \"not a number\" of `0.0 / 0.0`, has no place on the line, and becomes 0.",
                   "`NaN`, o \"não é um número\" de `0.0 / 0.0`, não tem lugar na reta, e vira 0."),
        ]
    }
}

// MARK: - Estouro

/// A soma de dois `u8` por quatro caminhos. O teste compara com o rustc.
nonisolated struct OverflowSum: Equatable {
    let a: Int, b: Int

    var fits: Bool { a + b <= 255 }
    var wrapping: Int { (a + b) % 256 }
    var saturating: Int { min(a + b, 255) }
    var checked: Int? { fits ? a + b : nil }
}

private struct OverflowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var a = 250
    @State private var b = 10

    private var sum: OverflowSum { OverflowSum(a: a, b: b) }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Knob(label: "a", value: $a, range: 0...255, tint: RustInk.data)
                Knob(label: "b", value: $b, range: 0...255, tint: RustInk.second)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 36) { ring; answers }
                VStack(spacing: 14) { ring; answers }
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    // MARK: O anel

    private var ring: some View {
        let s = scale.figureScale
        let side = 236 * s, radius = 84 * s
        let center = CGPoint(x: side / 2, y: side / 2)
        func spot(_ value: Double, _ radius: CGFloat) -> CGPoint {
            let angle = value / 256 * 2 * .pi - .pi / 2
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }
        let end = Double(a + b)
        return PinBoard(side, side) {
            RingArc(from: 0, to: 256).stroke(Theme.progressTrack, lineWidth: 10).pin(CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            RingArc(from: Double(a), to: min(end, 256)).stroke(RustInk.second, style: StrokeStyle(lineWidth: 10))
                .pin(CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            // O que passou da emenda.
            RingArc(from: 256, to: max(end, 256)).stroke(Theme.fail, style: StrokeStyle(lineWidth: 10))
                .pin(CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            ForEach([64, 128, 192], id: \.self) { mark in
                let at = spot(Double(mark), radius + 22 * s)
                SmallLabel("\(mark)").pin(at.x, at.y, .center)
            }
            // A emenda, entre o 255 e o 0.
            Capsule().fill(Theme.fail).pin(CGRect(x: center.x - 1.2, y: center.y - radius - 12 * s, width: 2.4, height: 24 * s))
            SmallLabel("255", color: Theme.text, strong: true).pin(center.x - 6 * s, center.y - radius - 14 * s, .bottomTrailing)
            SmallLabel("0", color: Theme.text, strong: true).pin(center.x + 6 * s, center.y - radius - 14 * s, .bottomLeading)
            let start = spot(Double(a), radius), stop = spot(end, radius)
            Circle().fill(RustInk.data).pin(CGRect(x: start.x - 6, y: start.y - 6, width: 12, height: 12))
            Circle().fill(sum.fits ? RustInk.second : Theme.fail).overlay(Circle().strokeBorder(Theme.text, lineWidth: 1.5)).pin(CGRect(x: stop.x - 8, y: stop.y - 8, width: 16, height: 16))
            CodeLabel("\(a) + \(b)", size: 14).pin(center.x, center.y - 12 * s, .center)
            CodeLabel("\(a + b)", color: sum.fits ? Theme.text : Theme.fail, size: 20, strong: true).pin(center.x, center.y + 12 * s, .center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Ring of the 256 values of a u8: \(a) plus \(b) stops at \(sum.wrapping)", "Anel dos 256 valores de um u8: \(a) mais \(b) para em \(sum.wrapping)"))
    }

    // MARK: As quatro respostas

    private var answers: some View {
        VStack(alignment: .leading, spacing: 7) {
            answer("a + b", sum.fits ? "\(a + b)" : lang.t("panic", "pânico"), tint: sum.fits ? Theme.pass : Theme.fail)
            answer("a.checked_add(b)", sum.checked.map { "Some(\($0))" } ?? "None")
            answer("a.saturating_add(b)", "\(sum.saturating)")
            answer("a.wrapping_add(b)", "\(sum.wrapping)")
        }
        .fixedSize()
    }

    private func answer(_ call: String, _ result: String, tint: Color? = nil) -> some View {
        let tint = tint ?? (sum.fits ? Theme.pass : RustInk.number)
        return HStack(spacing: 14) {
            CodeLabel(call)
            Spacer(minLength: 0)
            CodeLabel(result, color: tint, size: 13.5, strong: true)
                .contentTransition(.numericText())
        }
        .frame(width: 258 * scale.figureScale)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .inkBox(sum.fits ? Theme.tertiary : tint, lit: !sum.fits)
        .accessibilityElement(children: .combine)
    }

    private var note: String { sum.fits ? notes[0] : notes[1] }

    private var notes: [String] {
        [
            lang.t("The sum fits, and the four agree. Push `b` past the seam between 255 and 0.",
                   "A soma cabe, e os quatro concordam. Leve o `b` além da emenda entre o 255 e o 0."),
            lang.t("Past the seam each one decides something else: stop the program, say there is no answer, stay at the limit, or carry on around the ring. With `--release`, `a + b` does what `wrapping_add` does.",
                   "Depois da emenda, cada um decide uma coisa: parar o programa, dizer que não há resposta, ficar no limite ou seguir dando a volta. Com `--release`, o `a + b` faz o que o `wrapping_add` faz."),
        ]
    }
}

/// Um arco do anel, do valor `from` ao `to`, no sentido do relógio e a partir do alto.
private struct RingArc: Shape {
    var from: Double
    var to: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { (from, to) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard to > from else { return }
            path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: rect.width / 2,
                        startAngle: .degrees(from / 256 * 360 - 90), endAngle: .degrees(to / 256 * 360 - 90), clockwise: false)
        }
    }
}

// MARK: - O valor de um bloco

nonisolated enum BlockValueSteps {
    static func program(semicolon: Bool, _ lang: AppLanguage) -> String {
        let side = lang.t("side", "lado")
        return """
        let area: i32 = {
            let \(side) = 3;
            \(side) * \(side)\(semicolon ? ";" : "")
        };
        println!("{area}");
        """
    }

    static let error = "error[E0308]: mismatched types: expected `i32`, found `()`"
}

private struct BlockValueFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var semicolon = false

    var body: some View {
        VStack(spacing: 14) {
            FigureSwitch(lang.t("`;` at the end of line 3", "`;` no fim da linha 3"), isOn: $semicolon)
            CodeStage(BlockValueSteps.program(semicolon: semicolon, lang), line: 3, fails: semicolon) { board }
            RustcSays(semicolon ? .fails(BlockValueSteps.error) : .compiles(lang.t("Compiles, and prints 9.", "Compila, e imprime 9.")),
                      reserving: [.fails(BlockValueSteps.error)])
        }
        .moves(semicolon, .spring(duration: 0.5, bounce: 0.2))
    }

    private var board: some View {
        let s = scale.figureScale
        let block = CGRect(x: 0, y: 22 * s, width: 112 * s, height: 62 * s)
        let slot = CGRect(x: 186 * s, y: 30 * s, width: 74 * s, height: 46 * s)
        let inside = CGPoint(x: block.midX, y: block.midY), landed = CGPoint(x: slot.midX, y: slot.midY)
        return PinBoard(260 * s, 136 * s) {
            SmallLabel(lang.t("the block", "o bloco")).pin(block.midX, 16 * s, .bottom)
            SmallLabel("area: i32").pin(slot.midX, 24 * s, .bottom)
            Color.clear.inkBox(RustInk.data, lit: false).pin(block)
            Color.clear.inkBox(semicolon ? Theme.fail : Theme.pass, lit: false, dashed: semicolon).pin(slot)
            PointerArrow(from: CGPoint(x: block.maxX + 8 * s, y: block.midY), to: CGPoint(x: slot.minX - 6 * s, y: slot.midY))
                .stroke(semicolon ? Theme.fail : Theme.pass, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .pin(CGRect(x: 0, y: 0, width: 260 * s, height: 136 * s))
            token("()", Theme.fail).opacity(semicolon ? 1 : 0).pin(semicolon ? landed.x : inside.x, semicolon ? landed.y : inside.y, .center)
            token("9", semicolon ? Theme.tertiary : Theme.pass).pin(semicolon ? inside.x : landed.x, semicolon ? 112 * s : landed.y, .center)
            SmallLabel(lang.t("dropped by the `;`", "descartado pelo `;`").replacing("`", with: ""), color: Theme.fail)
                .opacity(semicolon ? 1 : 0)
                .pin(inside.x + 20 * s, 112 * s, .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(semicolon ? lang.t("The 9 is dropped, and the block gives ()", "O 9 é descartado, e o bloco vale ()") : lang.t("The 9 leaves the block and goes into area", "O 9 sai do bloco e entra em area"))
    }

    private func token(_ text: String, _ tint: Color) -> some View {
        CodeLabel(text, size: 15, strong: true)
            .frame(minWidth: 26 * scale.figureScale)
            .padding(.vertical, 4)
            .inkBox(tint)
    }
}
