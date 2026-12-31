import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Files that don't change, lists of files, and the pointer that says which one is the table now.
struct SnapshotFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var story = SnapshotTable.Story.life

    var body: some View {
        let table = SnapshotTable(story)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Story", "História"), selection: $story, options: [(.life, lang.t("One writer", "Um escritor")), (.race, lang.t("Two at once", "Dois ao mesmo tempo"))])
            FigureSteps(notes: story == .life ? life : race, pace: .milliseconds(2800)) { step in
                SnapshotStage(now: table.moments[step], most: story == .life ? 5 : 4)
            }
            .id(story)
        }
    }

    private var life: [String] {
        [lang.t("The table is a list of files, and the pointer says which list. **Click a list** to read by it.", "A tabela é uma lista de arquivos, e o ponteiro diz qual lista. **Clique numa lista** para ler por ela."),
         lang.t("New orders go into a new file, `c`, and a new list is written. The pointer hasn't moved: nobody sees them yet.", "Pedidos novos vão para um arquivo novo, `c`, e escreve-se uma lista nova. O ponteiro não andou: ninguém os vê ainda."),
         lang.t("The `COMMIT` is moving the pointer. All of `c` appears at once, and list 1 still works.", "O `COMMIT` é mover o ponteiro. O `c` inteiro aparece de uma vez, e a lista 1 continua valendo."),
         lang.t("Deleting order 5 by **rewriting**: `b2` is a copy of `b` without it. `b` stays, because lists 1 and 2 cite it.", "Apagar o pedido 5 **reescrevendo**: `b2` é uma cópia de `b` sem ele. O `b` fica, porque as listas 1 e 2 o citam."),
         lang.t("Deleting order 2 with a **deletion file**: `d` only says \"2 is out\". Writing is cheap; every read pays to check it.", "Apagar o pedido 2 com um **arquivo de deleção**: o `d` só diz \"o 2 não vale\". Gravar sai barato; toda leitura paga para conferir."),
         lang.t("The old lists expire. With them goes the way back, and no list cites `b` anymore.", "As listas velhas expiram. Com elas se vai a volta no tempo, e nenhuma lista cita mais o `b`."),
         lang.t("Only now is `b` deleted. It is the `VACUUM` of this world: it removes what no snapshot can see.", "Só agora o `b` é apagado. É o `VACUUM` deste mundo: tira o que nenhum snapshot enxerga.")]
    }

    private var race: [String] {
        [lang.t("Two jobs are going to add orders to the same table.", "Dois jobs vão acrescentar pedidos à mesma tabela."),
         lang.t("Each one writes its file and its list 2, starting from list 1. They don't get in each other's way: the files are different.", "Cada um grava o seu arquivo e a sua lista 2, a partir da lista 1. Um não atrapalha o outro: os arquivos são diferentes."),
         lang.t("A moves the pointer first: \"from 1 to 2\".", "A move o ponteiro primeiro: \"de 1 para 2\"."),
         lang.t("B asks for the same change, from 1 to 2, but the pointer is no longer at 1. **Refused.** If it were accepted, `c` would vanish.", "B pede a mesma troca, de 1 para 2, mas o ponteiro já não está no 1. **Recusado.** Se fosse aceito, o `c` sumiria."),
         lang.t("B doesn't redo the file: it only writes another list, now starting from 2.", "B não refaz o arquivo: só escreve outra lista, agora a partir da 2."),
         lang.t("And moves the pointer from 2 to 3. The orders of both are in.", "E move o ponteiro de 2 para 3. Os pedidos dos dois entraram.")]
    }
}

