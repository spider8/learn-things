import LearnCore
import LearnUI
import SwiftUI

/// The pen in stock and the movements that point to it, with `DO UPDATE` and with `REPLACE`. The
/// values are those of `c31-x24` and `x28`.
struct ReplaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var replaces = true

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: $replaces, options: [(false, "ON CONFLICT DO UPDATE"), (true, "REPLACE")])
            FigureSteps(notes: replaces ? replaceNotes : updateNotes, pace: .milliseconds(2800)) { step in ReplaceStage(replaces: replaces, step: step) }
                .id(replaces)
        }
    }

    private var start: String { lang.t("Seven more pens arrive. Product `A-1` already exists, and two stock movements point to it.", "Chegam mais sete canetas. O produto `A-1` já existe, e dois movimentos apontam para ele.") }

    private var updateNotes: [String] {
        [start,
         lang.t("`DO UPDATE` only touches the listed columns: 10 + 7 = **17**. The supplier stays, and so do the movements.", "O `DO UPDATE` só mexe nas colunas listadas: 10 + 7 = **17**. O fornecedor fica, e os movimentos também.")]
    }
    private var replaceNotes: [String] {
        [start,
         lang.t("`REPLACE` begins by **deleting** the row. The foreign key is `ON DELETE CASCADE`, and the two movements go with it.", "O `REPLACE` começa **apagando** a linha. A chave estrangeira é `ON DELETE CASCADE`, e os dois movimentos vão junto."),
         lang.t("Then it inserts another `A-1`. The quantity is 7, not 17, the date went back to the default and the supplier is `NULL`. No error, and the worst damage is in the other table.",
                "Depois insere outra `A-1`. A quantidade é 7, e não 17, a data voltou ao padrão e o fornecedor é `NULL`. Nenhum erro, e o pior estrago está na outra tabela.")]
    }
}

private struct ReplaceStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 520
    let replaces: Bool
    let step: Int

    private var k: CGFloat { scale.figureScale }
    private var gone: Bool { replaces && step >= 1 }

    var body: some View {
        let row = 28 * k, title = 18 * k, bottom = title + row + 62 * k, third = (width - 16 * k) / 3
        let parent = CGPoint(x: width / 2, y: title + row + 4)
        ZStack(alignment: .topLeading) {
            label("store_stock", y: 0)
            label("movements", y: bottom + row + 4)
            ForEach([0, 2], id: \.self) { i in
                Tie(from: CGPoint(x: (CGFloat(i) + 0.5) * third + CGFloat(i) * 8 * k, y: bottom - 2), to: parent)
                    .stroke(gone ? Theme.fail : TokenPalette.keyword, style: StrokeStyle(lineWidth: 2, dash: gone ? [4, 4] : [])).opacity(gone ? 0.35 : 0.9)
            }
            product.framed(CGRect(x: 0, y: title, width: width, height: row))
            movement("1 · A-1 · +10", lost: gone).framed(CGRect(x: 0, y: bottom, width: third, height: row))
            movement("2 · A-2 · +5", lost: false).framed(CGRect(x: third + 8 * k, y: bottom, width: third, height: row))
            movement("3 · A-1 · −2", lost: gone).framed(CGRect(x: 2 * (third + 8 * k), y: bottom, width: third, height: row))
        }
        .frame(maxWidth: 520 * k)
        .frame(height: bottom + row + 4 + title)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func label(_ text: String, y: CGFloat) -> some View {
        Text(verbatim: text).font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold, design: .monospaced)).foregroundStyle(Theme.secondary)
            .framed(CGRect(x: 0, y: y, width: width, height: 16 * k), alignment: .leading)
    }

    private var product: some View {
        let deleted = replaces && step == 1, reborn = replaces && step == 2, updated = !replaces && step == 1
        return HStack(spacing: 3) {
            SceneCell(text: "A-1", look: deleted ? .ghost : .plain).frame(width: 42 * k)
            SceneCell(text: "Caneta", look: deleted ? .ghost : .plain)
            SceneCell(text: updated ? "17" : reborn ? "7" : "10", tint: updated ? Theme.pass : reborn ? Theme.fail : TokenPalette.identifier, look: deleted ? .ghost : updated || reborn ? .lit : .plain).frame(width: 38 * k)
            SceneCell(text: updated ? "2025-02-01" : reborn ? "2025-01-01" : "2025-01-10", tint: updated ? Theme.pass : reborn ? Theme.fail : TokenPalette.identifier, look: deleted ? .ghost : updated || reborn ? .lit : .plain).frame(width: 90 * k)
            SceneCell(text: reborn ? "NULL" : "Acme", tint: reborn ? Theme.fail : TokenPalette.identifier, look: deleted ? .ghost : reborn ? .lit : .plain)
        }
        .overlay { if deleted { Theme.fail.frame(height: 1.5) } }
        .accessibilityElement(children: .combine)
    }

    private func movement(_ text: String, lost: Bool) -> some View {
        SceneCell(text: text, tint: TokenPalette.keyword, look: lost ? .ghost : .plain)
            .overlay { if lost { Theme.fail.frame(height: 1.5) } }
            .accessibilityValue(lost ? lang.t("deleted", "apagado") : "")
    }
}
