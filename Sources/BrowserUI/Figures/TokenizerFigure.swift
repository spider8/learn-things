import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O tokenizador como máquina de estados: a fita, o grafo e os tokens, um caractere por passo.
struct TokenizerFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = Self.examples[0]
    @State private var typed = ""

    nonisolated static let examples = ["<p class=big>a<3", "<a href=\"?a=1&copy=2\">", "<style>p{}</b></style>", "x<!-- y -->z"]
    nonisolated static let limit = 40

    var body: some View {
        let own = !typed.isEmpty
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                FigurePicker(label: lang.t("Example", "Exemplo"), selection: Binding { own ? "" : example } set: { example = $0; typed = "" },
                             options: Self.examples.map { ($0, $0) } + (own ? [("", lang.t("yours", "a sua"))] : []))
                SketchField(prompt: lang.t("or type your own", "ou escreva a sua"), text: $typed, limit: Self.limit)
            }
            MachineSteps(sketch: TokenizerSketch(own ? typed : example)).id(own ? typed : example)
        }
    }
}

/// Um campo curto de código, para o aluno pôr a própria entrada.
struct SketchField: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let prompt: String
    @Binding var text: String
    let limit: Int

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            TextField(prompt, text: $text)
                .accessibilityLabel(prompt)
                .textFieldStyle(.roundedBorder)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .autocorrectionDisabled()
                .frame(width: 210 * scale.figureScale)
                .onChange(of: text) { if text.count > limit { text = String(text.prefix(limit)) } }
            // Sem a conta, as letras que não entram pareciam um defeito do campo.
            Text(text.count < limit ? "\(text.count)/\(limit)" : lang.t("up to \(limit) characters", "até \(limit) caracteres"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                .foregroundStyle(text.count < limit ? Theme.secondary : Theme.warn)
                .opacity(text.isEmpty ? 0 : 1)
                .accessibilityHidden(text.count < limit)
        }
    }
}

