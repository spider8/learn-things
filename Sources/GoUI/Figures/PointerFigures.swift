import CodeUI
import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// O endereço de uma variável: seguir, devolver e guardar numa interface.
enum PointerFigures: String, FigureGroup {
    case pointerSteps = "pointer-steps"
    case escapeAnalysis = "escape-analysis"
    case methodSet = "method-set"

    var body: some View {
        switch self {
        case .pointerSteps: PointerStepsFigure()
        case .escapeAnalysis: EscapeAnalysisFigure()
        case .methodSet: MethodSetFigure()
        }
    }
}

// MARK: Seguir a seta

private struct PointerStepsFigure: View {
    private struct Step {
        let line: Int
        let x: Int
        /// Quantos ponteiros já existem.
        let pointers: Int
        var follows = false
        var changed: Set<String> = []
        var output = ""
    }

    @Environment(\.appLanguage) private var lang
    @State private var addresses = false

    private static let steps: [Step] = [
        Step(line: 1, x: 10, pointers: 0, changed: ["x"]),
        Step(line: 2, x: 10, pointers: 1, changed: ["p"]),
        Step(line: 3, x: 10, pointers: 1, follows: true, output: "10"),
        Step(line: 4, x: 20, pointers: 1, follows: true, changed: ["x"], output: "10"),
        Step(line: 5, x: 20, pointers: 2, changed: ["q"], output: "10"),
        Step(line: 6, x: 20, pointers: 2, output: "10\n20 true"),
    ]

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("How to show a pointer", "Como mostrar um ponteiro"), selection: $addresses, options: [
                (false, lang.t("arrows", "setas")), (true, lang.t("addresses", "endereços")),
            ])
            FigureSteps(notes: notes) { index in
                let step = Self.steps[index]
                CodeStage(FigureProgram.pointerSteps(lang).code, line: step.line) {
                    VStack(alignment: .leading, spacing: 12) {
                        PointerCells(x: step.x, pointers: step.pointers, follows: step.follows, changed: step.changed, addresses: addresses)
                        ZStack(alignment: .topLeading) {
                            FigureOutput("10\n20 true").hidden().accessibilityHidden(true)
                            FigureOutput(step.output)
                        }
                    }
                }
            }
        }
    }

    private var notes: [String] {
        [lang.t("`x` gets a place in memory. The addresses here are made up; the real ones have more digits.", "O `x` ganha um lugar na memória. Os endereços daqui são inventados; os de verdade têm mais dígitos."),
         lang.t("`&x` is the address of `x`, and that is what `p` holds. `p` is a variable too, with a place of its own.", "`&x` é o endereço de `x`, e é isso que o `p` guarda. O `p` também é uma variável, com o lugar dele."),
         lang.t("`*p` follows the address to `x` and reads what is there: 10.", "`*p` segue o endereço até o `x` e lê o que está lá: 10."),
         lang.t("On the left of `=`, `*p` follows the same path to write. `x` changed without its name showing up.", "À esquerda do `=`, `*p` faz o mesmo caminho para escrever. O `x` mudou sem o nome dele aparecer."),
         lang.t("Copying a pointer copies the address. Now there are two ways to the same `x`.", "Copiar um ponteiro copia o endereço. Agora há dois caminhos para o mesmo `x`."),
         lang.t("`p == q` compares the addresses, and they are the same. Two variables that both hold 20 would have different addresses.", "`p == q` compara os endereços, e eles são iguais. Duas variáveis que valem 20 teriam endereços diferentes.")]
    }
}

