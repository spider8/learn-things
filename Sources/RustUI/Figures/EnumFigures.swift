import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Enums e match".
enum EnumFigures: String, FigureGroup {
    case funnel = "match-funnel"
    case layout = "enum-layout"

    var body: some View {
        switch self {
        case .funnel: FunnelFigure()
        case .layout: EnumLayoutFigure()
        }
    }
}

// MARK: - O enum na memória

/// O que um trecho de um enum guarda.
nonisolated enum EnumPart: Equatable {
    /// Só diz qual variante é.
    case tag
    case data
    /// Um dado que, por não poder ter certos valores, também diz qual variante é.
    case both
    case unused
}

nonisolated struct EnumChunk {
    let at: Int, count: Int
    let part: EnumPart
    let name: String
    /// Os bytes, quando são sempre os mesmos. Um endereço não é.
    var bytes: [String] = []
}

/// Os tipos e valores da figura, com os bytes que este rustc grava. O teste despeja a memória de cada valor
/// e compara.
nonisolated enum EnumLayouts {
    struct Value {
        let code: String
        let chunks: [EnumChunk]
    }

    struct Kind {
        let name: String
        let size: Int
        let values: [Value]
    }

    static func kinds(_ lang: AppLanguage) -> [Kind] {
        let tag = lang.t("tag", "etiqueta"), unused = lang.t("nobody uses it", "ninguém usa")
        let width = lang.t("width", "largura"), height = lang.t("height", "altura"), base = "base", radius = lang.t("radius", "raio")
        func double(_ tail: [String]) -> [String] { Array(repeating: "00", count: 8 - tail.count) + tail }
        func number(_ first: String) -> [String] { [first] + Array(repeating: "00", count: 7) }
        let impossible = lang.t("impossible capacity", "capacidade impossível")
        return [
            Kind(name: lang.t("Shape", "Forma"), size: 24, values: [
                Value(code: lang.t("Circle { radius: 1.0 }", "Circulo { raio: 1.0 }"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .tag, name: tag, bytes: number("00")),
                    EnumChunk(at: 8, count: 8, part: .data, name: radius, bytes: double(["F0", "3F"])),
                    EnumChunk(at: 16, count: 8, part: .unused, name: unused),
                ]),
                Value(code: lang.t("Rectangle { width: 3.0, height: 2.0 }", "Retangulo { largura: 3.0, altura: 2.0 }"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .tag, name: tag, bytes: number("01")),
                    EnumChunk(at: 8, count: 8, part: .data, name: width, bytes: double(["08", "40"])),
                    EnumChunk(at: 16, count: 8, part: .data, name: height, bytes: double(["40"])),
                ]),
                Value(code: lang.t("Triangle { base: 4.0, height: 5.0 }", "Triangulo { base: 4.0, altura: 5.0 }"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .tag, name: tag, bytes: number("02")),
                    EnumChunk(at: 8, count: 8, part: .data, name: base, bytes: double(["10", "40"])),
                    EnumChunk(at: 16, count: 8, part: .data, name: height, bytes: double(["14", "40"])),
                ]),
            ]),
            Kind(name: "Option<u32>", size: 8, values: [
                Value(code: "Some(7)", chunks: [
                    EnumChunk(at: 0, count: 4, part: .tag, name: tag, bytes: ["01", "00", "00", "00"]),
                    EnumChunk(at: 4, count: 4, part: .data, name: "u32", bytes: ["07", "00", "00", "00"]),
                ]),
                Value(code: "None", chunks: [
                    EnumChunk(at: 0, count: 4, part: .tag, name: tag, bytes: ["00", "00", "00", "00"]),
                    EnumChunk(at: 4, count: 4, part: .unused, name: unused),
                ]),
            ]),
            Kind(name: "Option<bool>", size: 1, values: [
                Value(code: "Some(false)", chunks: [EnumChunk(at: 0, count: 1, part: .both, name: "false", bytes: ["00"])]),
                Value(code: "Some(true)", chunks: [EnumChunk(at: 0, count: 1, part: .both, name: "true", bytes: ["01"])]),
                Value(code: "None", chunks: [EnumChunk(at: 0, count: 1, part: .tag, name: "None", bytes: ["02"])]),
            ]),
            Kind(name: "Option<Box<u32>>", size: 8, values: [
                Value(code: "Some(Box::new(7))", chunks: [EnumChunk(at: 0, count: 8, part: .both, name: lang.t("the address of the 7 on the heap", "o endereço do 7 no heap"))]),
                Value(code: "None", chunks: [EnumChunk(at: 0, count: 8, part: .tag, name: lang.t("address zero", "endereço zero"), bytes: number("00"))]),
            ]),
            Kind(name: lang.t("Payment", "Pagamento"), size: 24, values: [
                Value(code: lang.t("Cash", "Dinheiro"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .tag, name: impossible),
                    EnumChunk(at: 8, count: 16, part: .unused, name: unused),
                ]),
                Value(code: lang.t("Transfer { email: \"ana\" }", "Pix { chave: \"ana\" }"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .both, name: lang.t("capacity of the String", "capacidade do String"), bytes: number("03")),
                    EnumChunk(at: 8, count: 16, part: .data, name: lang.t("pointer and len of the String", "ponteiro e len do String")),
                ]),
                Value(code: lang.t("Card { 4242, 3 }", "Cartao { 4242, 3 }"), chunks: [
                    EnumChunk(at: 0, count: 8, part: .tag, name: impossible),
                    EnumChunk(at: 8, count: 2, part: .data, name: "u16", bytes: ["92", "10"]),
                    EnumChunk(at: 10, count: 1, part: .data, name: "u8", bytes: ["03"]),
                    EnumChunk(at: 11, count: 5, part: .unused, name: ""),
                    EnumChunk(at: 16, count: 8, part: .unused, name: unused),
                ]),
            ]),
        ]
    }
}