private struct SnapshotStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let now: SnapshotTable.Moment
    /// How many files ever exist: the frame is born with room for them.
    let most: Int
    @State private var chosen: Int?

    private var reading: Int { chosen.flatMap { id in now.snapshots.contains { $0.id == id } ? id : nil } ?? now.current }

    var body: some View {
        let list = now.snapshots.first { $0.id == reading }
        VStack(spacing: 20) {
            VStack(spacing: 7) {
                FlowLayout(spacing: 8) {
                    ForEach(now.snapshots, id: \.id) { card($0) }
                    ForEach(now.drafts.sorted { $0.key < $1.key }, id: \.key) { draft($0.key, $0.value) }
                }
                .frame(minHeight: 60 * scale.figureScale)
            }
            HStack(alignment: .top, spacing: 7) {
                ForEach(0..<most, id: \.self) { i in
                    if i < now.files.count { file(now.files[i], on: list?.files.contains(now.files[i].name) ?? false) } else { Color.clear.frame(height: 1).frame(maxWidth: .infinity) }
                }
            }
            .frame(maxWidth: 480 * scale.figureScale)
            FigureNote(lang.t("Reading by list \(reading): orders \(numbers)", "Lendo pela lista \(reading): pedidos \(numbers)"), color: Theme.text, lines: .center)
        }
        .wires(list?.files.map { Wire(from: "lista \(reading)", to: $0, tint: reading == now.current ? Theme.pass : AccessInk.now) } ?? [])
        .onChange(of: now) { chosen = nil }
    }

    private var numbers: String { now.rows(in: reading).map(String.init).joined(separator: ", ") }

    private func card(_ snapshot: SnapshotTable.Snapshot) -> some View {
        let here = snapshot.id == now.current, on = snapshot.id == reading
        return Button { chosen = snapshot.id } label: {
            label(lang.t("list \(snapshot.id)", "lista \(snapshot.id)"), snapshot.files, here ? lang.t("pointer", "ponteiro") : " ", here ? Theme.pass : on ? AccessInk.now : Theme.tertiary, lit: on)
        }
        .buttonStyle(.plain)
        .wireEnd("lista \(snapshot.id)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func draft(_ writer: String, _ snapshot: SnapshotTable.Snapshot) -> some View {
        let refused = now.refused == writer
        return label(lang.t("list \(snapshot.id) of \(writer)", "lista \(snapshot.id) de \(writer)"), snapshot.files, refused ? lang.t("refused", "recusada") : lang.t("not committed", "sem commit"), refused ? Theme.fail : TokenPalette.keyword, lit: false, dashed: true)
    }

    private func label(_ title: String, _ files: [String], _ state: String, _ tint: Color, lit: Bool, dashed: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous), k = scale.figureScale
        return VStack(spacing: 2) {
            Text(state).font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint)
            FigureTitle(title)
            Text(verbatim: files.joined(separator: " ")).font(.system(size: max(11.5 * k, Theme.minimumSize), design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(tint.opacity(lit ? 0.18 : 0.05), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 1 : 0.5), style: StrokeStyle(lineWidth: lit ? 1.6 : 1, dash: dashed ? [4, 3] : [])))
        .contentShape(shape)
    }

    private func file(_ file: SnapshotTable.File, on: Bool) -> some View {
        let tint = file.deletes ? Theme.fail : TokenPalette.type, orphan = now.orphans.contains(file.name)
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous), k = scale.figureScale
        return VStack(spacing: 3) {
            FigureTitle(file.name, color: on ? tint : Theme.secondary, mono: true)
            Text(verbatim: file.deletes ? lang.t("out: ", "fora: ") + file.rows.map(String.init).joined() : file.rows.map(String.init).joined(separator: " "))
                .font(.system(size: max(12 * k, Theme.minimumSize), design: .monospaced)).foregroundStyle(on ? Theme.text : Theme.tertiary).lineLimit(1).minimumScaleFactor(0.8)
            Text(orphan ? lang.t("no list", "sem lista") : " ").font(.system(size: max(10 * k, Theme.minimumSize))).foregroundStyle(Theme.warn)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(tint.opacity(on ? 0.2 : 0.04), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(on ? 0.8 : 0.3), style: StrokeStyle(lineWidth: 1, dash: orphan ? [3, 3] : [])))
        .wireEnd(file.name)
        .accessibilityElement(children: .combine)
    }
}
