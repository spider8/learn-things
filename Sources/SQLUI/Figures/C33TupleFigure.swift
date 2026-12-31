import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os bytes de uma tupla, de oito em oito, cortados coluna por coluna pelo que `pg_attribute` diz.
struct TupleReadingFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var tuple = 0
    @State private var catalog = TupleReading.Catalog.real

    var body: some View {
        let reading = TupleReading(tuple: tuple, catalog: catalog)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Tuple", "Tupla"), selection: $tuple, options: (0..<3).map { ($0, "(0,\($0 + 1))") })
                FigurePicker(label: lang.t("The catalog says", "O catálogo diz"), selection: $catalog, options: [
                    (.real, lang.t("the truth", "a verdade")), (.wideID, "id bigint"), (.integerName, "name int4"),
                ])
            }
            FigureSteps(notes: notes(reading), pace: .milliseconds(2600)) { step in TupleStage(reading: reading, step: step) }
                .id([tuple, TupleReading.Catalog.allCases.firstIndex(of: catalog)!])
        }
    }

    private func notes(_ reading: TupleReading) -> [String] {
        [lang.t("These are the \(reading.bytes.count) bytes of the tuple, after the header. Nothing in them says where a column ends.",
                "Estes são os \(reading.bytes.count) bytes da tupla, depois do cabeçalho. Nada neles diz onde uma coluna acaba.")]
            + reading.fields.map { note($0) }
    }

    private func note(_ field: TupleReading.Field) -> String {
        let name = field.column.name
        let skipped = field.padding.isEmpty ? "" : field.padding.count == 1 ? lang.t(" Before it, 1 byte is skipped to align.", " Antes dela, 1 byte é pulado para alinhar.")
            : lang.t(" Before it, \(field.padding.count) bytes are skipped to align.", " Antes dela, \(field.padding.count) bytes são pulados para alinhar.")
        switch field.value {
        case .null: return lang.t("Bit \(name == "active" ? 3 : 1) of the null bitmap is 0. `\(name)` is null and takes **no byte at all**.", "O bit \(name == "active" ? 3 : 1) do bitmap de nulos é 0. `\(name)` é nula e não ocupa **byte nenhum**.")
        case .external: return lang.t("The next byte is `01`, which in a text means \"the value is in the TOAST table\". The reading **can't go on**.", "O byte seguinte é `01`, que num texto quer dizer “o valor está na TOAST”. A leitura **não tem como seguir**.")
        case .beyond(let size): return lang.t("The reading fell in the middle of the text, and took its letters for a size: \(Numbers.integer(size, language: lang)) bytes. The tuple ends **long before that**.",
                                              "A leitura caiu no meio do texto e tomou as letras dele por um tamanho: \(Numbers.integer(size, language: lang)) bytes. A tupla acaba **muito antes disso**.")
        case .read(let text):
            if field.column.length == -1 {
                return lang.t("`name` has `attlen` −1: the size comes in the data itself. The first byte or bytes say **\(field.bytes.count)**, counting themselves.",
                              "`name` tem `attlen` −1: o tamanho vem no próprio dado. O primeiro byte, ou os primeiros, dizem **\(field.bytes.count)**, contando com eles mesmos.")
            }
            let truth = TupleReading(tuple: tuple, catalog: .real).fields.first { $0.column.name == name }
            let wrong = truth?.value != field.value
            if wrong {
                return lang.t("`\(name)` is read from byte \(field.bytes.lowerBound), with \(field.column.length) byte\(field.column.length == 1 ? "" : "s"), and gives **\(text)**. No error, just a wrong value.", "`\(name)` é lida a partir do byte \(field.bytes.lowerBound), com \(field.column.length) byte\(field.column.length == 1 ? "" : "s"), e dá **\(text)**. Nenhum erro, só um valor errado.")
            }
            return lang.t("`\(name)` has \(field.column.length) byte\(field.column.length == 1 ? "" : "s"), and reads **\(text)**.", "`\(name)` tem \(field.column.length) byte\(field.column.length == 1 ? "" : "s"), e vale **\(text)**.") + skipped
        }
    }
}