private struct EnumLayoutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var kind = 0
    @State private var value = 0

    var body: some View {
        let kinds = EnumLayouts.kinds(lang), it = kinds[kind]
        let chosen = it.values[min(value, it.values.count - 1)]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Type", "Tipo"), selection: Binding(get: { kind }, set: { (kind, value) = ($0, 0) }), options: kinds.enumerated().map { ($0.offset, $0.element.name) })
            FigurePicker(label: lang.t("Value", "Valor"), selection: $value, options: it.values.enumerated().map { ($0.offset, short($0.element.code)) }).id(kind)
            CodeLabel(chosen.code, size: 13.5)
            WordGrid(size: it.size, blocks: chosen.chunks.map(block), rows: 3)
            HStack(spacing: 10) {
                ValueChip(name: it.name, value: lang.t(it.size == 1 ? "1 byte" : "\(it.size) bytes", it.size == 1 ? "1 byte" : "\(it.size) bytes"), tint: Theme.text)
            }
            FlowLayout(spacing: 12) {
                ColorKey(lang.t("which variant it is", "qual variante é"), RustInk.tag)
                ColorKey(lang.t("the variant's data", "dado da variante"), RustInk.data)
                ColorKey(lang.t("both at once", "as duas coisas"), RustInk.second)
                ColorKey(lang.t("left over", "sobra"), nil)
            }
            FigureNote(notes[kind], reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .moves(value)
        .moves(kind)
    }

    private func short(_ code: String) -> String { String(code.prefix { $0 != " " }) }

    private func block(_ chunk: EnumChunk) -> ByteBlock {
        let tint: Color? = switch chunk.part {
        case .tag: RustInk.tag
        case .data: RustInk.data
        case .both: RustInk.second
        case .unused: nil
        }
        return ByteBlock(chunk.name, at: chunk.at, count: chunk.count, tint: tint, bytes: chunk.bytes, id: "\(chunk.at)")
    }

    private var notes: [String] {
        [
            lang.t("The type has room for the tag and for the largest variant. The circle uses less, and takes up the same 24 bytes.",
                   "O tipo tem espaço para a etiqueta e para a maior variante. O círculo usa menos, e ocupa os mesmos 24 bytes."),
            lang.t("Every one of the 4 billion values of a `u32` is valid. There is none to spare for `None`, and the tag needs bytes of its own.",
                   "Todos os 4 bilhões de valores de um `u32` valem. Não sobra nenhum para o `None`, e a etiqueta precisa de bytes só dela."),
            lang.t("A `bool` is 0 or 1, and one byte can hold 256 values. `None` took the 2.",
                   "Um `bool` é 0 ou 1, e num byte cabem 256 valores. O `None` ficou com o 2."),
            lang.t("A `Box` never holds address zero. `None` is that zero, and the `Option` costs nothing.",
                   "Um `Box` nunca guarda o endereço zero. O `None` é esse zero, e o `Option` não custa nada."),
            lang.t("No `String` reaches a capacity that large. The other two variants use those numbers, and the enum is the size of its `String`.",
                   "Nenhum `String` chega a uma capacidade tão grande. As outras duas variantes usam esses números, e o enum tem o tamanho do `String`."),
        ]
    }
}

