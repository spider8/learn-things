import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The pieces of `CREATE TABLE` linked one by one, and the rows each one leaves in each catalog.
struct CatalogRowsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var command = CatalogRows([.primaryKey])
    @State private var undone = false

    private var k: CGFloat { scale.figureScale }
    private static let perLine = 16, side: CGFloat = 11, gap: CGFloat = 3
    private static let options: [(CatalogRows.Feature, String)] = [
        (.primaryKey, "PRIMARY KEY"), (.identity, "IDENTITY"), (.notNull, "NOT NULL"), (.foreignKey, "REFERENCES"), (.check, "CHECK"), (.text, "obs text"),
    ]

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 8) {
                ForEach(Self.options, id: \.0) { feature, name in
                    FlagChip(name: name, isOn: Binding { command.on.contains(feature) } set: { on in
                        if on { command.on.insert(feature) } else { command.on.remove(feature) }
                    }, tint: tint(feature))
                }
            }
            // Two trays get to have two rows. The leftover space is reserved below, and what comes
            // after doesn't jump.
            VStack(spacing: 5) { ForEach(CatalogRows.catalogs.indices, id: \.self, content: tray) }
                .frame(maxWidth: 460 * k)
                .padding(.bottom, CGFloat(2 - CatalogRows.catalogs.indices.count { command.count(in: $0) > Self.perLine }) * (Self.side + Self.gap) * k)
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("rows written", "linhas escritas"), value: "\(command.total)", tint: TokenPalette.identifier)
                ValueChip(name: lang.t("still valid", "ainda valem"), value: undone ? "0" : "\(command.total)", tint: undone ? Theme.fail : Theme.pass)
                FlagChip(name: "ROLLBACK", isOn: $undone, tint: Theme.fail)
            }
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.25), value: command)
        .animation(.snappy(duration: 0.25), value: undone)
    }

    private func tint(_ feature: CatalogRows.Feature) -> Color {
        switch feature {
        case .table: Theme.secondary
        case .primaryKey: TokenPalette.number
        case .identity: TokenPalette.keyword
        case .notNull: TokenPalette.string
        case .foreignKey: TokenPalette.op
        case .check: TokenPalette.type
        case .text: TokenPalette.identifier
        }
    }

    private func tray(_ catalog: Int) -> some View {
        let marks = command.rows(in: catalog).flatMap { Array(repeating: $0.feature, count: $0.count) }
        let side = Self.side * k, gap = Self.gap * k, lines = marks.count > Self.perLine ? 2 : 1
        return HStack(alignment: .top, spacing: 8) {
            Text(verbatim: CatalogRows.catalogs[catalog]).foregroundStyle(marks.isEmpty ? Theme.tertiary : Theme.text).frame(width: 100 * k, alignment: .leading)
            VStack(alignment: .leading, spacing: gap) {
                ForEach(0..<lines, id: \.self) { line in
                    HStack(spacing: gap) {
                        ForEach(Array(marks.enumerated().dropFirst(line * Self.perLine).prefix(Self.perLine)), id: \.offset) { i, feature in
                            // Two of an FK's four triggers sit on the referenced table.
                            let elsewhere = catalog == 6 && i >= 2, shape = RoundedRectangle(cornerRadius: 2.5)
                            shape.fill(tint(feature).opacity(undone ? 0.1 : elsewhere ? 0.12 : 0.75))
                                .overlay(shape.strokeBorder(tint(feature), style: StrokeStyle(lineWidth: 1.5, dash: elsewhere ? [2.5, 2] : [])).opacity(undone ? 0.5 : 1))
                                .frame(width: side, height: side)
                        }
                    }
                    .frame(height: side)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(verbatim: marks.isEmpty ? "" : "\(marks.count)").monospacedDigit().foregroundStyle(Theme.secondary).strikethrough(undone, color: Theme.fail)
        }
        .font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .medium, design: .monospaced))
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(CatalogRows.catalogs[catalog]): " + lang.many(marks.count, "row", "rows", "linha", "linhas"))
    }

    private var note: String {
        let all = Self.notes(lang)
        return undone ? all[0] : command.on.contains(.foreignKey) ? all[1] : command.on.contains(.text) ? all[2] : command.on.isEmpty ? all[3] : all[4]
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("The rows were written by the same transaction. When it's undone, all of them stop being valid at once, with no cleanup command.",
                "As linhas foram escritas pela mesma transação. Quando ela é desfeita, todas deixam de valer de uma vez, sem nenhum comando de limpeza."),
         lang.t("The foreign key wrote 12 rows. The two dashed triggers belong to `store_customer`, and that's why the command needs a lock **on the other table**.",
                "A chave estrangeira escreveu 12 linhas. As duas triggers tracejadas são da `store_customer`, e por isso o comando precisa de um lock **na outra tabela**."),
         lang.t("A single `text` column cost 18 rows, more than twice the primary key. With it comes the TOAST table, with its columns and its index.",
                "Uma única coluna `text` custou 18 linhas, mais que o dobro da chave primária. Com ela vem a tabela TOAST, com colunas e índice próprios."),
         lang.t("A table with three plain columns already takes 15 rows: 12 of fixed cost and one per column.",
                "Uma tabela com três colunas simples já custa 15 linhas: 12 de custo fixo e uma por coluna."),
         lang.t("Each color is one piece of the command, and its rows spread over several catalogs. Turn on the foreign key, and then the text column.",
                "Cada cor é um pedaço do comando, e as linhas dele se espalham por vários catálogos. Ligue a chave estrangeira, e depois a coluna de texto.")]
    }
}
