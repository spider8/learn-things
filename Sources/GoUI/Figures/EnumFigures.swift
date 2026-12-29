import GoCore
import LearnCore
import LearnUI
import SwiftUI

/// Constantes em sequência: o contador das linhas e as opções que ocupam um bit cada.
enum EnumFigures: String, FigureGroup {
    case iotaLines = "iota-lines"
    case bitFlags = "bit-flags"

    var body: some View {
        switch self {
        case .iotaLines: IotaLinesFigure()
        case .bitFlags: BitFlagsFigure()
        }
    }
}

// MARK: iota

private struct IotaLinesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var rule = IotaSketch.Rule.fromOne
    @State private var inserted = false

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Expression", "Conta"), selection: $rule, options: IotaSketch.Rule.allCases.map { ($0, $0.expression) })
                Toggle(isOn: $inserted) { Text(lang.t("insert a line in the middle", "inserir uma linha no meio")) }
                    .toggleStyle(.button)
                    .controlSize(.small)
            }
            ZStack(alignment: .top) {
                ForEach(IotaSketch.Rule.allCases, id: \.self) { table(sketch($0, inserted: true), before: nil).hidden().accessibilityHidden(true) }
                table(sketch(rule, inserted: inserted), before: inserted ? sketch(rule, inserted: false) : nil)
            }
            .animation(still ? nil : .smooth(duration: 0.4), value: inserted)
            FigureNote(note(rule, inserted), reserving: IotaSketch.Rule.allCases.flatMap { [note($0, false), note($0, true)] }, lines: .center).frame(maxWidth: 560)
        }
    }

    private func names(_ rule: IotaSketch.Rule) -> (lines: [String], new: String) {
        switch rule {
        case .plain: (lang == .pt ? ["Pendente", "Pago", "Enviado", "Entregue"] : ["Pending", "Paid", "Shipped", "Delivered"], lang.t("InReview", "EmAnalise"))
        case .fromOne: (lang == .pt ? ["Baixa", "Alta", "Urgente"] : ["Low", "High", "Urgent"], lang.t("Medium", "Media"))
        case .bytes: (["_", "KB", "MB", "GB"], "TB")
        case .bits: (lang == .pt ? ["Ler", "Escrever", "Executar"] : ["Read", "Write", "Execute"], lang.t("List", "Listar"))
        }
    }

    private func sketch(_ rule: IotaSketch.Rule, inserted: Bool) -> IotaSketch {
        let names = names(rule)
        return IotaSketch(rule, names: names.lines, inserted: inserted ? names.new : nil)
    }

    private func table(_ sketch: IotaSketch, before: IotaSketch?) -> some View {
        let s = scale.figureScale
        return VStack(spacing: 4) {
            HStack(spacing: 10) {
                heading("const").frame(width: 164 * s, alignment: .leading)
                heading("iota").frame(width: 34 * s)
                heading(lang.t("value", "valor")).frame(width: 116 * s, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            ForEach(Array(sketch.lines.enumerated()), id: \.element.name) { index, line in
                row(line, code: sketch.written(index), old: before?.lines.first { $0.name == line.name }?.value, rule: sketch.rule)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
    }

    private func heading(_ text: String) -> some View {
        Text(verbatim: text).font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.secondary)
    }

    private func row(_ line: IotaSketch.Line, code: String, old: Int?, rule: IotaSketch.Rule) -> some View {
        let s = scale.figureScale, dropped = line.name == "_", moved = old.map { $0 != line.value } ?? false && !dropped
        let tint = line.inserted ? TokenPalette.identifier : moved ? Theme.warn : Theme.tertiary
        return HStack(spacing: 10) {
            Text(verbatim: code)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: line.inserted ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(Theme.text)
                .frame(width: 164 * s, alignment: .leading)
            Text(verbatim: "\(line.iota)")
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(TokenPalette.number)
                .contentTransition(.numericText())
                .frame(width: 34 * s)
            VStack(alignment: .trailing, spacing: 0) {
                Text(moved ? lang.t("was \(old!.formatted(.number.grouping(.never)))", "era \(old!.formatted(.number.grouping(.never)))") : dropped ? " " : rule.expression.replacingOccurrences(of: "iota", with: "\(line.iota)"))
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(moved ? Theme.warn : Theme.secondary)
                Text(verbatim: dropped ? lang.t("dropped", "descartado") : "\(line.value)")
                    .font(Theme.scaled(dropped ? 11 : 13, scale: scale, maxFactor: 1.4, weight: .semibold, design: dropped ? .default : .monospaced))
                    .foregroundStyle(dropped ? Theme.secondary : moved ? Theme.warn : Theme.text)
                    .contentTransition(.numericText())
            }
            .frame(width: 116 * s, alignment: .trailing)
        }
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(height: 36 * s)
        .tintedBox(tint, lit: line.inserted || moved)
        .accessibilityElement(children: .combine)
    }

    private func note(_ rule: IotaSketch.Rule, _ inserted: Bool) -> String {
        let new = "`\(names(rule).new)`"
        guard inserted else {
            switch rule {
            case .plain: return lang.t("A line without a value repeats the expression above it, and `iota` is always the number of the line.", "Uma linha sem valor repete a conta de cima, e o `iota` é sempre o número da linha.")
            case .fromOne: return lang.t("The repeated expression is `iota + 1`: the count starts at 1, and 0 is left for whoever forgot to choose.", "A conta repetida é `iota + 1`: a contagem começa em 1, e o 0 sobra para quem se esqueceu de escolher.")
            case .bytes: return lang.t("`_` drops the line where `iota` is 0. From there on, each line is 1024 times the one above.", "O `_` descarta a linha em que o `iota` é 0. Daí em diante, cada linha vale 1024 vezes a de cima.")
            case .bits: return lang.t("Each line shifts the 1 one place further: every option gets a bit of its own.", "Cada linha empurra o 1 uma casa adiante: toda opção ganha um bit só dela.")
            }
        }
        return rule == .bytes
            ? lang.t("\(new) went in the wrong place and took the value of `MB`. The position is what counts, not the name.", "O \(new) entrou no lugar errado e ficou com o valor do `MB`. O que conta é a posição, e não o nome.")
            : lang.t("\(new) went in, and everything below it changed number. If the old numbers were saved in a file or a database, they now mean something else. A new line goes at the end.", "\(new) entrou, e tudo abaixo mudou de número. Se os números antigos estavam gravados num arquivo ou num banco, agora querem dizer outra coisa. Linha nova vai no fim.")
    }
}

// MARK: Um bit por opção

private struct BitFlagsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var flags = FlagSketch(mine: 0b011, asked: 0b110)
    @State private var operation = FlagSketch.Operation.and

    private var mine: String { lang.t("mine", "minha") }
    private var asked: String { lang.t("other", "outra") }
    /// O bit de maior valor fica à esquerda, como num número.
    private var options: [(bit: Int, name: String)] { [(4, lang.t("Execute", "Executar")), (2, lang.t("Write", "Escrever")), (1, lang.t("Read", "Ler"))] }

    var body: some View {
        let s = scale.figureScale
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Conta"), selection: $operation, options: FlagSketch.Operation.allCases.map { ($0, "\(mine) \($0.rawValue) \(asked)") })
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Color.clear.frame(width: 62 * s, height: 1)
                    ForEach(options, id: \.bit) { option in
                        VStack(spacing: 0) {
                            Text(verbatim: option.name).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.text)
                            Text(verbatim: "\(option.bit)").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4).monospacedDigit()).foregroundStyle(Theme.secondary)
                        }
                        .frame(width: 62 * s)
                    }
                    Color.clear.frame(width: 34 * s, height: 1)
                }
                .accessibilityHidden(true)
                line(mine, flags.mine, tint: TokenPalette.identifier) { flags.mine ^= $0 }
                line(asked, flags.asked, tint: TokenPalette.type) { flags.asked ^= $0 }
                Rectangle().fill(Theme.hairline).frame(width: 330 * s, height: 1).padding(.vertical, 2)
                line(operation.rawValue, flags.result(operation), tint: Theme.pass, flip: nil)
            }
            FigureNote(note(operation), reserving: FlagSketch.Operation.allCases.map(note), lines: .center).frame(maxWidth: 520)
            FlowLayout(spacing: 10) {
                question("\(mine)&\(asked) != 0", lang.t("has any of them", "tem alguma"), flags.hasAny)
                question("\(mine)&\(asked) == \(asked)", lang.t("has all of them", "tem todas"), flags.hasAll)
            }
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: flags)
        .animation(still ? nil : .smooth(duration: 0.3), value: operation)
    }

    private func line(_ name: String, _ value: Int, tint: Color, flip: ((Int) -> Void)?) -> some View {
        let s = scale.figureScale
        return HStack(spacing: 8) {
            Text(verbatim: name)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(tint)
                .frame(width: 62 * s, alignment: .trailing)
            ForEach(options, id: \.bit) { option in
                let isOn = value & option.bit != 0
                if let flip {
                    Button { flip(option.bit) } label: { bit(isOn, tint: tint).contentShape(.rect) }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(name), \(option.name)")
                        .accessibilityValue(isOn ? lang.t("on", "ligado") : lang.t("off", "desligado"))
                } else {
                    bit(isOn, tint: tint)
                        .accessibilityElement()
                        .accessibilityLabel(lang.t("result, \(option.name)", "resultado, \(option.name)"))
                        .accessibilityValue(isOn ? lang.t("on", "ligado") : lang.t("off", "desligado"))
                }
            }
            Text(verbatim: "\(value)")
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                .contentTransition(.numericText())
                .frame(width: 34 * s)
        }
    }

    private func bit(_ isOn: Bool, tint: Color) -> some View {
        Text(verbatim: isOn ? "1" : "0")
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
            .foregroundStyle(isOn ? Theme.text : Theme.secondary)
            .contentTransition(.numericText())
            .frame(width: 62 * scale.figureScale, height: 34 * scale.figureScale)
            .tintedBox(tint, lit: isOn)
    }

    private func question(_ code: String, _ meaning: String, _ answer: Bool) -> some View {
        let tint = answer ? Theme.pass : Theme.fail
        return HStack(spacing: 8) {
            Image(systemName: answer ? "checkmark.circle.fill" : "xmark.circle.fill").font(Theme.scaled(14, scale: scale, maxFactor: 1.4)).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: code).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced)).foregroundStyle(Theme.text)
                Text(verbatim: "\(meaning): \(answer)").font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            }
        }
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .tintedBox(tint)
        .accessibilityElement(children: .combine)
    }

    private func note(_ operation: FlagSketch.Operation) -> String {
        switch operation {
        case .or: lang.t("`|` joins: a bit is on in the result if it is on in either of them.", "O `|` junta: o bit fica ligado se estiver ligado em qualquer uma das duas.")
        case .and: lang.t("`&` keeps what the two have in common: a bit is on only if it is on in both.", "O `&` deixa o que as duas têm em comum: o bit só fica ligado se estiver ligado nas duas.")
        case .clear: lang.t("`&^` clears: whatever is on in `\(asked)` goes off in `\(mine)`, and the rest stays as it was.", "O `&^` desliga: o que está ligado em `\(asked)` sai de `\(mine)`, e o resto fica como estava.")
        case .toggle: lang.t("`^` flips: whatever is on in `\(asked)` changes sides in `\(mine)`, from on to off or from off to on.", "O `^` inverte: o que está ligado em `\(asked)` troca de lado em `\(mine)`, de ligado para desligado ou o contrário.")
        }
    }
}
