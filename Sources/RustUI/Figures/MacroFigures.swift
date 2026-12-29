import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// O que uma `macro_rules!` casa e o que ela escreve no lugar da chamada.
enum MacroFigures: String, FigureGroup {
    case expansion = "macro-expansion"

    var body: some View {
        switch self {
        case .expansion: ExpansionFigure()
        }
    }
}

/// A chamada `mapa!` do capítulo com um número de pares, e o código que ela vira.
nonisolated struct MapCall: Hashable, Sendable {
    struct Pair: Hashable, Sendable {
        let key: String
        let value: String
    }

    static let pairs = [Pair(key: "\"Ana\"", value: "9"), Pair(key: "\"Bia\"", value: "10"), Pair(key: "\"Rui\"", value: "7")]

    let count: Int
    let trailing: Bool
    var pairs: ArraySlice<Pair> { Self.pairs.prefix(count) }
    /// A vírgula final só tem lugar depois de um par.
    var hasTrailingComma: Bool { trailing && count > 0 }

    static func name(_ lang: AppLanguage) -> String { lang.t("map!", "mapa!") }

    func call(_ lang: AppLanguage) -> String {
        Self.name(lang) + " { " + pairs.map { "\($0.key) => \($0.value)" }.joined(separator: ", ") + (hasTrailingComma ? ", }" : count == 0 ? "}" : " }")
    }

    /// O código gerado, uma linha por instrução.
    func expansion(inserts: Int? = nil) -> [String] {
        ["{", "    let mut m = HashMap::new();"] + pairs.prefix(inserts ?? count).map { "    m.insert(\($0.key), \($0.value));" } + ["    m", "}"]
    }
}

/// `dobro!(1 + 2)`: o que o Rust gera, e o que uma macro que cola texto geraria.
nonisolated enum DoubleCall {
    static let argument = "1 + 2"
    static let rust = (code: "(1 + 2) * 2", value: 6)
    static let pasted = (code: "1 + 2 * 2", value: 5)
}

private struct ExpansionFigure: View {
    private enum Example: Hashable { case pairs(Int), double }

    @Environment(\.appLanguage) private var lang
    @State private var example = Example.pairs(2)
    @State private var trailing = true
    /// Depois de mexer num controle, a figura abre no resultado.
    @State private var touched = false

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 10) {
                FigurePicker(label: lang.t("Call", "Chamada"), selection: Binding(get: { example }, set: { example = $0; touched = true }), options:
                    [(.pairs(0), lang.t("no pair", "nenhum par")), (.pairs(1), lang.t("1 pair", "1 par")), (.pairs(2), lang.t("2 pairs", "2 pares")), (.pairs(3), lang.t("3 pairs", "3 pares")),
                     (.double, lang.t("double!(1 + 2)", "dobro!(1 + 2)"))])
            }
            switch example {
            case .pairs(let count):
                let call = MapCall(count: count, trailing: trailing)
                Toggle(lang.t("comma after the last pair", "vírgula depois do último par"), isOn: Binding(get: { trailing }, set: { trailing = $0; touched = true }))
                    .controlSize(.small).disabled(count == 0)
                let notes = mapNotes(call)
                FigureSteps(notes: notes, start: touched ? notes.count - 1 : 0) { MapStage(call: call, step: $0) }.id(call)
            case .double:
                FigureSteps(notes: doubleNotes) { DoubleStage(step: $0) }
            }
        }
    }

    private func mapNotes(_ call: MapCall) -> [String] {
        let ordinals = [lang.t("first", "primeira"), lang.t("second", "segunda"), lang.t("third", "terceira")]
        let pairs = call.pairs.enumerated().map { index, pair in
            lang.t("The \(ordinals[index]) repetition matches: `$key` is \(pair.key) and `$val` is \(pair.value).",
                   "A \(ordinals[index]) repetição casa: `$chave` é \(pair.key) e `$valor` é \(pair.value).")
        }
        return [lang.t("The compiler lays the call over the pattern, from left to right.", "O compilador põe a chamada sobre o padrão, da esquerda para a direita.")]
            + (call.count == 0 ? [lang.t("Zero repetitions also match: `*` means \"zero or more\".", "Zero repetições também casam: o `*` quer dizer \"zero ou mais\".")] : pairs)
            + (call.hasTrailingComma ? [lang.t("`$(,)?` takes the comma that was left over. Without that piece, this call wouldn't match.", "O `$(,)?` recebe a vírgula que sobrou. Sem esse pedaço, a chamada não casaria.")] : [])
            + [call.count == 0
                ? lang.t("The body is copied with no `insert` at all, and the map comes out empty.", "O corpo é copiado sem nenhum `insert`, e o mapa sai vazio.")
                : lang.t("The body is copied, and what is between `$(` and `)*` comes out once per repetition.", "O corpo é copiado, e o que está entre `$(` e `)*` sai uma vez para cada repetição.")]
    }

    private var doubleNotes: [String] {
        [
            lang.t("The pattern asks for one expression, `$x:expr`.", "O padrão pede uma expressão, `$x:expr`."),
            lang.t("`1 + 2` is captured whole, as a single piece.", "`1 + 2` é capturado inteiro, como uma peça só."),
            lang.t("In the body, the piece goes in as it was captured, and the result is 6. Pasting only the text would give 5.",
                   "No corpo, a peça entra como foi capturada, e o resultado é 6. Colar só o texto daria 5."),
        ]
    }
}

