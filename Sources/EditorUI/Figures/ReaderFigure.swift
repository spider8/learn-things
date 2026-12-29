import EditorCore
import LearnCore
import LearnUI
import SwiftUI

/// O leitor de comandos: cada tecla cai numa casa da gramática, e o `parseCommand` responde.
struct CommandReaderFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var picked = 0

    var body: some View {
        let sketch = ReaderSketch.all[picked]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Keys", "Teclas"), selection: $picked, options: ReaderSketch.all.indices.map { ($0, ReaderSketch.all[$0].keys.joined()) })
            FigureSteps(notes: (0...sketch.keys.count).map { note(sketch, $0) }) { ReaderSlots(sketch: sketch, typed: $0) }
                .id(picked)
        }
    }

    private func note(_ sketch: ReaderSketch, _ typed: Int) -> String {
        guard typed > 0 else { return lang.t("No key yet.", "Nenhuma tecla ainda.") }
        let key = sketch.keys[typed - 1]
        let whole = lang.t("The command is whole, and runs.", "O comando está inteiro, e roda.")
        switch sketch.answers[typed - 1] {
        case .cancel: return lang.t("`<Esc>` gives up on what was typed.", "O `<Esc>` desiste do que já foi digitado.")
        case .invalid: return lang.t("There is no object called `\(key)`. The keys mean nothing, and the editor forgets them.", "Não existe um objeto `\(key)`. As teclas não querem dizer nada, e o editor as esquece.")
        case .done:
            if key == "0" { return lang.t("With no digit before it, `0` is the motion to column 0. ", "Sem um dígito antes, o `0` é o movimento até a coluna 0. ") + whole }
            let first = Int(sketch.text(in: .count, after: typed)), second = Int(sketch.text(in: .innerCount, after: typed))
            if let first, let second { return lang.t("The counts multiply: \(first) × \(second) = \(lang.many(first * second, "word", "words", "palavra", "palavras")). ", "As contagens se multiplicam: \(first) × \(second) = \(lang.many(first * second, "word", "words", "palavra", "palavras")). ") + whole }
            return whole
        case .pending:
            switch sketch.slots[typed - 1] {
            case .count, .innerCount:
                return key == "0"
                    ? lang.t("After a digit, `0` is one more digit: the count is 10.", "Depois de um dígito, o `0` é mais um dígito: a contagem é 10.")
                    : lang.t("A digit. Another one may come, or the word it counts.", "Um dígito. Pode vir outro, ou a palavra que ele conta.")
            case .op: return lang.t("A verb alone is not a command: the noun is missing.", "Um verbo sozinho não é um comando: falta o substantivo.")
            default:
                return key == "f"
                    ? lang.t("`f` takes a character: which one is missing.", "O `f` leva um caractere: falta dizer qual.")
                    : lang.t("After a verb, `i` opens an object: which one is missing.", "Depois de um verbo, o `i` abre um objeto: falta dizer qual.")
            }
        }
    }
}

private struct ReaderSlots: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    let sketch: ReaderSketch
    let typed: Int

    private static func tint(_ slot: ReaderSketch.Slot) -> Color {
        switch slot {
        case .count, .innerCount: FigureInk.count
        case .op: FigureInk.verb
        case .motion, .char: FigureInk.motion
        }
    }

    private func name(_ slot: ReaderSketch.Slot) -> String {
        switch slot {
        case .count, .innerCount: lang.t("count", "contagem")
        case .op: lang.t("verb", "verbo")
        case .motion: lang.t("noun", "substantivo")
        case .char: lang.t("character", "caractere")
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            // As teclas que ainda não foram apertadas esperam em cima, e cada uma desce para a casa dela.
            HStack(spacing: 5) {
                ForEach(sketch.keys.indices.filter { $0 >= typed || sketch.slots[$0] == nil }, id: \.self) { key($0, tint: $0 < typed ? Theme.fail : nil) }
            }
            .frame(minHeight: 32 * scale.figureScale)
            // Com o texto grande numa coluna estreita, as casas quebram em duas linhas: o nome da casa inteiro vale
            // mais que as cinco lado a lado.
            let s = scale.figureScale
            ViewThatFits(in: .horizontal) {
                ForEach([116, 96, 82, 66], id: \.self) { row(ReaderSketch.Slot.allCases, width: ($0 * s).rounded()) }
                VStack(spacing: 5) {
                    row(Array(ReaderSketch.Slot.allCases.prefix(3)), width: (82 * s).rounded())
                    row(Array(ReaderSketch.Slot.allCases.dropFirst(3)), width: (82 * s).rounded())
                }
            }
            answer
        }
    }

    private func row(_ slots: [ReaderSketch.Slot], width: CGFloat) -> some View {
        HStack(spacing: 5) { ForEach(slots, id: \.self) { slot($0, width: width) } }.fixedSize()
    }

    private func slot(_ slot: ReaderSketch.Slot, width: CGFloat) -> some View {
        let inside = sketch.keys.indices.prefix(typed).filter { sketch.slots[$0] == slot }
        let tint = Self.tint(slot), shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 5) {
            HStack(spacing: 2) { ForEach(inside, id: \.self) { key($0, tint: tint) } }
                .frame(height: 34 * scale.figureScale)
            Text(name(slot))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                .foregroundStyle(inside.isEmpty ? Theme.tertiary : Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
        }
        .padding(.vertical, 7)
        .frame(width: width)
        .background(tint.opacity(inside.isEmpty ? 0.04 : 0.12), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(inside.isEmpty ? 0.3 : 0.6), style: StrokeStyle(lineWidth: 1, dash: inside.isEmpty ? [4, 3] : [])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name(slot))
        .accessibilityValue(sketch.text(in: slot, after: typed))
    }

    private func key(_ index: Int, tint: Color?) -> some View {
        Keycap(key: sketch.keys[index], tint: tint, size: 14).matchedGeometryEffect(id: index, in: space)
    }

    private var answer: some View {
        let status = typed > 0 ? sketch.answers[typed - 1] : .pending
        let tint: Color = switch status {
        case .pending: Theme.warn
        case .done: Theme.pass
        case .cancel, .invalid: Theme.fail
        }
        return ValueChip(name: "parseCommand", value: status.rawValue, tint: tint)
    }
}
