import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The same five rows in the two databases: the secondary index leads to an address or to a key.
struct RowPlacementFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var task = RowPlacement.Task.email

    var body: some View {
        let heap = RowPlacement(.heap, task), clustered = RowPlacement(.clustered, task)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operation", "Operação"), selection: $task, options: RowPlacement.Task.allCases.map { ($0, name($0)) })
            FigureSteps(notes: notes, pace: .milliseconds(2600)) { step in
                SideBySide(minimum: 620) {
                    PlacementPanel(title: "PostgreSQL", placement: heap, step: step - 1)
                    PlacementPanel(title: "InnoDB", placement: clustered, step: step - 1)
                }
            }
            .id(task)
        }
    }

    private func name(_ task: RowPlacement.Task) -> String {
        switch task {
        case .key: "id = 1"
        case .email: "email = 'bia'"
        case .range: "id BETWEEN 1 AND 3"
        case .update: lang.t("UPDATE of row 1", "UPDATE da linha 1")
        }
    }

    private var notes: [String] {
        let start = lang.t("The same five rows. In PostgreSQL, both indexes hold an **address**. In InnoDB, the table lives inside the primary key, and the e-mail index holds the **key**.",
                           "As mesmas cinco linhas. No PostgreSQL, os dois índices guardam um **endereço**. No InnoDB, a tabela mora dentro da chave primária, e o índice de e-mail guarda a **chave**.")
        switch task {
        case .key: return [start,
            lang.t("Both go down the primary key. InnoDB is done: the row is in the leaf.", "Os dois descem a chave primária. O InnoDB já acabou: a linha está na folha."),
            lang.t("PostgreSQL still has the address (0,2) and goes to the page for the row.", "O PostgreSQL ainda tem o endereço (0,2) e vai à página buscar a linha.")]
        case .email: return [start,
            lang.t("Both go down the e-mail index. What they find there is different: an address, or the key 1.", "Os dois descem o índice de e-mail. O que acham lá é diferente: um endereço, ou a chave 1."),
            lang.t("The address leads straight to the page. The key requires **a second descent**, through the primary key.", "O endereço leva direto à página. A chave exige **uma segunda descida**, pela chave primária.")]
        case .range: return [start,
            lang.t("One descent on each side, and three neighbors in the leaf. In InnoDB they are already the rows.", "Uma descida de cada lado, e três vizinhas na folha. No InnoDB, elas já são as linhas."),
            lang.t("In the heap, each neighbor may be on another page. Row 1 is on page 0.", "No heap, cada vizinha pode estar em outra página. A linha 1 está na página 0."),
            lang.t("Row 2 is on page 1.", "A linha 2 está na página 1."),
            lang.t("And row 3 is back on page 0. The rows are in arrival order, not in key order.", "E a linha 3, de volta à página 0. As linhas estão na ordem de chegada, não na da chave.")]
        case .update: return [start,
            lang.t("Page 0 is full, so the new version goes to page 1: the address changed. In InnoDB the row changes inside its leaf, and the key is still 1.", "A página 0 está cheia, e a versão nova vai para a página 1: o endereço mudou. No InnoDB, a linha muda dentro da folha, e a chave continua 1."),
            lang.t("The primary key gets an entry with the new address. The old one stays until the `VACUUM`.", "A chave primária ganha uma entrada com o endereço novo. A velha fica até o `VACUUM`."),
            lang.t("And so does the e-mail index, although the e-mail did not change. In InnoDB **no index noticed**.", "E o índice de e-mail também, embora o e-mail não tenha mudado. No InnoDB, **nenhum índice ficou sabendo**.")]
        }
    }
}