private struct MachineSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    let sketch: TokenizerSketch

    var body: some View {
        let s = scale.figureScale
        FigureSteps(notes: sketch.steps.map { $0.note(sketch.input, lang) }, tallest: [sketch.steps.count - 1], pace: .milliseconds(1300)) { index in
            let step = sketch.steps[index]
            VStack(spacing: 14) {
                Tape(input: sketch.input, step: step, space: space)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 22) {
                        StateGraph(steps: sketch.steps, current: index).frame(width: 440 * s)
                        output(step).frame(width: 236 * s, alignment: .leading)
                    }
                    VStack(spacing: 14) {
                        StateGraph(steps: sketch.steps, current: index)
                        output(step).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func output(_ step: TokenizerSketch.Step) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                PartLabel(lang.t("Being built", "Em construção"))
                FlowLayout(spacing: 5) {
                    if !step.text.isEmpty { CodeChip(quoted(step.text), tint: TokenPalette.string, dashed: true) }
                    if let tag = step.tag { CodeChip(tag, dashed: true) }
                    if step.text.isEmpty, step.tag == nil { FigureNote(lang.t("nothing", "nada")).padding(.vertical, 2) }
                }
            }
            .frame(minHeight: 48 * scale.figureScale, alignment: .top)
            VStack(alignment: .leading, spacing: 5) {
                PartLabel(lang.t("Tokens already out", "Tokens que já saíram"))
                FlowLayout(spacing: 5) {
                    ForEach(Array(step.emitted.enumerated()), id: \.offset) { _, token in
                        CodeChip(token.shown, tint: token.isText ? TokenPalette.string : EngineInk.html)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if step.emitted.isEmpty { FigureNote(lang.t("none yet", "nenhum ainda")).padding(.vertical, 2) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private extension TokenizerSketch.Token {
    var isText: Bool { if case .text = self { true } else { false } }
}

/// A fita de caracteres, com a cabeça de leitura no da vez.
private struct Tape: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let input: [Unicode.Scalar]
    let step: TokenizerSketch.Step
    let space: Namespace.ID

    var body: some View {
        FlowLayout(spacing: 2) {
            ForEach(0...input.count, id: \.self) { i in
                cell(i)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Input, reading position \(step.at + 1) of \(input.count + 1)", "Entrada, leitura na posição \(step.at + 1) de \(input.count + 1)"))
    }

    @ViewBuilder private func cell(_ i: Int) -> some View {
        let s = scale.figureScale
        let here = i == step.at
        Group {
            if i < input.count {
                GlyphCell(char: Character(input[i]), tint: here ? accent : nil, strong: here, side: 22)
            } else {
                Text(lang.t("end", "fim"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(here ? accent : Theme.secondary)
                    .fixedSize()
                    .padding(.horizontal, 5)
                    .frame(height: 24.2 * s)
            }
        }
        .opacity(i < step.at ? 0.4 : 1)
        .padding(.top, 11 * s)
        .overlay(alignment: .top) {
            if here {
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 10 * s))
                    .foregroundStyle(accent)
                    .matchedGeometryEffect(id: "head", in: space)
            }
        }
        .overlay {
            if here {
                RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
                    .strokeBorder(accent, lineWidth: 2)
                    .padding(.top, 11 * s)
                    .matchedGeometryEffect(id: "frame", in: space)
            }
        }
    }
}

/// Os doze estados numa grade. As setas já usadas ficam apagadas, e a do passo, acesa, com o caractere.
private struct StateGraph: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let steps: [TokenizerSketch.Step]
    let current: Int
    private let columns = 3

    var body: some View {
        let s = scale.figureScale
        let states = TokenizerSketch.State.allCases
        let step = steps[current]
        let height = 34 * s, gap = 26 * s
        // As setas que pulam um estado fazem a curva por fora da grade.
        let margin = 14 * s
        GeometryReader { proxy in
            let side = 26 * s
            let width = (proxy.size.width - margin * 2 - side * CGFloat(columns - 1)) / CGFloat(columns)
            let frame = { (state: TokenizerSketch.State) in
                CGRect(x: margin + CGFloat(state.rawValue % columns) * (width + side), y: CGFloat(state.rawValue / columns) * (height + gap), width: width, height: height)
            }
            ZStack(alignment: .topLeading) {
                ForEach(used, id: \.self) { edge in
                    Arrow(from: frame(edge.from), to: frame(edge.to)).stroke(Theme.tertiary.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                }
                if step.from != step.to {
                    Arrow(from: frame(step.from), to: frame(step.to))
                        .stroke(accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        .id(current)
                        .transition(.opacity)
                }
                ForEach(states, id: \.self) { state in
                    node(state, step: step).frame(width: width, height: height).offset(x: frame(state).minX, y: frame(state).minY)
                }
            }
        }
        .frame(height: height * 4 + gap * 3 + margin)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(step.from == step.to
            ? lang.t("State: \(step.to.name(lang))", "Estado: \(step.to.name(lang))")
            : lang.t("From \(step.from.name(lang)) to \(step.to.name(lang))", "De \(step.from.name(lang)) para \(step.to.name(lang))"))
    }

    private struct Edge: Hashable { let from, to: TokenizerSketch.State }

    private var used: [Edge] {
        steps[..<current].filter { $0.from != $0.to }.map { Edge(from: $0.from, to: $0.to) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    private func node(_ state: TokenizerSketch.State, step: TokenizerSketch.Step) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        let here = state == step.to, before = state == step.from
        return Text(state.name(lang))
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.25, weight: here ? .bold : .medium))
            .foregroundStyle(here || before ? Theme.text : Theme.secondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.88)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(accent.opacity(here ? 0.3 : before ? 0.1 : 0), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(here ? accent : before ? accent.opacity(0.6) : Theme.tertiary.opacity(0.45), lineWidth: here ? 2 : 1))
    }
}

/// Uma seta de uma caixa a outra. A ida e a volta passam por lados diferentes, e a que pula uma
/// caixa faz a curva por fora dela.
private struct Arrow: Shape {
    let from: CGRect
    let to: CGRect

    func path(in rect: CGRect) -> Path {
        let across = to.midX - from.midX, down = to.midY - from.midY
        let length = max(hypot(across, down), 1)
        // À esquerda de quem anda: ida e volta não se cobrem.
        let normal = CGVector(dx: down / length, dy: -across / length)
        let skips = abs(across) > from.width * 1.6 || abs(down) > from.height * 2.6
        let straight = abs(across) < 1 || abs(down) < 1
        let bow: CGFloat = straight && skips ? (abs(down) < 1 ? from.height * 1.15 : from.width * 0.72) : 0
        let shift: CGFloat = 5
        let a = CGPoint(x: from.midX + normal.dx * shift, y: from.midY + normal.dy * shift)
        let b = CGPoint(x: to.midX + normal.dx * shift, y: to.midY + normal.dy * shift)
        let control = CGPoint(x: (a.x + b.x) / 2 + normal.dx * bow * 1.6, y: (a.y + b.y) / 2 + normal.dy * bow * 1.6)
        let start = edge(of: from, inside: a, toward: bow == 0 ? b : control), end = edge(of: to, inside: b, toward: bow == 0 ? a : control)
        return Path { path in
            path.move(to: start)
            if bow == 0 { path.addLine(to: end) } else { path.addQuadCurve(to: end, control: control) }
            let angle = bow == 0 ? atan2(end.y - start.y, end.x - start.x) : atan2(end.y - control.y, end.x - control.x)
            for turn in [2.6, -2.6] {
                path.move(to: end)
                path.addLine(to: CGPoint(x: end.x + cos(angle + turn) * 7, y: end.y + sin(angle + turn) * 7))
            }
        }
    }

    /// Onde a reta de um ponto de dentro até outro de fora corta a borda, com uma folga.
    private func edge(of box: CGRect, inside: CGPoint, toward: CGPoint) -> CGPoint {
        let box = box.insetBy(dx: -3, dy: -3)
        let dx = toward.x - inside.x, dy = toward.y - inside.y
        let tx = dx > 0 ? (box.maxX - inside.x) / dx : dx < 0 ? (box.minX - inside.x) / dx : .infinity
        let ty = dy > 0 ? (box.maxY - inside.y) / dy : dy < 0 ? (box.minY - inside.y) / dy : .infinity
        let t = min(tx, ty, 1)
        return CGPoint(x: inside.x + dx * t, y: inside.y + dy * t)
    }
}

extension TokenizerSketch.State {
    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .data: lang.t("data", "dados")
        case .tagOpen: lang.t("tag open", "tag aberta")
        case .tagName: lang.t("tag name", "nome da tag")
        case .reference: lang.t("reference", "referência")
        case .endTagOpen: lang.t("end tag open", "tag de fim aberta")
        case .beforeName: lang.t("before attribute", "antes do atributo")
        case .rawText: lang.t("raw text", "texto bruto")
        case .comment: lang.t("comment or doctype", "comentário ou doctype")
        case .attributeName: lang.t("attribute name", "nome do atributo")
        case .bareValue: lang.t("value, no quotes", "valor sem aspas")
        case .quotedValue: lang.t("value in quotes", "valor entre aspas")
        case .beforeValue: lang.t("before value", "antes do valor")
        }
    }
}

extension TokenizerSketch.Step {
    /// O passo em palavras: o que foi lido, em que estado, e o que a máquina decidiu.
    func note(_ input: [Unicode.Scalar], _ lang: AppLanguage) -> String {
        let c = at < input.count ? visibleGlyph(Character(input[at])) : ""
        let next = "**\(to.name(lang))**"
        switch reason {
        case .plain: return lang.t("`\(c)` is an ordinary character: it joins the text.", "`\(c)` é um caractere comum: entra no texto.")
        case .mayOpen: return lang.t("`<` may open a tag. Nothing is decided yet: the state becomes \(next).", "`<` pode abrir uma tag. Nada se decide ainda: o estado passa a \(next).")
        case .mayRefer: return lang.t("`&` may start a character reference. The machine remembers where to go back to.", "`&` pode começar uma referência de caractere. A máquina guarda para onde voltar.")
        case .opensStart: return lang.t("A letter right after `<`: it is a start tag, and `\(c)` opens its name.", "Uma letra logo depois do `<`: é uma tag de início, e o `\(c)` abre o nome dela.")
        case .opensEnd: return lang.t("A letter after `</`: it is an end tag, and `\(c)` opens its name.", "Uma letra depois de `</`: é uma tag de fim, e o `\(c)` abre o nome dela.")
        case .slash: return lang.t("`</`: an end tag, if a letter comes next.", "`</`: uma tag de fim, se vier uma letra.")
        case .markup: return lang.t("`<!` opens a comment or a doctype. What comes next tells which.", "`<!` abre um comentário ou um doctype. O que vem depois diz qual.")
        case .justText: return lang.t("`\(c)` opens no tag, so the `<` was text. The head **stays put**: `\(c)` is read again in \(next).", "`\(c)` não abre tag nenhuma, e o `<` era texto. A cabeça **fica parada**: o `\(c)` é lido de novo em \(next).")
        case .emptyEnd: return lang.t("`</>` is nothing at all: it disappears and does not even split the text.", "`</>` não é nada: some, e nem separa o texto em volta.")
        case .bogus: return lang.t("This opens no tag: up to the next `>` it is a bogus comment.", "Isto não abre tag nenhuma: até o próximo `>` é um comentário falso.")
        case .nameGoesOn: return lang.t("`\(c)` goes on with the name.", "`\(c)` continua o nome.")
        case .nameEnds: return lang.t("`\(c)` ends the name. The state becomes \(next).", "`\(c)` termina o nome. O estado passa a \(next).")
        case .space: return lang.t("A space here means nothing: it is skipped.", "Um espaço aqui não quer dizer nada: é pulado.")
        case .attributeStarts: return lang.t("`\(c)` starts an attribute.", "`\(c)` começa um atributo.")
        case .equals: return lang.t("`=`: the attribute has a value. How it is written depends on the next character.", "`=`: o atributo tem um valor. Como ele está escrito depende do próximo caractere.")
        case .valueQuoted: return lang.t("A quote opens the value: from here on, spaces and `>` are part of it.", "Uma aspa abre o valor: daqui em diante, espaço e `>` fazem parte dele.")
        case .valueBare: return lang.t("No quote: the value starts at `\(c)` and ends at a space or at `>`.", "Sem aspas: o valor começa no `\(c)` e termina num espaço ou no `>`.")
        case .valueGoesOn: return lang.t("`\(c)` goes on with the value.", "`\(c)` continua o valor.")
        case .valueEnds: return lang.t("`\(c)` ends the value. Another attribute may follow, or the end of the tag.", "`\(c)` termina o valor. Pode vir outro atributo, ou o fim da tag.")
        case .selfClosing: return lang.t("`/`: if `>` comes right after, the tag closes itself.", "`/`: se vier um `>` logo depois, a tag se fecha sozinha.")
        case .emitsTag(let tag, let raw):
            return raw
                ? lang.t("`>` ends the tag, and `\(tag)` goes out. The state becomes \(next): no tags until its own end tag.", "`>` termina a tag, e `\(tag)` sai. O estado passa a \(next): nenhuma tag até a de fim dele.")
                : lang.t("`>` ends the tag, and `\(tag)` goes out. Back to \(next).", "`>` termina a tag, e `\(tag)` sai. De volta a \(next).")
        case .rawGoesOn: return lang.t("In raw text, `\(c)` is just text.", "No texto bruto, `\(c)` é só texto.")
        case .rawNotItsEnd(let name): return lang.t("Only `</\(name)` would end this text. What comes is something else, so the `<` is text.", "Só `</\(name)` terminaria este texto. O que vem é outra coisa, e o `<` é texto.")
        case .rawEnds(let name): return lang.t("Here comes `</\(name)`: the raw text ends and the tag opens.", "Aí vem `</\(name)`: o texto bruto termina e a tag se abre.")
        case .commentGoesOn: return lang.t("`\(c)` goes into the comment. Only its own ending closes it.", "`\(c)` entra no comentário. Só o fim dele o fecha.")
        case .commentEnds: return lang.t("`>` closes the comment, and it goes out. The text around it stays split in two.", "`>` fecha o comentário, e ele sai. O texto em volta fica partido em dois.")
        case .doctypeEnds: return lang.t("`>` closes the doctype, and it goes out.", "`>` fecha o doctype, e ele sai.")
        case .referenceGoesOn: return lang.t("`\(c)` may be part of a name or a number: it waits.", "`\(c)` pode ser parte de um nome ou de um número: fica guardado.")
        case .referenceEnds(let char):
            // Cinco números da faixa ficam de fora da tabela do Windows também no navegador.
            if let code = char.unicodeScalars.first?.value, (0x80...0x9F).contains(code), ![0x81, 0x8D, 0x8F, 0x90, 0x9D].contains(code) {
                let name = String(format: "U+%04X", code)
                return lang.t("The number ends here and stands for `\(name)`, a control character with no drawing. A browser reads the numbers from `0x80` to `0x9F` in the Windows table, which the course leaves out.",
                              "O número acaba aqui e vale `\(name)`, um caractere de controle, sem desenho. Um navegador lê os números de `0x80` a `0x9F` na tabela do Windows, que o curso deixa de fora.")
            }
            return reconsumes
                ? lang.t("The name ends here and stands for `\(visibleText(char))`. The head stays put: `\(c)` is read again in \(next).", "O nome acaba aqui e vale `\(visibleText(char))`. A cabeça fica parada: o `\(c)` é lido de novo em \(next).")
                : lang.t("`;` ends the reference, which stands for `\(visibleText(char))`.", "O `;` termina a referência, que vale `\(visibleText(char))`.")
        case .notReference(let leftAlone):
            return leftAlone
                ? lang.t("In an attribute, an old name followed by `\(c)` is left alone: it is a link, not a `©`. `\(c)` is read again.", "Num atributo, um nome antigo seguido de `\(c)` fica como está: é um link, e não um `©`. O `\(c)` é lido de novo.")
                : lang.t("This is no reference: the `&` and what came after it are text. `\(c)` is read again.", "Isto não é referência: o `&` e o que veio depois são texto. O `\(c)` é lido de novo.")
        case .unknownName(let name):
            let known = TokenizerSketch.references.count
            return lang.t("The course only knows \(known) names, and `\(name)` is not one of them: it stays as text. A browser knows more than 2,000. `\(c)` is read again.",
                          "O curso só conhece \(known) nomes, e `\(name)` não é um deles: fica como texto. Um navegador conhece mais de 2.000. O `\(c)` é lido de novo.")
        case .end: return lang.t("The page ended. What was being built goes out as it is.", "A página acabou. O que estava em construção sai como está.")
        case .endDropsTag: return lang.t("The page ended in the middle of a tag: the tag is dropped.", "A página acabou no meio de uma tag: a tag é descartada.")
        }
    }
}