/// As três variáveis, uma embaixo da outra, com o endereço ao lado e as setas pela direita.
private struct PointerCells: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let x: Int
    let pointers: Int
    let follows: Bool
    let changed: Set<String>
    let addresses: Bool

    private static let names = ["x", "p", "q"]
    private static let places = ["0x…10", "0x…18", "0x…20"]

    var body: some View {
        let s = scale.figureScale, row = 44 * s, left = 52 * s, box = CGSize(width: 126 * s, height: 34 * s)
        ZStack(alignment: .topLeading) {
            ForEach(0..<3, id: \.self) { index in
                if index <= pointers {
                    HStack(spacing: 0) {
                        Text(verbatim: Self.places[index])
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                            .foregroundStyle(index == 0 && addresses && pointers > 0 ? accent : Theme.secondary)
                            .frame(width: left, alignment: .leading)
                        cell(index).frame(width: box.width, height: box.height)
                    }
                    .offset(y: CGFloat(index) * row)
                    .transition(.opacity)
                }
            }
            ForEach(1..<3, id: \.self) { index in
                let from = CGPoint(x: left + box.width - 16 * s, y: CGFloat(index) * row + box.height / 2)
                let to = CGPoint(x: left + box.width + 3, y: box.height / 2 + CGFloat(index - 1) * 8 * s)
                let shape = LoopArrow(from: from, to: to, reach: CGFloat(18 + index * 12) * s, head: 6 * s)
                shape.trim(from: 0, to: index <= pointers && !addresses ? 1 : 0)
                    .stroke(accent, style: StrokeStyle(lineWidth: follows ? 2.6 : 1.6, lineCap: .round))
            }
        }
        .frame(width: left + box.width + 52 * s, height: row * 2 + box.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Memory: ", "Memória: ") + "x = \(x)" + (pointers > 0 ? lang.t(", p points to x", ", p aponta para x") : "") + (pointers > 1 ? lang.t(", q points to x", ", q aponta para x") : ""))
    }

    private func cell(_ index: Int) -> some View {
        let name = Self.names[index], lit = changed.contains(name) || (index == 0 && follows)
        return HStack(spacing: 8) {
            Text(verbatim: name).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
            Spacer(minLength: 0)
            if index == 0 {
                Text(verbatim: "\(x)")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TokenPalette.number)
                    .contentTransition(.numericText())
            } else if addresses {
                Text(verbatim: Self.places[0]).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(accent)
            } else {
                Circle().fill(accent).frame(width: 7 * scale.figureScale, height: 7 * scale.figureScale).padding(.trailing, 2)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(lit ? accent.opacity(0.2) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(lit ? accent : Theme.hairline, lineWidth: lit ? 1.5 : 1))
    }
}

/// Uma seta que sai pela direita, dá a volta e chega pela direita.
private struct LoopArrow: Shape {
    let from: CGPoint
    let to: CGPoint
    let reach: CGFloat
    let head: CGFloat

    func path(in _: CGRect) -> Path {
        var path = Path()
        let edge = max(from.x, to.x) + reach
        path.move(to: from)
        path.addCurve(to: to, control1: CGPoint(x: edge + reach * 0.4, y: from.y), control2: CGPoint(x: edge, y: to.y))
        path.move(to: CGPoint(x: to.x + head, y: to.y - head * 0.7))
        path.addLine(to: to)
        path.addLine(to: CGPoint(x: to.x + head, y: to.y + head * 0.7))
        return path
    }
}

// MARK: Pilha ou heap

private struct EscapeAnalysisFigure: View {
    private enum Version: CaseIterable { case copy, address, ghost, local }

    @Environment(\.appLanguage) private var lang
    @State private var version = Version.address

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Version", "Versão"), selection: $version, options: [
                (.copy, "return p"), (.address, "return &p"), (.local, "q := &p"),
                (.ghost, lang.t("&p on the stack?", "&p na pilha?")),
            ])
            ProgramPlayer(escape.program(lang).code, steps: steps).id(version)
            FigureOutput("$ go build -gcflags=-m\n" + verdict, title: lang.t("What the compiler says", "O que o compilador diz"))
                .frame(maxWidth: 420)
        }
    }

    private var escape: FigureProgram.Escape {
        switch version {
        case .copy: .copy
        case .address, .ghost: .address
        case .local: .local
        }
    }

    private var verdict: String {
        if version == .ghost { return lang.t("(Go never does this)", "(o Go nunca faz isto)") }
        return escape.verdict ?? lang.t("(nothing about p: it stays on the stack)", "(nada sobre p: ele fica na pilha)")
    }

    private var steps: [ProgramStep] {
        let new = lang.t("New", "Novo"), sum = lang.t("Sum", "Soma")
        switch version {
        case .copy:
            return [
                .init(line: 6, memory: "main\n  a: ?\n\(new)\n  p: ?", note: lang.t("The call opens a frame on the stack, with room for the function's variables.", "A chamada abre um quadro na pilha, com lugar para as variáveis da função.")),
                .init(line: 2, memory: "main\n  a: ?\n\(new)\n  p: {1 2}", note: lang.t("`p` is born inside the frame.", "O `p` nasce dentro do quadro.")),
                .init(line: 3, memory: "main\n  a: {1 2}\n\(new)\n  p: {1 2}", note: lang.t("`return p` copies the value to the caller.", "O `return p` copia o valor para quem chamou.")),
                .init(line: 7, memory: "main\n  a: {1 2}", output: "2", note: lang.t("The whole frame went away with the return, at no cost. Nobody needs `p` anymore.", "O quadro inteiro acabou com a volta, sem custo nenhum. Ninguém precisa mais do `p`.")),
            ]
        case .address:
            return [
                .init(line: 6, memory: "main\n  a: ?\n\(new)\n  p: ?", note: lang.t("The call opens a frame on the stack.", "A chamada abre um quadro na pilha.")),
                .init(line: 2, memory: "main\n  a: ?\n\(new)\n  p: -> p1\nheap\n  p1: [1 2]", note: lang.t("The compiler saw that the address of `p` leaves the function. So `p` is born on the heap, and the frame only knows where.", "O compilador viu que o endereço de `p` sai da função. Por isso o `p` já nasce no heap, e o quadro só sabe onde.")),
                .init(line: 3, memory: "main\n  a: -> p1\n\(new)\n  p: -> p1\nheap\n  p1: [1 2]", note: lang.t("`return &p` hands over the address, and not the value.", "O `return &p` entrega o endereço, e não o valor.")),
                .init(line: 7, memory: "main\n  a: -> p1\nheap\n  p1: [1 2]", output: "2", note: lang.t("The frame is gone and `p` is still there, because `a` points to it. When nobody does, the garbage collector frees it.", "O quadro acabou e o `p` continua lá, porque `a` aponta para ele. Quando ninguém apontar, o coletor de lixo o libera.")),
            ]
        case .ghost:
            return [
                .init(line: 2, memory: "main\n  a: ?\n\(new)\n  p: {1 2}", note: lang.t("Suppose `p` stayed inside the frame, as in C.", "Suponha que o `p` ficasse dentro do quadro, como em C.")),
                .init(line: 3, memory: "main\n  a: -> \(new).p\n\(new)\n  p: {1 2}", note: lang.t("`a` gets an address inside the frame of `\(new)`.", "O `a` recebe um endereço de dentro do quadro de `\(new)`.")),
                .init(line: 7, memory: "main\n  a: -> Println.n\nPrintln\n  n: 93", fails: true, note: lang.t("`\(new)` returned, and the next call reused its space. `a` now points to a variable of another function. That is why Go moves `p` to the heap.", "A `\(new)` voltou, e a chamada seguinte reaproveitou o espaço. O `a` agora aponta para uma variável de outra função. É por isso que o Go põe o `p` no heap.")),
            ]
        case .local:
            return [
                .init(line: 7, memory: "main\n  a: ?\n\(sum)\n  p: ?\n  q: ?", note: lang.t("The call opens a frame with room for `p` and `q`.", "A chamada abre um quadro com lugar para `p` e `q`.")),
                .init(line: 3, memory: "main\n  a: ?\n\(sum)\n  p: {1 2}\n  q: -> \(sum).p", note: lang.t("There is a `&`, but the address never leaves the function. `p` stays on the stack.", "Há um `&`, mas o endereço não sai da função. O `p` fica na pilha.")),
                .init(line: 4, memory: "main\n  a: 3\n\(sum)\n  p: {1 2}\n  q: -> \(sum).p", note: lang.t("What leaves is the sum, an `int`, by copy.", "O que sai é a soma, um `int`, por cópia.")),
                .init(line: 8, memory: "main\n  a: 3", output: "3", note: lang.t("The frame went away with `p` and `q`, and nothing was left for the collector to do.", "O quadro acabou com `p` e `q`, e não sobrou nada para o coletor fazer.")),
            ]
        }
    }
}

