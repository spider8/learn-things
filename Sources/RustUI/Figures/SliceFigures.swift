import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Slices".
enum SliceFigures: String, FigureGroup {
    case cutter = "slice-cutter"
    case strings = "three-strings"

    var body: some View {
        switch self {
        case .cutter: CutterFigure()
        case .strings: StringsFigure()
        }
    }
}

// MARK: - O corte

/// Um corte num texto, em bytes. O teste compara cada um com o que o rustc faz.
nonisolated struct TextCut: Equatable {
    let text: String
    var start: Int
    var end: Int

    static func text(_ lang: AppLanguage) -> String { lang.t("café menu", "olá mundo") }

    /// Cada caractere e os bytes que ele ocupa.
    var letters: [(text: String, bytes: Range<Int>)] {
        var at = 0
        return text.map { letter in
            let size = String(letter).utf8.count
            defer { at += size }
            return (String(letter), at..<at + size)
        }
    }

    /// A ponta que cai dentro de uma letra. O Rust confere o começo antes do fim.
    private var broken: (name: String, index: Int, letter: (text: String, bytes: Range<Int>))? {
        for (name, index) in [("start", start), ("end", end)] {
            if let letter = letters.first(where: { index > $0.bytes.lowerBound && index < $0.bytes.upperBound }) { return (name, index, letter) }
        }
        return nil
    }

    var brokenIndex: Int? { broken?.index }

    var panic: String? {
        broken.map { "\($0.name) byte index \($0.index) is not a char boundary; it is inside '\($0.letter.text)' (bytes \($0.letter.bytes.lowerBound)..\($0.letter.bytes.upperBound) of string)" }
    }

    enum Edge { case start, end }

    /// Leva uma ponta até `index` e devolve a que se moveu. Com as duas no mesmo lugar, a de cima
    /// esconde a outra, e quem escolhe a ponta é o lado para onde se arrasta.
    mutating func drag(_ edge: Edge, to index: Int) -> Edge {
        let index = min(max(index, 0), text.utf8.count)
        let edge = start == end && index != start ? (index < start ? .start : .end) : edge
        switch edge {
        case .start: start = min(index, end)
        case .end: end = max(index, start)
        }
        return edge
    }

    var piece: String? { panic == nil ? String(decoding: Array(text.utf8)[start..<end], as: UTF8.self) : nil }
}