// MARK: - O valor desce pelos braços

/// O `match` do texto, com os braços fora de ordem ou faltando. O teste compila as quatro versões e roda a
/// que o texto mostra.
nonisolated struct Funnel: Equatable {
    enum Arm: Hashable { case cash, transfer, full, installments }

    enum Value: CaseIterable {
        case cash, transfer, single, three

        func code(_ lang: AppLanguage) -> String {
            switch self {
            case .cash: lang.t("Cash", "Dinheiro")
            case .transfer: lang.t("Transfer { email: \"ana\" }", "Pix { chave: \"ana\" }")
            case .single: lang.t("Card { 4242, installments: 1 }", "Cartao { 4242, parcelas: 1 }")
            case .three: lang.t("Card { 4242, installments: 3 }", "Cartao { 4242, parcelas: 3 }")
            }
        }

        func fits(_ arm: Arm) -> Bool {
            switch (self, arm) {
            case (.cash, .cash), (.transfer, .transfer), (.single, .full), (.single, .installments), (.three, .installments): true
            default: false
            }
        }
    }

    var generalFirst = false
    var withoutCash = false

    var arms: [Arm] { (withoutCash ? [] : [.cash]) + [.transfer] + (generalFirst ? [.installments, .full] : [.full, .installments]) }

    /// Os braços que o valor testa, até o primeiro que serve.
    func tried(_ value: Value) -> Int { (arms.firstIndex(where: value.fits) ?? arms.count - 1) + 1 }

    static func pattern(_ arm: Arm, _ lang: AppLanguage) -> String {
        switch arm {
        case .cash: lang.t("Cash", "Dinheiro")
        case .transfer: lang.t("Transfer { email }", "Pix { chave }")
        case .full: lang.t("Card { last_digits, installments: 1 }", "Cartao { final_do_numero, parcelas: 1 }")
        case .installments: lang.t("Card { last_digits, installments }", "Cartao { final_do_numero, parcelas }")
        }
    }

    static func error(_ lang: AppLanguage) -> String { "error[E0004]: non-exhaustive patterns: `&\(lang.t("Payment::Cash", "Pagamento::Dinheiro"))` not covered" }
    static let warning = "warning: unreachable pattern: no value can reach this"
}

