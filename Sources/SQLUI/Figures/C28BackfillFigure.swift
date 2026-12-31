import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The table file during the backfill: what is batch and what is pause.
struct BackfillFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var way = BackfillSpace.Way.batches
    /// How many pages each square stands for.
    private static let unit = 200.0

    var body: some View {
        let space = BackfillSpace(way)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Backfill", "Backfill"), selection: $way, options: [
                (.once, lang.t("all at once", "de uma vez")), (.batches, lang.t("20 batches", "20 lotes")), (.vacuumed, lang.t("20 batches, with VACUUM", "20 lotes, com VACUUM")),
            ])
            FigureSteps(notes: space.shown.map { note(space.moments[$0]) }, pace: .milliseconds(2200)) { step in
                let now = space.moments[space.shown[step]]
                VStack(spacing: 12) {
                    PageMix(parts: parts(now), most: Int((BackfillSpace.before + BackfillSpace.written) / Self.unit))
                    FlowLayout(spacing: 12) {
                        FigureKey(swatch: .fill(TokenPalette.keyword.opacity(0.75)), text: lang.t("without `name`", "sem `name`"))
                        FigureKey(swatch: .fill(Theme.pass.opacity(0.8)), text: lang.t("with `name`", "com `name`"))
                        FigureKey(swatch: .fill(Theme.tertiary.opacity(0.45)), text: now.open ? lang.t("old version, held", "versão antiga, presa") : lang.t("dead rows", "linhas mortas"))
                        FigureKey(swatch: .outline(TokenPalette.keyword.opacity(0.75)), text: lang.t("free", "livre"))
                    }
                    ScoreRow {
                        ScoreTile(lang.number(Int((now.pages / 10).rounded()) * 10), lang.t("pages in the file", "páginas no arquivo"), tint: TokenPalette.type)
                        ScoreTile(lang.number(space.locked), lang.t("rows locked at a time", "linhas travadas por vez"), tint: Theme.warn)
                    }
                }
            }
            .id(way)
        }
    }

    private func parts(_ now: BackfillSpace.Moment) -> [(PageMix.Kind, Int)] {
        let pages: [(PageMix.Kind, Double)] = [(.old, now.old), (.free, now.free), (.dead, now.dead), (.new, now.new)]
        return pages.map { ($0.0, Int(($0.1 / Self.unit).rounded())) }
    }

    private func note(_ now: BackfillSpace.Moment) -> String {
        if now.batch == 0, now.new == 0 { return lang.t("One million rows, and the new column is still empty. Each square is 200 pages.", "Um milhão de linhas, e a coluna nova ainda vazia. Cada quadrado são 200 páginas.") }
        switch way {
        case .once:
            if now.open { return lang.t("Each `UPDATE` writes another version of the row. Until the `COMMIT`, the old ones can't leave, and all the rows are locked.", "Cada `UPDATE` escreve outra versão da linha. Até o `COMMIT`, as antigas não podem sair, e todas as linhas estão travadas.") }
            return now.vacuum ? lang.t("The `VACUUM` frees the space, but the file stays this size: the free pages are at the start, and only empty ones at the end go back to the system.", "O `VACUUM` libera o espaço, mas o arquivo fica deste tamanho: as livres estão no começo, e só páginas vazias do fim voltam ao sistema.")
                : lang.t("The `COMMIT` turns the old versions into dead rows. The file more than doubled.", "O `COMMIT` transforma as versões antigas em linhas mortas. O arquivo mais que dobrou.")
        case .batches:
            if now.vacuum { return lang.t("The `VACUUM` came late. **The file is the size of the all-at-once one**: the batches only shortened the locks.", "O `VACUUM` chegou tarde. **O arquivo tem o tamanho do de uma vez**: os lotes só encurtaram as travas.") }
            return now.batch == BackfillSpace.batches ? lang.t("Batch 20. No batch found free space, because nobody cleaned up after the ones before it.", "Lote 20. Nenhum lote achou espaço livre, porque ninguém limpou os anteriores.")
                : lang.t("Batch \(now.batch): 50 thousand rows change, and the new versions go to the end of the file. The old ones die where they were.", "Lote \(now.batch): 50 mil linhas mudam, e as versões novas vão para o fim do arquivo. As antigas morrem onde estavam.")
        case .vacuumed:
            if now.batch == BackfillSpace.batches { return lang.t("At the end, a little over half the size. **The pause is what gives the space back**, not the batch.", "No fim, pouco mais da metade do tamanho. **É a pausa que devolve o espaço**, e não o lote.") }
            return now.vacuum ? lang.t("In the pause, the `VACUUM` frees the space of batch \(now.batch).", "Na pausa, o `VACUUM` libera o espaço do lote \(now.batch).")
                : now.batch == 1 ? lang.t("Batch 1 finds nothing free, and the file grows.", "O lote 1 não acha nada livre, e o arquivo cresce.")
                : lang.t("Batch \(now.batch) fills the hole of the one before. The file grows only by what the new column adds.", "O lote \(now.batch) ocupa o buraco do anterior. O arquivo só cresce o que a coluna nova acrescenta.")
        }
    }
}

/// Pages of four types in a row, with the outline of those the file may come to have.
private struct PageMix: View {
    enum Kind { case old, dead, free, new }
    @Environment(\.textScale) private var scale
    let parts: [(Kind, Int)]
    let most: Int

    var body: some View {
        let s = scale.figureScale, kinds = parts.flatMap { Array(repeating: $0.0, count: $0.1) }
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(12 * s), spacing: 3 * s), count: 20), spacing: 3 * s) {
            ForEach(0..<max(most, kinds.count), id: \.self) { i in
                let kind = i < kinds.count ? kinds[i] : nil, shape = RoundedRectangle(cornerRadius: 2 * s, style: .continuous)
                shape.fill(color(kind)).strokeBorder(kind == .free ? TokenPalette.keyword.opacity(0.75) : kind == nil ? Theme.tertiary.opacity(0.3) : .clear, style: StrokeStyle(lineWidth: 1, dash: kind == nil ? [1.5, 2] : []))
                    .frame(height: 13 * s)
            }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    private func color(_ kind: Kind?) -> Color {
        switch kind {
        case .old: TokenPalette.keyword.opacity(0.75)
        case .new: Theme.pass.opacity(0.8)
        case .dead: Theme.tertiary.opacity(0.45)
        case .free, nil: .clear
        }
    }
}