private struct TupleStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let reading: TupleReading
    let step: Int

    private var k: CGFloat { scale.figureScale }
    private var cut: [TupleReading.Field] { Array(reading.fields.prefix(step)) }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                ForEach(lines, id: \.self) { line in
                    if line < 0 {
                        Text(verbatim: "⋯").font(.system(size: 13 * k, weight: .bold)).foregroundStyle(Theme.secondary).frame(height: 14 * k).accessibilityHidden(true)
                    } else {
                        HStack(spacing: 3) {
                            Text(verbatim: "\(line * 8)").foregroundStyle(Theme.secondary).frame(width: 28 * k, alignment: .trailing)
                            ForEach(line * 8..<line * 8 + 8, id: \.self, content: byte)
                        }
                    }
                }
            }
            .font(.system(size: max(12 * k, 11), weight: .medium, design: .monospaced))
            table
        }
    }

    /// Todas as fileiras de oito, menos o miolo do texto de 200 letras.
    private var lines: [Int] {
        let count = (reading.bytes.count + 7) / 8
        return count <= 5 ? Array(0..<count) : [0, 1, 2, -1, count - 2, count - 1]
    }

    private func tint(_ name: String) -> Color {
        switch name {
        case "id": TokenPalette.identifier
        case "name": TokenPalette.string
        case "active": TokenPalette.keyword
        default: TokenPalette.number
        }
    }

    private func byte(_ at: Int) -> some View {
        let owner = cut.first { $0.bytes.contains(at) }, skipped = cut.contains { $0.padding.contains(at) }
        let color = owner.map { $0.broken ? Theme.fail : tint($0.column.name) } ?? Theme.tertiary, shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Text(verbatim: (reading.bytes[at] < 16 ? "0" : "") + String(reading.bytes[at], radix: 16))
            .foregroundStyle(skipped ? Theme.tertiary : Theme.text)
            .frame(width: 32 * k, height: 25 * k)
            .background(color.opacity(owner == nil ? 0.06 : 0.25), in: shape)
            .overlay(shape.strokeBorder(color.opacity(owner == nil ? 0.35 : 0.8), style: StrokeStyle(lineWidth: 1, dash: skipped ? [3, 3] : [])))
    }

    private var table: some View {
        VStack(spacing: 3) {
            row(["attname", "attlen", "attalign", lang.t("value read", "valor lido")], color: Theme.secondary, lit: false)
            ForEach(Array(reading.fields.enumerated()), id: \.offset) { i, field in
                let done = i < step
                row([field.column.name, "\(field.column.length)".replacingOccurrences(of: "-", with: "−"), String(field.column.align), done ? value(field) : ""], color: done && field.broken ? Theme.fail : tint(field.column.name), lit: i == step - 1)
            }
            ForEach(reading.fields.count..<4, id: \.self) { i in
                row([i == 2 ? "active" : "total", i == 2 ? "1" : "8", i == 2 ? "c" : "d", step == reading.fields.count ? lang.t("never read", "não é lida") : ""], color: Theme.tertiary, lit: false)
            }
        }
        .frame(maxWidth: 400 * k)
    }

    private func value(_ field: TupleReading.Field) -> String {
        switch field.value {
        case .null: "NULL"
        case .read(let text): text.count > 20 ? "xxxxxx… (\(text.count))" : text
        case .external, .beyond: "?"
        }
    }

    private func row(_ cells: [String], color: Color, lit: Bool) -> some View {
        HStack(spacing: 6) {
            Text(verbatim: cells[0]).foregroundStyle(color).fontWeight(.semibold).frame(width: 62 * k, alignment: .leading)
            Text(verbatim: cells[1]).frame(width: 48 * k)
            Text(verbatim: cells[2]).frame(width: 62 * k)
            Text(verbatim: cells[3]).fontWeight(.semibold).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: max(11.5 * k, Theme.minimumSize), design: .monospaced)).lineLimit(1).minimumScaleFactor(0.85)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(color.opacity(lit ? 0.18 : 0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
