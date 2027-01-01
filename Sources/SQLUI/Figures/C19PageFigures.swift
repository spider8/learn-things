import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 19, the page: the versions of a row, HOT and what `VACUUM` gives back.
enum C19PageFigures: String, FigureGroup {
    case life = "heap-page-life"
    case hot = "heap-page-hot"
    case file = "file-after-vacuum"
    case map = "index-only-visibility-map"

    var body: some View {
        switch self {
        case .life: HeapLifeFigure(choosesIndex: false)
        case .hot: HeapLifeFigure(choosesIndex: true)
        case .file: FileAfterVacuumFigure()
        case .map: VisibilityMapFigure()
        }
    }
}

/// Page 0 of `hist`, command by command. In the HOT chapter, the learner turns on a second index
/// and sees what it costs.
private struct HeapLifeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var indexesValue = false
    let choosesIndex: Bool

    var body: some View {
        let story = HeapPageStory(indexesValue: indexesValue)
        VStack(spacing: 12) {
            if choosesIndex {
                FigurePicker(label: lang.t("Indexes", "Índices"), selection: $indexesValue, options: [
                    (false, lang.t("Index on id only", "Índice só em id")), (true, lang.t("Index on v too", "Índice também em v")),
                ])
            }
            FigureSteps(notes: story.steps.indices.map(choosesIndex ? hotNote : lifeNote), tallest: [4], start: choosesIndex ? 1 : 0, pace: .milliseconds(2600)) { step in
                VStack(spacing: 10) {
                    ZStack {
                        ForEach(story.steps.indices, id: \.self) { FigureSQL(story.steps[$0].sql).hidden() }
                        FigureSQL(story.steps[step].sql)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) { drawing(story, step, column: true) }
                        VStack(spacing: 10) { drawing(story, step, column: false) }
                    }
                    answer(story.steps[step].page)
                }
            }
            .id(indexesValue)
        }
    }

    @ViewBuilder private func drawing(_ story: HeapPageStory, _ step: Int, column: Bool) -> some View {
        let page = story.steps[step].page, before = step > 0 ? story.steps[step - 1].page : nil
        HeapPageView(page: page, before: before)
        HeapIndexView(title: "hist_pkey", entries: page.primary, before: before?.primary, column: column)
            .fixedSize(horizontal: column, vertical: false)
        if let byValue = page.byValue {
            HeapIndexView(title: "hist_v", entries: byValue, before: before?.byValue, column: column)
                .fixedSize(horizontal: column, vertical: false)
        }
    }

    private func answer(_ page: HeapPage) -> some View {
        HStack(spacing: 6) {
            FigureNote(lang.t("A `SELECT` now", "Um `SELECT` agora")).fixedSize()
            ForEach(page.visible) { version in
                let tint = HeapPageView.tint(of: version.row)
                FigureTitle("\(version.row) \(version.value)", mono: true)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func lifeNote(_ step: Int) -> String {
        switch step {
        case 0: lang.t("Four rows, born in transaction 10. The line pointers grow from the top; the versions, from the bottom up.",
                       "Quatro linhas, nascidas na transação 10. Os line pointers crescem do alto; as versões, do fundo para cima.")
        case 1: lang.t("The `UPDATE` wrote another version of row 2. The old one got `xmax` 11 and points at the new one.",
                       "O `UPDATE` escreveu outra versão da linha 2. A velha ganhou `xmax` 11 e aponta para a nova.")
        case 2: lang.t("One more version, one more link in the chain. The index still has a single entry for row 2, and it points at the first one.",
                       "Mais uma versão, mais um elo na cadeia. O índice continua com uma entrada só para a linha 2, e ela aponta para a primeira.")
        case 3: lang.t("Seven versions for four rows. Nothing was overwritten.", "Sete versões para quatro linhas. Nada foi sobrescrito.")
        case 4: lang.t("The `DELETE` only wrote `xmax` 14 in row 4. No byte was freed: `lower` and `upper` are the same.",
                       "O `DELETE` só escreveu `xmax` 14 na linha 4. Nenhum byte foi liberado: `lower` e `upper` são os mesmos.")
        case 5: lang.t("`VACUUM` removed the four dead versions, and the live ones moved down. Pointers 2 and 3 now forward to 6 and 7, so the index did not have to change.",
                       "O `VACUUM` tirou as quatro versões mortas, e as vivas desceram. Os ponteiros 2 e 3 agora encaminham para 6 e 7, e o índice não precisou mudar.")
        case 6: lang.t("The new row reuses pointer 4 and the space the `VACUUM` opened.", "A linha nova reaproveita o ponteiro 4 e o espaço que o `VACUUM` abriu.")
        default: lang.t("And the cycle starts again: another version, in pointer 5, and one more dead one waiting for the next `VACUUM`.",
                        "E o ciclo recomeça: outra versão, no ponteiro 5, e mais uma morta à espera do próximo `VACUUM`.")
        }
    }

    private func hotNote(_ step: Int) -> String {
        switch (step, indexesValue) {
        case (0, false): lang.t("Four rows, one entry for each in the index.", "Quatro linhas, uma entrada para cada uma no índice.")
        case (0, true): lang.t("Four rows, one entry for each in each index.", "Quatro linhas, uma entrada para cada uma em cada índice.")
        case (1, false): lang.t("`v` is in no index and the page has room: it is HOT. The index did not get an entry.",
                                "`v` não está em nenhum índice e a página tem espaço: é HOT. O índice não ganhou entrada.")
        case (1, true): lang.t("`v` is indexed, so it is not HOT. **Both** indexes got an entry, even the one on `id`, which did not change.",
                               "`v` está indexada, então não é HOT. Os **dois** índices ganharam uma entrada, até o de `id`, que não mudou.")
        case (2, false): lang.t("Whoever looks up `id = 2` lands on pointer 2 and follows the chain inside the page: 2, 5, 6.",
                                "Quem procura `id = 2` cai no ponteiro 2 e segue a cadeia dentro da página: 2, 5, 6.")
        case (2, true): lang.t("`id = 2` now has three entries in each index, and only one of them leads to a live version.",
                               "`id = 2` já tem três entradas em cada índice, e só uma delas leva a uma versão viva.")
        case (3, false): lang.t("Three updates, and the index is still the same four entries.", "Três atualizações, e o índice continua com as mesmas quatro entradas.")
        case (3, true): lang.t("Three updates became six writes in the indexes.", "Três atualizações viraram seis gravações nos índices.")
        case (4, _): lang.t("A `DELETE` never touches the indexes. It only writes `xmax`.", "Um `DELETE` nunca mexe nos índices. Só escreve `xmax`.")
        case (5, false): lang.t("Pointers 2 and 3 become a redirect: the index goes on pointing at them. Only the entry of row 4, which was deleted, leaves.",
                                "Os ponteiros 2 e 3 viram um redirecionamento: o índice continua apontando para eles. Só sai a entrada da linha 4, que foi apagada.")
        case (5, true): lang.t("Without a chain there is no redirect: `VACUUM` has to go through each index and take out four entries.",
                               "Sem cadeia não há redirecionamento: o `VACUUM` precisa passar em cada índice e tirar quatro entradas.")
        case (6, false): lang.t("Pointer 4 is reused, with a new entry in the index.", "O ponteiro 4 é reaproveitado, com uma entrada nova no índice.")
        case (6, true): lang.t("Pointer 2 is reused, with a new entry in each index.", "O ponteiro 2 é reaproveitado, com uma entrada nova em cada índice.")
        case (_, false): lang.t("HOT again: another version and no write in the index.", "HOT de novo: outra versão e nenhuma gravação no índice.")
        case (_, true): lang.t("One more update, two more entries. The index on `v` charges this in every `UPDATE` of `v`.",
                               "Mais uma atualização, mais duas entradas. O índice em `v` cobra isso em todo `UPDATE` de `v`.")
        }
    }
}

/// The file of `vac2`, one cell per page: what `VACUUM` returns to the system and what it keeps.
private struct FileAfterVacuumFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var ending = FileStory.Ending.full

    var body: some View {
        let story = FileStory(ending)
        VStack(spacing: 12) {
            FigurePicker(label: lang.t("In the end", "No fim"), selection: $ending, options: [
                (.full, lang.t("Then, VACUUM FULL", "Depois, VACUUM FULL")), (.insert, lang.t("Then, 5,000 new rows", "Depois, 5.000 linhas novas")),
            ])
            FigureSteps(notes: story.steps.indices.map { note($0) }, tallest: ending == .full ? [5] : [0], pace: .milliseconds(2600)) { index in
                let step = story.steps[index]
                VStack(spacing: 10) {
                    FigureSQL(step.sql)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 22) { files(step) }
                        VStack(spacing: 10) { files(step) }
                    }
                    FlowLayout(spacing: 12) {
                        FigureKey(swatch: .fill(TokenPalette.identifier.opacity(PageField.live)), text: lang.t("rows", "linhas"))
                        FigureKey(swatch: .fill(Theme.tertiary.opacity(0.45)), text: lang.t("dead rows", "linhas mortas"))
                        FigureKey(swatch: .outline(TokenPalette.identifier.opacity(0.7)), text: lang.t("empty page", "página vazia"))
                        FigureKey(swatch: .dashed(Theme.tertiary), text: lang.t("given back to the system", "devolvida ao sistema"))
                    }
                    HStack(spacing: 6) {
                        Image(systemName: step.locked ? "lock.fill" : "lock.open").font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).accessibilityHidden(true)
                        FigureNote(step.locked ? lang.t("`ACCESS EXCLUSIVE`: nobody reads or writes", "`ACCESS EXCLUSIVE`: ninguém lê nem escreve")
                            : lang.t("Reads and writes go on", "Leituras e escritas continuam"), color: step.locked ? Theme.fail : Theme.secondary)
                    }
                    .foregroundStyle(step.locked ? Theme.fail : Theme.secondary)
                }
            }
            .id(ending)
        }
    }

    @ViewBuilder private func files(_ step: FileStory.Step) -> some View {
        field(step.copy.isEmpty ? "vac2" : lang.t("old file", "arquivo velho"), step.pages, once: 345, empty: step.empty)
        if !step.copy.isEmpty { field(lang.t("new file", "arquivo novo"), step.copy, once: 0, empty: 0) }
    }

    private func field(_ name: String, _ pages: [FileStory.Page], once: Int, empty: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FigureTitle(name, mono: name == "vac2")
                FigureNote(lang.many(pages.count, "page", "pages", "página", "páginas") + (empty > 0 ? ", " + lang.many(empty, "empty", "empty", "vazia", "vazias") : ""))
                    .contentTransition(.numericText())
            }
            PageField(cells: pages.map { .init(live: $0.live, dead: $0.dead) }, once: once)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ step: Int) -> String {
        switch step {
        case 0: lang.t("20,000 rows in 345 pages, in the order they arrived.", "20.000 linhas em 345 páginas, na ordem em que chegaram.")
        case 1: lang.t("A quarter of the rows was deleted, and the file is the same size.", "Um quarto das linhas foi apagado, e o arquivo continua do mesmo tamanho.")
        case 2: lang.t("The empty pages were at the **end**: `VACUUM` cut them off and gave 86 pages back to the system.",
                       "As páginas vazias estavam no **fim**: o `VACUUM` cortou e devolveu 86 páginas ao sistema.")
        case 3: lang.t("Now half of the original rows, the ones at the start.", "Agora metade das linhas originais, as do começo.")
        case 4: lang.t("172 pages are empty and the file did not shrink: the free space is in the **middle** of the file, and stays for this table.",
                       "172 páginas estão vazias e o arquivo não encolheu: o espaço livre fica no **meio** do arquivo, guardado para esta tabela.")
        case 5 where ending == .insert:
            lang.t("The new rows filled 87 of the empty pages. The file did not grow by a single page.",
                   "As linhas novas encheram 87 das páginas vazias. O arquivo não cresceu nem uma página.")
        case 5: lang.t("`VACUUM FULL` copies the live rows to a new file. While it copies, the two files take up disk and nobody touches the table.",
                       "O `VACUUM FULL` copia as linhas vivas para um arquivo novo. Enquanto copia, os dois ocupam disco e ninguém toca na tabela.")
        default: lang.t("The old file is gone: 87 pages, a quarter of the original.", "O arquivo velho some: 87 páginas, um quarto do original.")
        }
    }
}