private struct CutterFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var start = 0
    /// Até o aluno mexer, o corte é a primeira palavra, que tem um byte a mais em inglês.
    @State private var picked: Int?
    @State private var asks = false
    /// A ponta que o arrasto em curso pegou.
    @State private var held: TextCut.Edge?

    private var end: Int { picked ?? (lang == .pt ? 4 : 5) }
    private var cut: TextCut { TextCut(text: TextCut.text(lang), start: start, end: end) }

    var body: some View {
        VStack(spacing: 14) {
            WithWidth { board($0) }.moves(cut, .smooth(duration: 0.18))
            CodeLabel(code, size: 14)
            RustcSays(outcome, reserving: [.panics(TextCut(text: cut.text, start: lang == .pt ? 3 : 4, end: 9).panic ?? "")])
            FigureSwitch(lang.t("ask with `get`", "pedir com `get`"), isOn: $asks)
        }
        .moves(asks, .smooth(duration: 0.2))
    }

    private var code: String {
        let name = lang.t("sentence", "frase")
        return asks ? "\(name).get(\(start)..\(end))" : "&\(name)[\(start)..\(end)]"
    }

    private var outcome: RustcSays.Outcome {
        if asks { return .compiles(cut.piece.map { "`Some(\"\($0)\")`" } ?? lang.t("`None`. There is no text between those two bytes, and the program goes on.", "`None`. Não há texto entre esses dois bytes, e o programa segue.")) }
        if let panic = cut.panic { return .panics(panic) }
        let piece = cut.piece ?? ""
        return .compiles(piece.isEmpty ? lang.t("`\"\"`, an empty slice: it points somewhere and has no bytes.", "`\"\"`, uma slice vazia: aponta para um lugar e não tem byte nenhum.") : "`\"\(piece)\"`")
    }

    // MARK: Os bytes e as duas pontas

    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let bytes = Array(cut.text.utf8)
        let margin = 16 * s
        let cell = min((width - margin * 2) / CGFloat(bytes.count), 46 * s), height = 34 * s
        let top = 34 * s, bottom = top + height
        func x(_ index: Int) -> CGFloat { margin + CGFloat(index) * cell }
        let whole = margin * 2 + cell * CGFloat(bytes.count)
        let tint = cut.brokenIndex == nil ? RustInk.data : Theme.fail
        let boxWidth = 176 * s, boxY = bottom + 82 * s
        let boxX = min(max((x(start) + x(end)) / 2 - boxWidth / 2, 0), whole - boxWidth)
        return PinBoard(whole, boxY + 34 * s) {
            ForEach(cut.letters, id: \.bytes.lowerBound) { letter in
                let inside = letter.bytes.lowerBound >= start && letter.bytes.upperBound <= end
                CodeLabel(letter.text == " " ? "·" : letter.text, color: inside ? Theme.text : Theme.secondary, size: 15, strong: inside)
                    .pin((x(letter.bytes.lowerBound) + x(letter.bytes.upperBound)) / 2, 0, .top)
                Capsule().fill(inside ? Theme.secondary : Theme.tertiary.opacity(0.5))
                    .pin(CGRect(x: x(letter.bytes.lowerBound) + 4, y: 24 * s, width: x(letter.bytes.upperBound) - x(letter.bytes.lowerBound) - 8, height: 2))
            }
            ForEach(Array(bytes.enumerated()), id: \.offset) { index, byte in
                let inside = index >= start && index < end
                ZStack {
                    Rectangle().fill(inside ? tint.opacity(0.22) : Theme.panel.opacity(0.4))
                    Rectangle().strokeBorder(inside ? tint.opacity(0.6) : Theme.hairline, lineWidth: 1)
                    CodeLabel(String(format: "%02X", byte), color: inside ? Theme.text : Theme.secondary, size: 12.5, strong: inside)
                }
                .pin(CGRect(x: x(index), y: top, width: cell, height: height))
            }
            // A slice, que é só isto: onde começa e quantos bytes tem.
            PointerArrow(from: CGPoint(x: boxX + 26 * s, y: boxY + 2), to: CGPoint(x: x(start) + min(cell / 2, 12 * s), y: bottom + 34 * s))
                .stroke(tint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                .pin(CGRect(x: 0, y: 0, width: whole, height: boxY + 34 * s))
            HStack(spacing: 0) {
                CodeLabel(lang.t("byte \(start)", "byte \(start)"), color: tint, size: 12, strong: true).frame(maxWidth: .infinity)
                Rectangle().fill(tint.opacity(0.5)).frame(width: 1)
                CodeLabel("len \(end - start)", color: tint, size: 12, strong: true).frame(maxWidth: .infinity)
            }
            .contentTransition(.numericText())
            .frame(width: boxWidth, height: 32 * s)
            .inkBox(tint)
            .pin(boxX, boxY)
            handle(.start, index: start, height: height, cell: cell)
                .pin(x(start), top - 6 * s, .top)
            handle(.end, index: end, height: height, cell: cell)
                .pin(x(end), top - 6 * s, .top)
        }
        .coordinateSpace(.named("cut"))
        .accessibilityElement(children: .contain)
    }

    /// Uma ponta do corte: um traço entre dois bytes, com uma alça embaixo que se arrasta.
    private func handle(_ edge: TextCut.Edge, index: Int, height: CGFloat, cell: CGFloat) -> some View {
        let s = scale.figureScale
        let tint = cut.brokenIndex == index ? Theme.fail : RustInk.data
        return VStack(spacing: 0) {
            Capsule().fill(tint).frame(width: 3, height: height + 12 * s)
            Text(verbatim: "\(index)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 26 * s, height: 20 * s)
                .background(tint.opacity(0.4), in: .capsule)
                .overlay(Capsule().strokeBorder(tint))
        }
        .frame(width: 30 * s)
        .contentShape(.rect)
        .pointerStyle(.columnResize)
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("cut"))
            .onChanged { held = move(held ?? edge, to: Int((($0.location.x - 16 * s) / cell).rounded())) }
            .onEnded { _ in held = nil })
        .accessibilityElement()
        .accessibilityLabel(edge == .start ? lang.t("start", "começo") : lang.t("end", "fim"))
        .accessibilityValue(Text(verbatim: "\(index)"))
        .accessibilityAdjustableAction { direction in
            let next = index + (direction == .increment ? 1 : -1)
            // No VoiceOver a ponta escolhida é a que está em foco: ela para na outra em vez de trocar.
            guard edge == .start ? next <= end : next >= start else { return }
            _ = move(edge, to: next)
        }
    }

    private func move(_ edge: TextCut.Edge, to index: Int) -> TextCut.Edge {
        var next = cut
        let moved = next.drag(edge, to: index)
        (start, picked) = (next.start, next.end)
        return moved
    }
}

// MARK: - Onde moram os textos

