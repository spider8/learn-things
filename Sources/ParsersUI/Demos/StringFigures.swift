import LearnCore
import LearnUI
import ParsersCore
import SwiftUI

// MARK: - Escapes

/// Um texto entre aspas em cima, como foi escrito, e o valor dele embaixo: cada escape ocupa várias casas e vale uma.
struct StringEscapesFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = #""a\n\"b\"""#

    var body: some View {
        let cells = TextCells(source), reading = StringReading(source)
        let failed = switch reading.ending { case .unclosed, .badEscape: true; default: false }
        VStack(alignment: .leading, spacing: 16) {
            DemoInput(
                text: $source, presets: [#""a\n\"b\"""#, #""\u0041\\""#, #""a\qb""#, #""abc"#],
                label: app.t("A string, with its quotes", "Um texto, com as aspas"), limit: .characters(18)
            )
            StepMessage(html: message(reading, cells), kind: failed ? .error : reading.ending == .noString ? .other : .accept)
            drawing(cells, reading)
                .motionSafeAnimation(.smooth(duration: 0.3), value: source)
        }
    }

    private func message(_ reading: StringReading, _ cells: TextCells) -> String {
        switch reading.ending {
        case .noString: return app.t("There are no quotes here: type one to start a string.", "Não há aspas aqui: digite uma para começar um texto.")
        case .closed(let end):
            let written = cells.offsets[end + 1] - cells.offsets[reading.start], value = reading.value.count
            return app.t(
                "The token takes \(app.language.many(written, "position", "positions", "posição", "posições")) in the code. The value has \(app.language.many(value, "unit", "units", "unidade", "unidades")).",
                "O token ocupa \(app.language.many(written, "position", "positions", "posição", "posições")) no código. O valor tem \(app.language.many(value, "unit", "units", "unidade", "unidades")).")
        case .unclosed: return app.t("The line ended without the closing quote: error at position \(cells.offsets[reading.start]), where the string opened.", "A linha acabou sem as aspas que fecham: erro na posição \(cells.offsets[reading.start]), onde o texto abriu.")
        case .badEscape(let at): return app.t("This <code>\\</code> starts no known escape: error at position \(cells.offsets[at]), at the backslash.", "Esta <code>\\</code> não começa nenhum escape conhecido: erro na posição \(cells.offsets[at]), na barra.")
        }
    }

    /// Uma unidade do valor numa casa.
    private func shown(_ value: [UInt16]) -> String {
        guard let text = String(validating: value, as: UTF16.self), let char = text.first else {
            return value.map { String($0, radix: 16, uppercase: true) }.joined()
        }
        return char == " " ? "␣" : visible(char)
    }

    private func drawing(_ cells: TextCells, _ reading: StringReading) -> some View {
        let side = CharTape.side, margin = CharTape.margin, below: CGFloat = 104
        let size = CGSize(width: margin * 2 + side * CGFloat(max(cells.chars.count, 1)), height: below + side + 4)
        let error: Int? = switch reading.ending { case .badEscape(let at): at; case .unclosed: reading.start; default: nil }
        func x(_ i: Int) -> CGFloat { margin + side * CGFloat(i) }
        return FitDiagram(natural: size, readable: 0.92, upTo: scale * 1.2) { zoom in
            ZStack(alignment: .topLeading) {
                ForEach(reading.pieces, id: \.self) { piece in
                    let color = piece.isEscape ? TokenPalette.keyword : TokenPalette.string
                    let middle = (x(piece.range.lowerBound) + x(piece.range.upperBound)) / 2
                    Path { path in
                        path.move(to: CGPoint(x: (x(piece.range.lowerBound) + 2) * zoom, y: 52 * zoom))
                        path.addLine(to: CGPoint(x: (x(piece.range.upperBound) - 2) * zoom, y: 52 * zoom))
                        path.addLine(to: CGPoint(x: (middle + side / 2 - 2) * zoom, y: below * zoom))
                        path.addLine(to: CGPoint(x: (middle - side / 2 + 2) * zoom, y: below * zoom))
                        path.closeSubpath()
                    }
                    .fill(color.opacity(0.14))
                    box(shown(piece.value), color, 0.24, zoom, size: piece.value.count == 1 && (0xD800...0xDFFF).contains(piece.value[0]) ? 10 : 16)
                        .position(x: middle * zoom, y: (below + side / 2) * zoom)
                }
                ForEach(cells.chars.indices, id: \.self) { i in
                    let piece = reading.pieces.first { $0.range.contains(i) }
                    let quote = i == reading.start && reading.ending != .noString || reading.ending == .closed(i)
                    let color = i == error ? Theme.fail : piece.map { $0.isEscape ? TokenPalette.keyword : TokenPalette.string } ?? (quote ? TokenPalette.punctuation : Theme.edge)
                    VStack(spacing: 1 * zoom) {
                        Text("\(cells.offsets[i])").font(.system(size: 11 * zoom, design: .monospaced)).foregroundStyle(i == error ? Theme.fail : Theme.secondary)
                        box(visible(cells.chars[i]), color, piece != nil || i == error || quote ? 0.2 : 0, zoom)
                    }
                    .opacity(piece != nil || i == error || quote ? 1 : 0.45)
                    .position(x: (x(i) + side / 2) * zoom, y: 27 * zoom)
                }
            }
            .frame(width: size.width * zoom, height: size.height * zoom, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.t("Written: \(source). ", "Escrito: \(source). ") + reading.pieces.filter(\.isEscape).map { app.t("\(cells.text($0.range)) is \(shown($0.value))", "\(cells.text($0.range)) vale \(shown($0.value))") }.joined(separator: "; "))
    }

    private func box(_ text: String, _ color: Color, _ fill: Double, _ zoom: CGFloat, size: CGFloat = 16) -> some View {
        Text(text)
            .font(.system(size: size * zoom, weight: .semibold, design: .monospaced))
            .foregroundStyle(Theme.text)
            .frame(width: (CharTape.side - 3) * zoom, height: (CharTape.side - 3) * zoom)
            .background(fill == 0 ? Theme.node : color.opacity(fill), in: RoundedRectangle(cornerRadius: 5 * zoom))
            .overlay(RoundedRectangle(cornerRadius: 5 * zoom).strokeBorder(color, lineWidth: 1.3 * zoom))
    }
}

// MARK: - Continuar depois do erro

/// O mesmo texto com defeito lido de três jeitos: parar, pular um caractere, pular o trecho.
struct LexerRecoveryFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = "a = 1 €€€ b"
    @State private var policy = LexerRecovery.Policy.stop

    var body: some View {
        let cells = TextCells(source), reading = LexerRecovery(source, policy: policy)
        VStack(alignment: .leading, spacing: 16) {
            DemoInput(text: $source, presets: ["a = 1 €€€ b", "x @ y # z", "a 😀 b", app.t("s = \"hi;", "s = \"oi;")], label: app.t("Code with an error", "Código com erro"), limit: .characters(18))
            FigureChoice(label: app.t("When an error shows up", "Quando aparece um erro"), selection: $policy, options: [
                (.stop, app.t("stop", "parar")), (.each, app.t("skip one at a time", "pular um por vez")), (.grouped, app.t("skip the stretch", "pular o trecho")),
            ])
            StepMessage(html: message(reading, cells), kind: reading.errors.isEmpty ? .accept : .error)
            CharTape(cells: cells, spoken: app.t("Code \(source)", "Código \(source)")) { look($0, reading, cells) }
            HStack(spacing: 26 * scale) {
                TraceCounter(app.t("tokens", "tokens"), one: "token", reading.tokens.count, color: Theme.pass)
                TraceCounter(app.t("errors", "erros"), one: app.t("error", "erro"), reading.errors.count, color: reading.errors.isEmpty ? Theme.text : Theme.fail)
            }
            TokenRow(cells: cells, tokens: reading.tokens)
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: policy)
    }

    private func look(_ i: Int, _ reading: LexerRecovery, _ cells: TextCells) -> CharTape.Look {
        if reading.errors.contains(cells.offsets[i]) { return .filled(Theme.fail) }
        if let token = reading.tokens.first(where: { $0.range.contains(i) }) { return .filled(tokenColor(token.type)) }
        if reading.skipped.contains(i) { return .open(Theme.fail) }
        return i >= reading.end ? .dim : .plain
    }

    private func message(_ reading: LexerRecovery, _ cells: TextCells) -> String {
        guard !reading.errors.isEmpty else { return app.t("No error here: the three strategies give the same answer.", "Nenhum erro aqui: as três estratégias dão a mesma resposta.") }
        let places = reading.errors.map(String.init).formatted(.list(type: .and).locale(app.language.locale))
        let lost = cells.chars.count - reading.end
        if policy == .stop {
            return app.t("The error is at \(places), and the reading ends there: \(app.language.many(lost, "character", "characters", "caractere", "caracteres")) without an answer.", "O erro está em \(places), e a leitura acaba ali: \(app.language.many(lost, "character", "characters", "caractere", "caracteres")) sem resposta.")
        }
        return reading.errors.count == 1
            ? app.t("The error is at \(places), and the reading went to the end.", "O erro está em \(places), e a leitura foi até o fim.")
            : app.t("The errors are at \(places), and the reading went to the end.", "Os erros estão em \(places), e a leitura foi até o fim.")
    }
}

