import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The index leaves as tiles, colored by occupancy, from `DELETE` to `REINDEX`.
struct IndexLifeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var pattern = IndexLife.Pattern.range

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What is deleted", "O que é apagado"), selection: $pattern, options: [
                (.range, lang.t("one range: 10,001 to 90,000", "uma faixa: 10.001 a 90.000")), (.scattered, lang.t("9 out of every 10", "9 em cada 10")),
            ])
            FigureSteps(notes: notes, pace: .milliseconds(2800)) { step in LifeStage(life: IndexLife(pattern, .init(rawValue: step)!), dead: step == 1) }
                .id(pattern)
        }
    }

    private var notes: [String] {
        [lang.t("One hundred thousand keys in 274 leaves, each about 90% full.", "Cem mil chaves em 274 folhas, cada uma com uns 90% de ocupação."),
         pattern == .range
            ? lang.t("`DELETE` erased 80% of the rows, and the index **doesn't know**. The dead entries are still there.", "O `DELETE` apagou 80% das linhas, e o índice **nem sabe**. As entradas mortas continuam lá.")
            : lang.t("`DELETE` erased 90% of the rows, more than in the other case, and the index **doesn't know**.", "O `DELETE` apagou 90% das linhas, mais que no outro caso, e o índice **nem sabe**."),
         pattern == .range
            ? lang.t("`VACUUM` found 217 **completely empty** leaves and took them out of the tree. The file kept its size, but those pages can be used again.", "O `VACUUM` achou 217 folhas **totalmente vazias** e as tirou da árvore. O arquivo não encolheu, mas essas páginas podem ser usadas de novo.")
            : lang.t("No leaf was left empty: each one kept some 36 entries. `VACUUM` gives back **no page at all**.", "Nenhuma folha ficou vazia: cada uma guardou umas 36 entradas. O `VACUUM` não devolve **página nenhuma**."),
         pattern == .range
            ? lang.t("Fifty thousand new keys at the end took 136 of the free pages. The file **didn't grow**.", "Cinquenta mil chaves novas no fim ocuparam 136 das páginas livres. O arquivo **não cresceu**.")
            : lang.t("The new keys go at the end, and nobody uses the room left in the old leaves. The file grew by **half**.", "As chaves novas vão para o fim, e ninguém usa o espaço que sobra nas folhas antigas. O arquivo cresceu **metade**."),
         pattern == .range
            ? lang.t("`REINDEX` builds the index again. Here it gives back the 81 pages that were still free.", "O `REINDEX` monta o índice de novo. Aqui ele devolve as 81 páginas que ainda estavam livres.")
            : lang.t("Only `REINDEX` gathers the leaves that are nearly empty: from 414 pages to 166.", "Só o `REINDEX` junta as folhas quase vazias: de 414 páginas para 166.")]
    }
}

private struct LifeStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let life: IndexLife
    let dead: Bool

    private var k: CGFloat { scale.figureScale }
    private static let columns = 46

    var body: some View {
        VStack(spacing: 12) {
            Canvas { context, size in
                let cell = size.width / CGFloat(Self.columns)
                for (i, leaf) in life.leaves.enumerated() {
                    let rect = CGRect(x: CGFloat(i % Self.columns) * cell, y: CGFloat(i / Self.columns) * cell, width: cell - 1.5, height: cell - 1.5)
                    let tile = Path(roundedRect: rect, cornerRadius: 1.5)
                    if let leaf {
                        let full = Double(leaf) / Double(IndexLife.perLeaf), tint = dead ? Theme.fail : TokenPalette.identifier
                        context.fill(tile, with: .color(tint.opacity(0.12)))
                        // The paint rises from the floor: the height is the leaf's occupancy.
                        context.fill(Path(CGRect(x: rect.minX, y: rect.maxY - rect.height * full, width: rect.width, height: rect.height * full)), with: .color(tint.opacity(dead ? 0.45 : 0.85)))
                    } else {
                        context.stroke(tile, with: .color(Theme.tertiary), style: StrokeStyle(lineWidth: 0.8, dash: [2, 1.5]))
                    }
                }
            }
            .aspectRatio(CGFloat(Self.columns) / 9, contentMode: .fit)
            .frame(maxWidth: 620)
            .accessibilityLabel(lang.t("\(life.used) leaves in use and \(life.free) free", "\(life.used) folhas em uso e \(life.free) livres"))
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("leaves in use", "folhas em uso"), value: "\(life.used)", tint: TokenPalette.identifier)
                ValueChip(name: lang.t("free", "livres"), value: "\(life.free)", tint: life.free > 0 ? Theme.pass : Theme.secondary)
                ValueChip(name: lang.t("entries", "entradas"), value: Numbers.integer(life.entries, language: lang), tint: dead ? Theme.fail : TokenPalette.identifier)
                ValueChip(name: lang.t("pages in the file", "páginas no arquivo"), value: "\(life.filePages)", tint: Theme.warn)
            }
        }
    }
}