/// An index-only scan on table `map`: the index entries, each page's bit and the trip to the heap
/// when it's off. The learner taps a page to change one of its rows.
private struct VisibilityMapFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var map = VisibilityMap.mapa
    @State private var undone = false
    @State private var touched: (page: Int, landed: Int, undone: Bool)?
    @State private var vacuumed = false

    private static let column: CGFloat = 35

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                row(lang.t("The index: entries that lead to each page", "O índice: entradas que levam a cada página")) { page in
                    Text("\(map.entries[page])").font(mono(11, .medium)).foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(TokenPalette.keyword.opacity(0.18), in: chip)
                }
                stems { _ in true }
                row(lang.t("The visibility map: is everybody allowed to see it all?", "O mapa de visibilidade: todo mundo enxerga tudo ali?")) { page in
                    let on = map.allVisible[page]
                    Image(systemName: on ? "checkmark" : "xmark").accessibilityRemoveTraits(.isSelected)
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold))
                        .foregroundStyle(on ? Theme.pass : Theme.fail)
                        .frame(maxWidth: .infinity, minHeight: 22 * scale.figureScale)
                        .background((on ? Theme.pass : Theme.fail).opacity(0.14), in: chip)
                        .accessibilityLabel(on ? lang.t("page \(page): yes", "página \(page): sim") : lang.t("page \(page): no", "página \(page): não"))
                }
                stems { !map.allVisible[$0] }
                row(lang.t("The heap: touch a page to change a row in it", "O heap: toque numa página para mudar uma linha dela")) { page in
                    Button { update(page) } label: {
                        PageTile(number: page, bands: [(.live, page == 8 ? 0.85 : 1)], lit: !map.allVisible[page], size: CGSize(width: Self.column, height: 40))
                    }
                    .buttonStyle(.plain)
                    .disabled(!map.allVisible[page])
                    .accessibilityLabel(lang.t("Page \(page): change a row", "Página \(page): mudar uma linha"))
                    .accessibilityValue(map.allVisible[page] ? "all-visible" : lang.t("not all-visible", "não all-visible"))
                }
            }
            HStack(spacing: 14) {
                Button("VACUUM") {
                    withAnimation(still ? nil : .smooth(duration: 0.35)) { map.vacuum() }
                    (touched, vacuumed) = (nil, true)
                }
                .figureControls()
                FigureCheck(lang.t("end with `ROLLBACK`", "terminar com `ROLLBACK`"), isOn: $undone)
            }
            VStack(spacing: 5) {
                FigureTitle("Heap Fetches: \(lang.number(map.heapFetches))", color: map.heapFetches == 0 ? Theme.pass : Theme.warn, mono: true)
                    .contentTransition(.numericText())
                FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 540)
            }
        }
    }

    private var chip: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous) }

    private func update(_ page: Int) {
        withAnimation(still ? nil : .smooth(duration: 0.35)) {
            map.read()
            touched = (page, map.update(page: page, undone: undone), undone)
        }
    }

    private func row(_ title: String, @ViewBuilder cell: @escaping (Int) -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            FigureNote(title)
            HStack(spacing: 4) {
                ForEach(map.allVisible.indices, id: \.self) { cell($0).frame(width: Self.column * scale.figureScale) }
            }
        }
    }

    /// The path to the row below: solid where the read goes down, nothing where it stops.
    private func stems(_ goes: @escaping (Int) -> Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(map.allVisible.indices, id: \.self) { page in
                Image(systemName: "arrow.down")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(goes(page) ? Theme.secondary : .clear)
                    .frame(width: Self.column * scale.figureScale)
            }
        }
        .accessibilityHidden(true)
    }

    private var note: String {
        guard let touched else { return notes[vacuumed ? 1 : 0] }
        if touched.undone { return notes[4] }
        return touched.page == touched.landed ? notes[3] : elsewhere(touched.page, touched.landed)
    }

    private func elsewhere(_ page: Int, _ landed: Int) -> String {
        lang.t("Page \(page) was full, so the new version went to page \(landed). Both lost the bit, and **all** the entries that lead to them have to be checked in the heap.",
               "A página \(page) estava cheia, e a versão nova foi para a \(landed). As duas perderam o bit, e **todas** as entradas que levam a elas precisam ser conferidas no heap.")
    }

    private var notes: [String] {
        [
            lang.t("`SELECT count(id) FROM map` reads 2,000 entries of the index and no page of the table: every page has the bit on.",
                   "`SELECT count(id) FROM map` lê 2.000 entradas do índice e nenhuma página da tabela: todas têm o bit ligado."),
            lang.t("`VACUUM` went through the pages, saw that everything in them is visible to everybody and turned the bits back on.",
                   "O `VACUUM` passou pelas páginas, viu que tudo nelas é visível para todos e ligou os bits de novo."),
            elsewhere(1, 8),
            lang.t("The page had room, and the new version stayed in it. One page lost the bit.", "A página tinha espaço, e a versão nova ficou nela. Uma página perdeu o bit."),
            lang.t("The transaction was undone, and the bits stay off: the aborted version is still in the page. Only `VACUUM` turns them on.",
                   "A transação foi desfeita, e os bits continuam apagados: a versão abortada ainda está na página. Só o `VACUUM` os liga."),
        ]
    }

    private func mono(_ size: CGFloat, _ weight: Font.Weight) -> Font { Theme.scaled(size, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced) }
}
