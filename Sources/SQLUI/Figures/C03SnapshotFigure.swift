import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A tabela muda enquanto a instrução roda; a foto que ela lê, não.
struct OneSnapshotFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var example = SnapshotSketch.Example.insert

    var body: some View {
        let sketch = SnapshotSketch(example), moments = sketch.moments
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Statement", "Instrução"), selection: $example, options: [(.insert, lang.t("an INSERT and a count", "um INSERT e uma contagem")), (.twoUpdates, lang.t("two UPDATEs of the same row", "dois UPDATE da mesma linha"))])
            FigureSteps(notes: moments.indices.map(note), pace: .milliseconds(2800)) { step in
                let now = moments[step], after = step == moments.count - 1
                VStack(spacing: 12) {
                    QueryLines(sql, lit: step == 0 ? [] : [step], tint: after ? RowInk.key : RowInk.work)
                    SideBySide(minimum: 520, spacing: 10) {
                        ChipBox(title: lang.t("the table", "a tabela"), detail: lang.t("what is on disk now", "o que está gravado agora"), tint: RowInk.left) {
                            ForEach(now.table) { row in RowChip(text: text(row), tint: RowInk.left, look: SnapshotSketch.pages.contains(row) ? .idle : .lit) }
                        } most: { chips(moments[1].table) }
                        ChipBox(title: after ? lang.t("the next snapshot", "a foto seguinte") : lang.t("the snapshot", "a foto (snapshot)"), detail: after ? lang.t("another statement, another snapshot", "outra instrução, outra foto") : lang.t("what the whole statement reads", "o que a instrução inteira lê"), tint: after ? RowInk.key : RowInk.work) {
                            ForEach(now.snapshot ?? []) { RowChip(text: text($0), tint: after ? RowInk.key : RowInk.work) }
                        } most: { chips(moments[1].table) }
                        ChipBox(title: "RETURNING", detail: lang.t("what passes from one part to another", "o que passa de uma parte a outra"), tint: RowInk.right) {
                            ForEach(now.returned, id: \.self) { RowChip(text: $0, tint: RowInk.right) }
                        } most: { RowChip(text: "a: 1000", tint: RowInk.right) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 10) {
                        let labels = after ? [example == .insert ? "count(*)" : "total"] : ["visita", "novo"]
                        if now.read.isEmpty { FigureCount(value: " ", label: " ").hidden().accessibilityHidden(true) }
                        ForEach(now.read.indices, id: \.self) { FigureCount(value: "\(now.read[$0])", label: labels[$0], tint: after ? RowInk.key : $0 == 0 ? RowInk.work : RowInk.right) }
                    }
                }
            }
            .id(example)
        }
    }

    private func text(_ row: SnapshotSketch.Row) -> String { "\(row.page) \(row.total)" }
    private func chips(_ rows: [SnapshotSketch.Row]) -> some View { ForEach(rows) { RowChip(text: text($0)) } }

    /// A parte acesa em cada passo.
    private var sql: [(part: Int?, text: String)] {
        switch example {
        case .insert: [
            (1, "WITH novo AS ("), (1, "  INSERT INTO visita (pagina, total)"), (1, "  VALUES ('/promo', 1) RETURNING pagina"), (1, ")"),
            (2, "SELECT (SELECT count(*) FROM visita) AS visita,"), (2, "       (SELECT count(*) FROM novo)   AS novo;"), (3, "SELECT count(*) FROM visita;"),
        ]
        case .twoUpdates: [
            (1, "WITH a AS (UPDATE visita SET total = 1000"), (1, "           WHERE pagina = '/' RETURNING total),"), (2, "     b AS (UPDATE visita SET total = 2000"), (2, "           WHERE pagina = '/' RETURNING total)"),
            (nil, "SELECT 'a', total FROM a UNION ALL"), (nil, "SELECT 'b', total FROM b;"), (3, "SELECT total FROM visita WHERE pagina = '/';"),
        ]
        }
    }

    private func note(_ step: Int) -> String {
        switch (example, step) {
        case (_, 0): lang.t("The statement begins and takes one snapshot of the table. **Every part of it will read this one.**", "A instrução começa e tira uma foto da tabela. **Todas as partes vão ler esta.**")
        case (.insert, 1): lang.t("The CTE inserts `/promo`. The table has three rows; the snapshot still has two.", "O CTE insere `/promo`. A tabela tem três linhas; a foto continua com duas.")
        case (.insert, 2): lang.t("The main query counts on the snapshot and finds **2**. It only learns of the new row from the `RETURNING`: `novo` has 1.", "A consulta principal conta pela foto e acha **2**. Só fica sabendo da linha nova pelo `RETURNING`: `novo` tem 1.")
        case (.insert, _): lang.t("The statement ends, with the foreign keys checked. The next command takes another snapshot and counts **3**.", "A instrução termina, com as chaves estrangeiras conferidas. O próximo comando tira outra foto e conta **3**.")
        case (.twoUpdates, 1): lang.t("`a` reads 120 in the snapshot and writes 1000 to the table.", "O `a` lê 120 na foto e grava 1000 na tabela.")
        case (.twoUpdates, 2): lang.t("`b` also reads 120 in the snapshot. When it goes to write, it finds the row already changed **by this same command**, and does nothing: no error, no row in the `RETURNING`.", "O `b` também lê 120 na foto. Na hora de gravar, acha a linha já mudada **por este mesmo comando**, e não faz nada: sem erro e sem linha no `RETURNING`.")
        case (.twoUpdates, _): lang.t("What is left is 1000. Which of the two wins is not specified: don't write a statement that depends on it.", "O que fica é 1000. Qual dos dois vence não é especificado: não escreva uma instrução que dependa disso.")
        }
    }
}