// MARK: Quem tem o método

private struct MethodSetFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pointerReceiver = true
    @State private var storesPointer = false

    private var account: String { lang.t("Account", "Conta") }

    var body: some View {
        let program = FigureProgram.methodSet(pointerReceiver: pointerReceiver, storesPointer: storesPointer, lang)
        VStack(spacing: 16) {
            grid
            CodeStage(program.code, line: 5, fails: program.error != nil) { interfaceBox(refused: program.error != nil) }
            OutcomeNote(kind: program.error == nil ? .good : .bad, text: note(pointerReceiver, storesPointer),
                        reserving: [note(true, false), note(false, true)])
                .frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: [pointerReceiver, storesPointer])
    }

    /// As quatro combinações: o receptor nas linhas, o que se guarda nas colunas.
    private var grid: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                header("\(account){7}")
                header("&\(account){7}")
            }
            ForEach([false, true], id: \.self) { receiver in
                GridRow {
                    header("func (\(lang.t("a", "c")) \(receiver ? "*" : "")\(account))").gridColumnAlignment(.trailing)
                    ForEach([false, true], id: \.self) { stored in cell(receiver, stored) }
                }
            }
        }
        .fixedSize()
    }

    private func header(_ text: String) -> some View {
        Text(verbatim: text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced)).foregroundStyle(Theme.secondary).fixedSize()
    }

    private func cell(_ receiver: Bool, _ stored: Bool) -> some View {
        let refused = receiver && !stored, tint = refused ? Theme.fail : Theme.pass
        let selected = receiver == pointerReceiver && stored == storesPointer
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Button {
            pointerReceiver = receiver
            storesPointer = stored
        } label: {
            Image(systemName: refused ? "xmark" : "checkmark")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 84 * scale.figureScale, height: 30 * scale.figureScale)
                .background(tint.opacity(selected ? 0.24 : 0.08), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(selected ? 1 : 0.35), lineWidth: selected ? 1.8 : 1))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(lang.t("Receiver \(receiver ? "pointer" : "value"), storing \(stored ? "a pointer" : "a value")", "Receptor \(receiver ? "ponteiro" : "valor"), guardando \(stored ? "um ponteiro" : "um valor")"))
        .accessibilityValue(refused ? lang.t("doesn't compile", "não compila") : lang.t("compiles", "compila"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// A interface por dentro: o tipo guardado e o valor, que é uma cópia ou uma seta.
    private func interfaceBox(refused: Bool) -> some View {
        let s = scale.figureScale, tint = refused ? Theme.fail : TokenPalette.type
        return VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("Inside the interface", "A interface por dentro"))
            HStack(spacing: 0) {
                part(lang.t("type", "tipo"), "\(storesPointer ? "*" : "")\(account)", tint: tint).frame(width: 96 * s)
                part(lang.t("value", "valor"), storesPointer ? "●" : "{7}", tint: tint).frame(width: 74 * s)
            }
            HStack(spacing: 0) {
                Color.clear.frame(width: 96 * s, height: 1)
                VStack(spacing: 2) {
                    Image(systemName: "arrow.down")
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(tint)
                    Text(verbatim: "\(account){7}")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                        .fixedSize()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .tintedBox(tint)
                }
                .frame(width: 74 * s)
            }
            .opacity(storesPointer ? 1 : 0)
        }
        .frame(width: 184 * s, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(storesPointer
            ? lang.t("Inside m: type *\(account), and the address of an \(account)", "Dentro de m: tipo *\(account), e o endereço de uma \(account)")
            : lang.t("Inside m: type \(account), and a copy of the value", "Dentro de m: tipo \(account), e uma cópia do valor"))
    }

    private func part(_ title: String, _ value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            Text(verbatim: value).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(0.1))
        .overlay(Rectangle().strokeBorder(tint.opacity(0.5)))
    }

    private func note(_ receiver: Bool, _ stored: Bool) -> String {
        let show = lang.t("Show", "Mostrar")
        return switch (receiver, stored) {
        case (false, false):
            lang.t("`\(show)` belongs to `\(account)`, and `\(account)` is what is stored. The method gets a copy.", "O `\(show)` é de `\(account)`, e o que está guardado é uma `\(account)`. O método recebe uma cópia.")
        case (false, true):
            lang.t("`*\(account)` has the value methods too: Go follows the pointer and passes a copy to `\(show)`.", "O `*\(account)` tem também os métodos de valor: o Go segue o ponteiro e passa uma cópia para o `\(show)`.")
        case (true, false):
            lang.t("Refused: `\(show)` needs an address, and what is inside the interface is a loose copy, with no variable to take it from.", "Recusado: o `\(show)` precisa de um endereço, e dentro da interface há uma cópia solta, sem variável de onde tirá-lo.")
        case (true, true):
            lang.t("`\(show)` belongs to `*\(account)`, and the address is stored. The method reaches the original.", "O `\(show)` é de `*\(account)`, e o endereço está guardado. O método alcança a original.")
        }
    }
}