/// Os quatro jeitos de ter um texto e o tamanho de cada valor na pilha. O teste compara com `size_of`.
nonisolated enum TextHome: CaseIterable {
    case literal, owned, reference, slice

    static func word(_ lang: AppLanguage) -> String { lang.t("café", "olá") }

    func code(_ lang: AppLanguage) -> String {
        let name = lang.t("name", "nome")
        return switch self {
        case .literal: "\"\(Self.word(lang))\""
        case .owned: "String::from(\"\(Self.word(lang))\")"
        case .reference: "&\(name)"
        case .slice: "&\(name)[..]"
        }
    }

    var type: String {
        switch self {
        case .literal, .slice: "&str"
        case .owned: "String"
        case .reference: "&String"
        }
    }

    var size: Int {
        switch self {
        case .literal, .slice: 16
        case .owned: 24
        case .reference: 8
        }
    }

    /// O texto tem um `String` dono, com os bytes no heap.
    var hasOwner: Bool { self != .literal }
}

private struct StringsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var home = TextHome.literal

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Text", "Texto"), selection: $home, options: TextHome.allCases.map { ($0, $0.code(lang)) })
            WithWidth { board(min($0, 640 * scale.figureScale)) }.moves(home)
            FigureNote(note(home), reserving: TextHome.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    private func board(_ width: CGFloat) -> some View {
        let s = scale.figureScale
        let bytes = Array(TextHome.word(lang).utf8)
        let gap = min(width * 0.08, 48 * s), column = (width - gap * 2) / 3
        let cell = min((column - 6) / CGFloat(bytes.count), 26 * s)
        let stack = column + gap, heap = stack + column + gap
        let first = 40 * s, second = first + 90 * s, third = second + 104 * s
        let high = 32 * s, low = third + 64 * s
        let field = column / 3
        func mid(_ y: CGFloat) -> CGFloat { y + high / 2 }
        // De onde sai a seta dos bytes: do dono, ou de quem aponta direto para eles.
        let bytesLeft = 3.0, bytesRight = bytesLeft + cell * CGFloat(bytes.count)
        return PinBoard(width, low) {
            region(lang.t("Executable", "Executável"), at: 0, column, low)
            region(lang.t("Stack", "Pilha"), at: stack, column, low)
            region("Heap", at: heap, column, low)
            strip(bytes, cell: cell, high, lit: home == .literal).pin(bytesLeft, first)
            strip(bytes, cell: cell, high, lit: home.hasOwner).opacity(home.hasOwner ? 1 : 0).pin(heap + 3, first)

            // O dono, quando existe.
            value(lang.t("name", "nome"), type: "String", size: 24, fields: ["ptr", "len \(bytes.count)", "cap \(bytes.count)"], field: field, high, tint: RustInk.second)
                .opacity(home.hasOwner ? 1 : 0)
                .pin(stack, first)
            arrow(CGPoint(x: stack + column + 1, y: mid(first)), CGPoint(x: heap - 1, y: mid(first)), RustInk.second, width, low).opacity(home.hasOwner ? 1 : 0)

            // O valor escolhido, quando não é o próprio dono.
            value(home.code(lang), type: home.type, size: home.size, fields: home == .reference ? ["ptr"] : ["ptr", "len \(bytes.count)"], field: field, high, tint: RustInk.data)
                .opacity(home == .owned ? 0 : 1)
                .pin(stack, home == .literal ? first : second)
            arrow(CGPoint(x: stack + field / 2, y: second - 1), CGPoint(x: stack + field / 2, y: first + high + 32 * s), RustInk.data, width, low)
                .opacity(home == .reference ? 1 : 0)
            arrow(home == .literal ? CGPoint(x: stack - 1, y: mid(first)) : CGPoint(x: stack + field * 2 + 1, y: mid(second)),
                  home == .literal ? CGPoint(x: bytesRight + 3, y: mid(first)) : CGPoint(x: heap + 3 + cell * 0.3, y: first + high + 4 * s), RustInk.data, width, low, bend: home == .literal ? 0 : 1)
                .opacity(home == .literal || home == .slice ? 1 : 0)

            // O que a função recebe.
            Rectangle().fill(Theme.hairline).pin(CGRect(x: stack, y: third - 24 * s, width: column, height: 1))
            CodeLabel(lang.t("shout", "gritar"), color: Theme.secondary, size: 11, strong: true).pin(stack + column / 2, third - 19 * s, .top)
            value(lang.t("text", "texto"), type: "&str", size: 16, fields: ["ptr", "len \(bytes.count)"], field: field, high, tint: RustInk.text)
                .opacity(home == .owned ? 0 : 1)
                .pin(stack, third)
            SmallLabel("E0308", color: Theme.fail, strong: true).opacity(home == .owned ? 1 : 0).pin(stack + column / 2, mid(third), .center)
            arrow(home == .literal ? CGPoint(x: stack - 1, y: mid(third)) : CGPoint(x: stack + field * 2 + 1, y: mid(third)),
                  home == .literal ? CGPoint(x: bytesLeft + cell * 0.5, y: first + high + 4 * s) : CGPoint(x: heap + 3 + cell * 0.72, y: first + high + 4 * s), RustInk.text, width, low, bend: 1)
                .opacity(home == .owned ? 0 : 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(home.code(lang)): \(home.type), \(home.size) bytes on the stack", "\(home.code(lang)): \(home.type), \(home.size) bytes na pilha"))
    }

    private func region(_ name: String, at x: CGFloat, _ width: CGFloat, _ height: CGFloat) -> some View {
        LabelText(name).pin(x + width / 2, 0, .top)
    }

    private func strip(_ bytes: [UInt8], cell: CGFloat, _ height: CGFloat, lit: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(bytes.enumerated()), id: \.offset) { index, byte in
                CodeLabel(byte < 128 ? String(UnicodeScalar(byte)) : String(format: "%02X", byte), color: lit ? Theme.text : Theme.tertiary, size: byte < 128 ? 13 : 11, strong: true)
                    .frame(width: cell, height: height)
                    .overlay(alignment: .leading) { if index > 0 { Rectangle().fill(Theme.hairline).frame(width: 1) } }
            }
        }
        .inkBox(RustInk.text, lit: lit)
    }

    /// Um valor na pilha: um campo de 8 bytes ao lado do outro, com o nome e o tamanho embaixo.
    private func value(_ name: String, type: String, size: Int, fields: [String], field: CGFloat, _ height: CGFloat, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 0) {
                ForEach(Array(fields.enumerated()), id: \.offset) { index, text in
                    SmallLabel(text, color: Theme.text, strong: index == 0)
                        .frame(width: field, height: height)
                        .overlay(alignment: .leading) { if index > 0 { Rectangle().fill(tint.opacity(0.4)).frame(width: 1) } }
                }
            }
            .inkBox(tint)
            SmallLabel("\(name): \(type)", color: tint, strong: true)
            SmallLabel(lang.many(size, "byte", "bytes", "byte", "bytes")).padding(.top, -2)
        }
        .frame(width: field * 3, alignment: .leading)
    }

    private func arrow(_ from: CGPoint, _ to: CGPoint, _ tint: Color, _ width: CGFloat, _ height: CGFloat, bend: CGFloat = 0) -> some View {
        Elbow(from: from, to: to, turns: bend > 0)
            .stroke(tint, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            .pin(CGRect(x: 0, y: 0, width: width, height: height))
    }

    private func note(_ home: TextHome) -> String {
        switch home {
        case .literal: lang.t("The bytes came with the program, inside the file. The variable is a slice that points there, and there is no `String` anywhere.",
                              "Os bytes vieram com o programa, dentro do arquivo. A variável é uma slice que aponta para lá, e não há `String` nenhum.")
        case .owned: lang.t("The bytes were copied to the heap, and `name` owns them. A function that asks for `&str` does not take `name` itself: that would hand over the owner.",
                            "Os bytes foram copiados para o heap, e `nome` é o dono. Uma função que pede `&str` não aceita o próprio `nome`: isso seria entregar o dono.")
        case .reference: lang.t("Two hops: the reference leads to `name`, and `name` leads to the bytes. In the call, the compiler follows the first hop and passes only the second.",
                                "Dois saltos: a referência leva a `nome`, e `nome` leva aos bytes. Na chamada, o compilador segue o primeiro salto e passa só o segundo.")
        case .slice: lang.t("A slice of the whole text goes straight to the bytes. It is exactly what the function gets in the other cases.",
                            "Uma slice do texto inteiro vai direto aos bytes. É exatamente o que a função recebe nos outros casos.")
        }
    }
}

/// Uma seta que sai na horizontal e, quando vira, chega por baixo.
private struct Elbow: Shape {
    let from: CGPoint
    let to: CGPoint
    let turns: Bool

    func path(in _: CGRect) -> Path {
        Path { path in
            path.move(to: from)
            var angle = atan2(to.y - from.y, to.x - from.x)
            if turns {
                path.addQuadCurve(to: to, control: CGPoint(x: to.x, y: from.y))
                angle = -.pi / 2
            } else {
                path.addLine(to: to)
            }
            for side in [-0.5, 0.5] {
                path.move(to: to)
                path.addLine(to: CGPoint(x: to.x - 6 * cos(angle + side), y: to.y - 6 * sin(angle + side)))
            }
        }
    }
}