private struct FunnelFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var funnel = Funnel()
    @State private var value = Funnel.Value.three

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Value", "Valor"), selection: $value, options: Funnel.Value.allCases.map { ($0, $0.code(lang)) })
            FlowLayout(spacing: 16) {
                FigureSwitch(lang.t("general card first", "cartão geral primeiro"), isOn: $funnel.generalFirst)
                FigureSwitch(lang.t("remove the `Cash` arm", "tirar o braço `Dinheiro`"), isOn: $funnel.withoutCash)
            }
            RustcSays(outcome, reserving: [.fails(Funnel.error(lang)), .warns(Funnel.warning)])
            // Sem um dos braços o valor não importa: nada desce.
            SameHeight(funnel.withoutCash ? nil : value, among: Funnel.Value.allCases + [nil]) { value in
                if let value {
                    FigureSteps(notes: notes(value), pace: .milliseconds(1000)) { arms(at: $0) }.id(funnel.generalFirst)
                } else {
                    VStack(spacing: 14) {
                        arms(at: nil)
                        FigureNote(lang.t("The program was not even built, so no value goes down. The arm that is missing is named in the message.",
                                          "O programa nem chegou a existir, e nenhum valor desce. O braço que falta tem o nome na mensagem."), lines: .center)
                            .frame(maxWidth: 560)
                    }
                }
            }
        }
    }

    private var outcome: RustcSays.Outcome {
        if funnel.withoutCash { return .fails(Funnel.error(lang)) }
        return funnel.generalFirst ? .warns(Funnel.warning) : .compiles(lang.t("Compiles. The four arms cover every payment.", "Compila. Os quatro braços cobrem todo pagamento."))
    }

    private func notes(_ value: Funnel.Value) -> [String] {
        (0..<funnel.tried(value)).map { index in
            let arm = funnel.arms[index]
            guard value.fits(arm) else {
                return switch (value, arm) {
                case (.three, .full): lang.t("It is a card, but the pattern asks for `installments` to be 1. It goes on.", "É um cartão, mas o padrão exige `parcelas` igual a 1. Segue descendo.")
                default: lang.t("Another variant. It goes on.", "É outra variante. Segue descendo.")
                }
            }
            return switch arm {
            case .cash: lang.t("It fits. This variant has no data, and the pattern creates no name.", "Serve. Esta variante não tem dado, e o padrão não cria nome nenhum.")
            case .transfer: lang.t("It fits, and the pattern gives the name `email` to what was inside.", "Serve, e o padrão dá o nome `chave` ao que estava dentro.")
            case .full: lang.t("It fits: the 1 was a requirement, and `last_digits` is a new name.", "Serve: o 1 era uma exigência, e `final_do_numero` é um nome novo.")
            case .installments where funnel.generalFirst && value == .single:
                lang.t("The general pattern fits any card and got there first. The arm for paying in full never runs.", "O padrão geral serve para qualquer cartão e chegou antes. O braço do pagamento à vista nunca roda.")
            case .installments: lang.t("Any card fits here. The two pieces of data got names, and nobody below is tested.", "Qualquer cartão serve aqui. Os dois dados ganharam nome, e ninguém abaixo é testado.")
            }
        }
    }

    // MARK: Os braços

    private func arms(at step: Int?) -> some View {
        let s = scale.figureScale
        let row = 40 * s
        return ViewThatFits(in: .horizontal) {
            ladder(step, row: row, size: 12.5)
            ladder(step, row: row, size: 11)
            ladder(step, row: row, size: 10)
        }
        .frame(height: row * 4 + 6)
    }

    private func ladder(_ step: Int?, row: CGFloat, size: CGFloat) -> some View {
        let s = scale.figureScale
        return HStack(alignment: .top, spacing: 8) {
            ZStack(alignment: .top) {
                Capsule().fill(Theme.progressTrack).frame(width: 3)
                Circle().fill(RustInk.data)
                    .overlay(Image(systemName: "arrow.down").font(.system(size: 9 * s, weight: .bold)).foregroundStyle(Theme.panel).accessibilityHidden(true))
                    .frame(width: 20 * s, height: 20 * s)
                    .offset(y: CGFloat(step ?? 0) * row + (row - 6 - 20 * s) / 2)
                    .opacity(step == nil ? 0 : 1)
            }
            .frame(width: 20 * s, height: row * CGFloat(funnel.arms.count) - 6)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(funnel.arms.enumerated()), id: \.element) { index, arm in
                    armRow(arm, index: index, step: step, size: size).frame(height: row - 6)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .combine)
    }

    private func armRow(_ arm: Funnel.Arm, index: Int, step: Int?, size: CGFloat) -> some View {
        let here = index == step, matched = here && value.fits(arm)
        let passed = step.map { index < $0 } ?? false
        let unreachable = funnel.generalFirst && !funnel.withoutCash && arm == .full
        let tint = matched ? Theme.pass : here ? RustInk.data : Theme.tertiary
        return HStack(spacing: 8) {
            CodeLabel(Funnel.pattern(arm, lang) + " =>", color: here ? Theme.text : Theme.secondary, size: size, strong: matched)
            Spacer(minLength: 0)
            Group {
                if unreachable { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warn).accessibilityLabel(lang.t("never reached", "nunca é alcançado")) }
                else if matched { Image(systemName: "checkmark").foregroundStyle(Theme.pass).accessibilityLabel(lang.t("matches", "casa")) }
                else if passed || here { Image(systemName: "xmark").foregroundStyle(Theme.secondary).accessibilityLabel(lang.t("doesn't match", "não casa")) }
                else { Color.clear }
            }
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold))
            .frame(width: 16 * scale.figureScale, height: 14 * scale.figureScale)
        }
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity)
        .inkBox(tint, lit: here, dashed: unreachable)
        .opacity(passed ? 0.65 : 1)
    }
}