/// O código de cada captura leva a mesma cor na chamada, no padrão e no código gerado.
private enum CaptureInk {
    @MainActor static let key = RoleInk.shared
    @MainActor static let value = RoleInk.value
}

private struct MapStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    let call: MapCall
    let step: Int

    private var pairSteps: Int { max(call.count, 1) }
    /// A repetição que casa agora, ou nenhuma.
    private var current: Int? { call.count > 0 && (1...call.count).contains(step) ? step - 1 : nil }
    private var matched: Int { min(max(step, 0), call.count) }
    private var onComma: Bool { call.hasTrailingComma && step == pairSteps + 1 }
    private var expanded: Bool { step == pairSteps + (call.hasTrailingComma ? 2 : 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            section(lang.t("Call", "Chamada")) { callRow }
            section(lang.t("Pattern", "Padrão")) { patternRow }
            section(lang.t("Generated code", "Código gerado")) { generated }
        }
        .frame(width: 340 * scale.figureScale, alignment: .leading)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            content()
        }
        .accessibilityElement(children: .combine)
    }

    private var callRow: some View {
        FlowLayout(spacing: 5) {
            Mono(MapCall.name(lang) + " {", weight: .semibold).padding(.vertical, 6.5)
            ForEach(Array(call.pairs.enumerated()), id: \.offset) { index, pair in
                HStack(spacing: 2) {
                    HStack(spacing: 5) {
                        FieldChip(pair.key, tint: CaptureInk.key, lit: index < matched)
                        Mono("=>", color: Theme.secondary)
                        FieldChip(pair.value, tint: CaptureInk.value, lit: index < matched)
                    }
                    .padding(3)
                    .background { if current == index { RoundedRectangle(cornerRadius: 6).fill(accent.opacity(0.18)) } }
                    if index < call.count - 1 { Mono(",") }
                    else if call.hasTrailingComma { FieldChip(",", tint: accent, lit: onComma || expanded) }
                }
            }
            Mono("}", weight: .semibold).padding(.vertical, 6.5)
        }
    }

    private var patternRow: some View {
        HStack(spacing: 5) {
            HStack(spacing: 5) {
                Mono("$(", color: Theme.secondary)
                FieldChip(lang.t("$key:expr", "$chave:expr"), tint: CaptureInk.key, lit: current != nil)
                Mono("=>", color: Theme.secondary)
                FieldChip(lang.t("$val:expr", "$valor:expr"), tint: CaptureInk.value, lit: current != nil)
                Mono("),*", color: Theme.secondary)
            }
            .padding(3)
            .background { if current != nil || (call.count == 0 && step == 1) { RoundedRectangle(cornerRadius: 6).fill(accent.opacity(0.18)) } }
            FieldChip("$(,)?", tint: accent, lit: onComma)
        }
    }

    private var generated: some View {
        ZStack(alignment: .topLeading) {
            CodeText(MapCall(count: 3, trailing: false).expansion().joined(separator: "\n")).hidden().accessibilityHidden(true)
            CodeText(call.expansion().joined(separator: "\n"))
                .opacity(expanded ? 1 : 0)
                .accessibilityHidden(!expanded)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.rowRadius).strokeBorder(expanded ? accent.opacity(0.7) : Theme.hairline))
    }
}

private struct DoubleStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let step: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                Mono(lang.t("double!(", "dobro!("), weight: .semibold)
                piece(lit: step > 0)
                Mono(")", weight: .semibold)
            }
            HStack(spacing: 5) {
                FieldChip("$x:expr", tint: CaptureInk.key, lit: step == 1)
                Mono("=>", color: Theme.secondary)
                Mono("$x * 2")
            }
            HStack(alignment: .top, spacing: 12) {
                result(lang.t("Rust: the whole piece", "Rust: a peça inteira"), value: DoubleCall.rust.value, good: true) {
                    HStack(spacing: 5) { piece(lit: true); Mono("* 2") }
                }
                result(lang.t("C: only the text", "C: só o texto"), value: DoubleCall.pasted.value, good: false) {
                    HStack(spacing: 5) { Mono("1 +"); FieldChip("2 * 2", tint: Theme.warn, lit: true) }
                }
            }
            .opacity(step == 2 ? 1 : 0)
            .accessibilityHidden(step != 2)
        }
        .frame(minHeight: 150 * scale.figureScale)
    }

    private func piece(lit: Bool) -> some View { FieldChip(DoubleCall.argument, tint: CaptureInk.key, lit: lit) }

    private func result(_ title: String, value: Int, good: Bool, @ViewBuilder code: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title)
            code()
            Mono("= \(value)", size: 15, color: good ? Theme.pass : Theme.warn, weight: .bold)
        }
        .frame(width: 150 * scale.figureScale, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