// MARK: - Modos

/// A pilha de modos ao lado do texto: o topo diz se o próximo caractere é texto ou código.
struct ModeStackFigure: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var source = "\"{ {x} }ok\""
    @State private var step = 0

    var body: some View {
        let cells = TextCells(source), steps = ModeStack.trace(source)
        VStack(alignment: .leading, spacing: 16) {
            DemoInput(text: $source, presets: ["\"{ {x} }ok\"", app.t("\"hi, {name}!\"", "\"oi, {name}!\""), "\"a{\"b\"}\"", "\"a{b\""], label: app.t("String with code inside", "Texto com código dentro"), limit: .characters(18))
                .onChange(of: source) { step = 0 }
            TraceSteps(step: $step, messages: steps.map { message($0, cells) }, kind: { kind(steps[$0]) }) { current in
                let now = steps[current]
                VStack(alignment: .leading, spacing: 16) {
                    CharTape(cells: cells, head: now.range.upperBound, spoken: app.t("Code \(source), reading at \(cells.offsets[now.range.upperBound])", "Código \(source), leitura na posição \(cells.offsets[now.range.upperBound])")) { look($0, now) }
                    stack(now, cells)
                    TokenRow(cells: cells, tokens: now.tokens)
                }
            }
        }
    }

    private func kind(_ step: ModeStack.Step) -> StepKind {
        switch step.kind {
        case .unclosed, .unexpected, .badEscape: .error
        case .end: .accept
        default: .other
        }
    }

    private func look(_ i: Int, _ step: ModeStack.Step) -> CharTape.Look {
        if step.range.contains(i), kind(step) == .error { return .filled(Theme.fail) }
        return step.tokens.first { $0.range.contains(i) }.map { .filled(tokenColor($0.type)) } ?? .plain
    }

    private func name(_ mode: ModeStack.Mode) -> String {
        switch mode {
        case .text: app.t("text", "texto")
        case .code: app.t("code", "código")
        case .brace: app.t("plain brace", "chave comum")
        }
    }

    private func color(_ mode: ModeStack.Mode) -> Color {
        switch mode {
        case .text: TokenPalette.string
        case .code: TokenPalette.identifier
        case .brace: TokenPalette.op
        }
    }

    private func stack(_ step: ModeStack.Step, _ cells: TextCells) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PanelLabel(app.t("Stack of modes", "Pilha de modos"), note: app.t("the top is on the right", "o topo fica à direita"))
            FlowLayout(spacing: 6) {
                level(app.t("code", "código"), app.t("bottom", "fundo"), TokenPalette.identifier, top: step.stack.isEmpty)
                ForEach(step.stack, id: \.start) { item in
                    level(name(item.mode), app.t("opened at \(cells.offsets[item.start])", "abriu em \(cells.offsets[item.start])"), color(item.mode), top: item == step.stack.last)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 46 * scale, alignment: .topLeading)
        }
    }

    private func level(_ title: String, _ note: String, _ color: Color, top: Bool) -> some View {
        VStack(spacing: 1) {
            Text(title).font(.system(size: 13 * scale, weight: .semibold)).foregroundStyle(color)
            Text(note).font(.system(size: 10.5 * scale, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(color.opacity(top ? 0.2 : 0.06), in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(color.opacity(top ? 1 : 0.5), lineWidth: top ? 2 : 1))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(top ? .isSelected : [])
    }

    private func message(_ step: ModeStack.Step, _ cells: TextCells) -> String {
        let read = quoted(cells.text(step.range)), place = step.range.isEmpty ? 0 : cells.offsets[step.range.lowerBound]
        switch step.kind {
        case .begin: return app.t("The stack is empty: the reading starts in code.", "A pilha está vazia: a leitura começa em código.")
        case .end: return app.t("The text is over and the stack is empty: everything that opened, closed.", "O texto acabou e a pilha está vazia: tudo o que abriu fechou.")
        case .unclosed: return app.t("The text is over, and what opened at position \(place) never closed: error there.", "O texto acabou, e o que abriu na posição \(place) não fechou: erro ali.")
        case .unexpected: return app.t("In code, \(read) fits nowhere: error at position \(place).", "No código, \(read) não serve para nada: erro na posição \(place).")
        case .badEscape: return app.t("In text, <code>\\</code> only comes before <code>\"</code>, <code>{</code> or <code>\\</code>: error at position \(place).", "No texto, a <code>\\</code> só vem antes de <code>\"</code>, <code>{</code> ou <code>\\</code>: erro na posição \(place).")
        case .token:
            return step.stack.last?.mode == .text
                ? app.t("The top is text: \(read) goes in as it is, up to the next quote or brace.", "O topo é texto: \(read) entra como está, até a próxima aspa ou chave.")
                : app.t("The top is code: \(read) is a token like any other.", "O topo é código: \(read) é um token como qualquer outro.")
        case .push:
            switch step.stack.last!.mode {
            case .text: return app.t("In code, \(read) opens a string: push text.", "No código, \(read) abre um texto: empilha texto.")
            case .code: return app.t("In text, \(read) opens code: push code.", "No texto, \(read) abre código: empilha código.")
            case .brace: return app.t("In code, \(read) is a plain brace. It goes on the stack too, to be told apart later.", "No código, \(read) é uma chave comum. Ela também entra na pilha, para não se confundir depois.")
            }
        case .pop:
            switch step.popped!.mode {
            case .text: return app.t("In text, \(read) closes the string: pop, and it’s back to code.", "No texto, \(read) fecha: desempilha e volta ao código.")
            case .code: return app.t("The top was code: \(read) closes it, and it’s back to text.", "O topo era código: \(read) fecha e volta ao texto.")
            case .brace: return app.t("The top was a plain brace: \(read) only closes that one, and it’s still code.", "O topo era uma chave comum: \(read) fecha só ela, e continua em código.")
            }
        }
    }
}