private struct PlacementPanel: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let placement: RowPlacement
    /// -1 before the first stop. A side that has already finished stays in the last state.
    let step: Int

    private var heap: Bool { placement.engine == .heap }
    private var updates: Bool { placement.task == .update }
    private var hop: RowPlacement.Hop? { step < 0 ? nil : placement.hops[min(step, placement.hops.count - 1)] }
    private var last: Int { min(step, placement.hops.count - 1) }
    private var passed: [RowPlacement.Hop] { Array(placement.hops.prefix(step + 1)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FigureTitle(title)
            // The index in use sits against the pages, and the wire doesn't pass over the other
            // one. On UPDATE it's both.
            if heap && updates {
                keyShelf
                pages.padding(.bottom, 12 * scale.figureScale) // the lower wire passes under the page's name
                emailShelf
            } else if heap && placement.task == .email {
                keyShelf
                emailShelf
                pages
            } else {
                emailShelf
                keyShelf
                if heap { pages }
            }
            FlowLayout(spacing: 6) {
                if placement.task == .update {
                    ValueChip(name: lang.t("new index entries", "entradas novas nos índices"), value: "\(placement.newEntries(through: last))", tint: Theme.warn)
                } else {
                    ValueChip(name: lang.t("descents", "descidas"), value: "\(placement.descents(through: last))", tint: TokenPalette.identifier)
                    if heap { ValueChip(name: lang.t("trips to the table", "idas à tabela"), value: "\(placement.visits(through: last))", tint: TokenPalette.type) }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .wires(wires, over: true)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var emailShelf: some View {
        shelf(.email, lang.t("e-mail index", "índice de e-mail"), RowPlacement.rows.sorted { $0.name < $1.name }, below: heap && updates) { row, slot in
            "\(row.name)\n→ \(heap ? slot.description : "\(row.id)")"
        }
    }

    private var keyShelf: some View {
        shelf(.key, heap ? lang.t("primary key index", "índice da chave primária") : lang.t("the table, in the primary key", "a tabela, na chave primária"), RowPlacement.rows.sorted { $0.id < $1.id }, below: !heap && placement.task == .email) { row, slot in
            heap ? "\(row.id)\n→ \(slot)" : "\(row.id)\n\(row.name)…"
        }
    }

    /// - below: the name goes below when the wires arrive from above, so it isn't struck through.
    private func shelf(_ place: RowPlacement.Place, _ name: String, _ rows: [RowPlacement.Row], below: Bool, text: @escaping (RowPlacement.Row, RowPlacement.Slot) -> String) -> some View {
        let tint = place == .key && !heap ? TokenPalette.type : TokenPalette.identifier
        let told = heap && passed.contains { $0.place == place && $0.writes }
        return VStack(alignment: .leading, spacing: 4) {
            if !below { FigureNote(name) }
            HStack(spacing: 4) {
                ForEach(rows, id: \.id) { row in
                    // The new entry is born next to the old one, which only goes at VACUUM.
                    let old = told && row.id == RowPlacement.asked
                    cell(text(row, RowPlacement.slot(of: row.id)), tint: old ? Theme.tertiary : tint, look: old ? .ghost : look(place, row.id)).wireEnd(old ? "velha \(place)" : end(place, row.id))
                    if old { cell(text(row, RowPlacement.moved), tint: tint, look: .lit).wireEnd(end(place, row.id)) }
                }
                if heap, updates, !told { cell(" \n ", tint: Theme.tertiary, look: .ghost) }
            }
            if below { FigureNote(name) }
        }
    }

    private var pages: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(0..<2, id: \.self) { page in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        ForEach(1...RowPlacement.perPage, id: \.self) { item in slot(page, item) }
                    }
                    FigureNote(lang.t("page \(page)", "página \(page)"))
                }
            }
        }
    }

    @ViewBuilder private func slot(_ page: Int, _ item: Int) -> some View {
        let here = RowPlacement.Slot(page: page, item: item), moved = placement.moved(at: step)
        if moved, here == RowPlacement.moved {
            cell("\(RowPlacement.asked)\nbia…", tint: TokenPalette.type, look: hop?.place == .heap ? .lit : .plain).wireEnd(end(.heap, RowPlacement.asked))
        } else if let row = RowPlacement.rows.first(where: { RowPlacement.slot(of: $0.id) == here }) {
            let old = moved && row.id == RowPlacement.asked
            cell("\(row.id)\n\(row.name)…", tint: old ? Theme.tertiary : TokenPalette.type, look: old ? .ghost : look(.heap, row.id)).wireEnd(old ? "velha heap" : end(.heap, row.id))
        } else {
            cell(" \n ", tint: Theme.tertiary, look: .ghost)
        }
    }

    private func cell(_ text: String, tint: Color, look: SceneCell.Look) -> some View {
        Text(verbatim: text)
            .font(.system(size: max(11 * scale.figureScale, Theme.minimumSize), weight: look == .lit ? .bold : .medium, design: .monospaced))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.85)
            .lineLimit(2)
            .foregroundStyle(look == .ghost ? Theme.tertiary : Theme.text)
            .frame(maxWidth: .infinity, minHeight: 38 * scale.figureScale)
            .background(tint.opacity(look == .lit ? 0.38 : look == .ghost ? 0 : 0.14), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(tint.opacity(look == .lit ? 1 : 0.45), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .ghost ? [3, 2.5] : [])))
    }

    private func look(_ place: RowPlacement.Place, _ id: Int) -> SceneCell.Look {
        passed.contains { $0.place == place && $0.ids.contains(id) } ? .lit : .plain
    }

    private func end(_ place: RowPlacement.Place, _ id: Int) -> String { "\(place) \(id)" }

    private var wires: [Wire] {
        guard placement.task != .update else {
            let told = passed.filter { $0.writes && heap }.map(\.place), row = RowPlacement.asked
            return (told.contains(.key) ? [Wire(from: end(.key, row), to: end(.heap, row))] : []) + (told.contains(.email) ? [Wire(from: end(.heap, row), to: end(.email, row))] : [])
        }
        return passed.dropFirst().flatMap { hop in hop.ids.map { Wire(from: end(passed[0].place, $0), to: end(hop.place, $0)) } }
    }
}
