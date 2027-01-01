import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The WAL, the page in memory and the same page in the file, up to the crash and after it. What
/// only existed in memory is gone, and redo rebuilds the page by comparing its `pd_lsn` with the
/// end of each record.
struct CrashRecoveryFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var crash = CrashStory.Crash.open
    @State private var written = false

    var body: some View {
        let story = CrashStory(crash: crash, written: written)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigureTitle(lang.t("The server crashes after", "O servidor cai depois de"), color: Theme.secondary)
                FigurePicker(label: lang.t("The server crashes after", "O servidor cai depois de"), selection: $crash, options: [
                    (.first, "T1"), (.second, "T2"), (.open, lang.t("T3, still open", "T3, ainda aberta")),
                    (.asynchronous, lang.t("T3, asynchronous commit", "T3, commit assíncrono")),
                ])
                FigureCheck(lang.t("The page had already been written", "A página já tinha sido gravada"), isOn: $written)
            }
            FigureSteps(notes: story.moments.map { note($0, story) }, start: min(story.moments.count - 1, 3), pace: .milliseconds(2200)) { step in
                let moment = story.moments[step]
                VStack(spacing: 14) {
                    wal(moment, story)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 14) { memory(moment); file(moment) }
                        VStack(spacing: 10) { memory(moment); file(moment) }
                    }
                    outcome(moment, story)
                }
            }
            .id(story.records.count * 4 + (crash == .asynchronous ? 2 : 0) + (written ? 1 : 0))
        }
    }

    // MARK: WAL

    private func wal(_ moment: CrashStory.Moment, _ story: CrashStory) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                FigureTitle("WAL", color: Theme.secondary)
                FigureKey(swatch: .fill(Theme.secondary.opacity(0.45)), text: lang.t("on disk", "em disco"))
                FigureKey(swatch: .dashed(Theme.secondary), text: lang.t("only in memory", "só na memória"))
            }
            FlowLayout(spacing: 5) {
                cell(tint: Theme.warn, state: .disk, mark: nil, lsn: CrashStory.redoPointer) {
                    Label("redo", systemImage: "flag.fill").labelStyle(.titleAndIcon)
                }
                .accessibilityLabel(lang.t("Redo pointer at \(hex(CrashStory.redoPointer))", "Redo pointer em \(hex(CrashStory.redoPointer))"))
                ForEach(Array(story.records.enumerated()), id: \.offset) { i, record in
                    let gone = record.end > moment.inserted
                    cell(tint: Self.tint(record.transaction), state: gone ? .absent : record.end > moment.flushed ? .memory : .disk,
                         mark: i < moment.redone.count ? moment.redone[i] : nil, lsn: record.end) {
                        Text(title(record))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("T\(record.transaction), \(title(record))")
                    .accessibilityValue(gone ? lang.t("absent", "ausente") : record.end > moment.flushed ? lang.t("only in memory", "só na memória") : lang.t("on disk", "em disco"))
                }
            }
        }
    }

    private enum Place { case disk, memory, absent }

    private func cell(tint: Color, state: Place, mark: CrashStory.Redo?, lsn: Int, @ViewBuilder content: () -> some View) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(spacing: 3) {
            content()
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(state == .absent ? Theme.tertiary : Theme.text)
                .fixedSize()
                .padding(.horizontal, 7)
                .frame(height: 26 * s)
                .background(tint.opacity(state == .disk ? 0.28 : 0), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(state == .absent ? 0.3 : 0.8), style: StrokeStyle(lineWidth: 1, dash: state == .disk ? [] : [3, 3])))
                .overlay(alignment: .topTrailing) {
                    if let mark { badge(mark).offset(x: 5 * s, y: -5 * s) }
                }
            Text(verbatim: hex(lsn))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(Theme.secondary)
        }
        .opacity(state == .absent ? 0.45 : 1)
    }

    @ViewBuilder private func badge(_ mark: CrashStory.Redo) -> some View {
        let (symbol, tint): (String, Color) = switch mark {
        case .applied: ("arrow.down.circle.fill", Theme.pass)
        case .skipped: ("forward.circle.fill", Theme.secondary)
        case .noted: ("checkmark.circle.fill", Theme.pass)
        }
        Image(systemName: symbol).accessibilityRemoveTraits(.isSelected)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, tint)
            .transition(.scale.combined(with: .opacity))
    }

    private func title(_ record: CrashStory.Record) -> String {
        if case .change(_, let value) = record.kind { "T\(record.transaction) v=\(value)" } else { "COMMIT" }
    }

    // MARK: pages

    private func memory(_ moment: CrashStory.Moment) -> some View {
        page(lang.t("Page in memory", "Página na memória"), symbol: "memorychip", moment.memory, moment, missing: lang.t("Gone with the power", "Sumiu com a energia"))
    }

    private func file(_ moment: CrashStory.Moment) -> some View {
        page(lang.t("Page in the file", "Página no arquivo"), symbol: "internaldrive", moment.file, moment, missing: "")
    }

    private func page(_ title: String, symbol: String, _ page: CrashStory.Page?, _ moment: CrashStory.Moment, missing: String) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: symbol).accessibilityRemoveTraits(.isSelected).foregroundStyle(Theme.secondary)
                FigureTitle(title)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            HStack(spacing: 6) {
                Text("pd_lsn").foregroundStyle(Theme.secondary)
                Text(verbatim: page.map { hex($0.lsn) } ?? "").fontWeight(.semibold).foregroundStyle(Theme.text)
            }
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
            ForEach(1...2, id: \.self) { row in
                HStack(spacing: 4) {
                    Text("id \(row)").foregroundStyle(Theme.secondary).padding(.trailing, 3)
                    ForEach(page?.versions.filter { $0.row == row } ?? [], id: \.value) { version($0, in: page!, moment) }
                }
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                .frame(height: 22 * s)
            }
        }
        .padding(11)
        .frame(width: 216 * s, alignment: .leading)
        .opacity(page == nil ? 0 : 1)
        .overlay { if page == nil { FigureNote(missing) } }
        .background(Theme.fill.opacity(page == nil ? 0 : 1), in: shape)
        .overlay(shape.strokeBorder(page == nil ? Theme.fail.opacity(0.6) : Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: page == nil ? [4, 4] : [])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(page.map { page in "pd_lsn \(hex(page.lsn)). " + page.versions.map { "id \($0.row): \($0.value)" }.joined(separator: ", ") } ?? missing)
    }

    /// Filled when it's the version a query sees; dimmed when it's old; dashed when nobody committed it.
    private func version(_ version: CrashStory.Version, in page: CrashStory.Page, _ moment: CrashStory.Moment) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous), tint = Self.tint(version.transaction)
        let confirmed = moment.committed.contains(version.transaction)
        let seen = confirmed && CrashStory.visible(page, committed: moment.committed)[version.row - 1] == version.value
        return Text(verbatim: "\(version.value)")
            .fontWeight(seen ? .semibold : .regular)
            .foregroundStyle(seen ? Theme.text : Theme.secondary)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(seen ? 0.28 : 0), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(confirmed && !seen ? 0.25 : 0.8), style: StrokeStyle(lineWidth: 1, dash: confirmed ? [] : [3, 3])))
            .transition(.opacity)
    }

    private func outcome(_ moment: CrashStory.Moment, _ story: CrashStory) -> some View {
        let done = moment.phase == .open, lost = !story.lost.isEmpty, tint = lost ? Theme.fail : Theme.pass
        let values = CrashStory.visible(story.moments.last!.memory!, committed: story.moments.last!.committed)
        return HStack(spacing: 6) {
            Image(systemName: lost ? "exclamationmark.circle.fill" : "checkmark.circle.fill").accessibilityRemoveTraits(.isSelected).foregroundStyle(tint)
            Text(lang.t("A query sees \(values[0]) and \(values[1])", "Uma consulta vê \(values[0]) e \(values[1])")).foregroundStyle(Theme.text)
            if lost { Text(lang.t("T3 is gone, and the client heard \"ok\"", "T3 sumiu, e o cliente ouviu \"ok\"")).foregroundStyle(tint) }
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .opacity(done ? 1 : 0)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(!done)
    }

    // MARK: text

    static func tint(_ transaction: Int) -> Color {
        [Theme.secondary, TokenPalette.identifier, TokenPalette.type, TokenPalette.op][transaction]
    }

    private func hex(_ lsn: Int) -> String { String(lsn, radix: 16, uppercase: true) }

    private func note(_ moment: CrashStory.Moment, _ story: CrashStory) -> String {
        switch moment.phase {
        case .checkpoint:
            return lang.t("The checkpoint has just ended: the page in memory and the one in the file are equal. If the server crashes, the recovery starts at `AE38`.",
                          "O checkpoint acabou de terminar: a página na memória e a do arquivo são iguais. Se o servidor cair, a recuperação começa em `AE38`.")
        case .transaction(3) where crash == .open:
            return lang.t("T3 has written `999` and hasn't confirmed. Its record is in the WAL buffer and nobody asked for a flush.",
                          "T3 escreveu `999` e não confirmou. O registro dela está no buffer do WAL, e ninguém pediu o flush.")
        case .transaction(3):
            return lang.t("T3 confirms with `synchronous_commit = off`: the client has already heard \"ok\", and the two records are still in the buffer.",
                          "T3 confirma com `synchronous_commit = off`: o cliente já ouviu \"ok\", e os dois registros ainda estão no buffer.")
        case .transaction(let id):
            let lsn = hex(moment.flushed)
            return lang.t("T\(id) commits: the WAL reaches the disk up to `\(lsn)` and the client hears \"ok\". The page changed only in memory; the file stays \(id == 1 ? "one commit" : "two commits") behind.",
                          "T\(id) confirma: o WAL chega ao disco até `\(lsn)` e o cliente ouve \"ok\". A página só mudou na memória; o arquivo fica \(id == 1 ? "um commit" : "dois commits") atrasado.")
        case .written:
            let ahead = crash == .open || crash == .asynchronous
            return ahead
                ? lang.t("The background writer writes the page. Before that, the WAL goes to the disk up to its `pd_lsn`, and what was in the buffer goes along.",
                         "O background writer grava a página. Antes disso, o WAL vai ao disco até o `pd_lsn` dela, e o que estava no buffer vai junto.")
                : lang.t("The background writer writes the page. The WAL up to its `pd_lsn` was already on disk, so the page can go.",
                         "O background writer grava a página. O WAL até o `pd_lsn` dela já estava em disco, então ela pode ir.")
        case .crashed:
            return lang.t("The server crashes. The memory is gone, with the page and the end of the WAL that was only there. What is left is the file and the WAL up to `\(hex(moment.flushed))`.",
                          "O servidor cai. A memória some, com a página e com o fim do WAL que só estava nela. Sobram o arquivo e o WAL até `\(hex(moment.flushed))`.")
        case .redo(let id):
            let change = story.records.first { $0.transaction == id }!, end = hex(change.end)
            let index = story.records.firstIndex(of: change)!
            let confirmed = moment.committed.contains(id)
            if moment.redone[index] == .applied {
                return lang.t("The change of T\(id) ends at `\(end)`, after the page's `pd_lsn`: it is applied, and the `pd_lsn` moves to there. The `COMMIT` marks T\(id) as confirmed.",
                              "A mudança de T\(id) termina em `\(end)`, depois do `pd_lsn` da página: é aplicada, e o `pd_lsn` anda até lá. O `COMMIT` marca T\(id) como confirmada.")
            }
            let skipped = lang.t("The change of T\(id) ends at `\(end)`, and the page is already at `\(hex(moment.memory!.lsn))`: skipped.",
                                 "A mudança de T\(id) termina em `\(end)`, e a página já está em `\(hex(moment.memory!.lsn))`: pulada.")
            return skipped + " " + (confirmed
                ? lang.t("The `COMMIT` marks it as confirmed.", "O `COMMIT` a marca como confirmada.")
                : lang.t("There is no `COMMIT` for it in the WAL.", "Não há `COMMIT` dela no WAL."))
        case .open:
            if crash == .open, written {
                return lang.t("The WAL ends and the server opens. The `999` is in the page, but T3 never confirmed: it is one more dead version, for `VACUUM` to remove.",
                              "O WAL acaba e o servidor abre. O `999` está na página, mas T3 nunca confirmou: é mais uma versão morta, para o `VACUUM` tirar.")
            }
            if !story.lost.isEmpty {
                return lang.t("The WAL ends and the server opens. T1 and T2 are back. T3, whose records never reached the disk, is not.",
                              "O WAL acaba e o servidor abre. T1 e T2 voltaram. T3, cujos registros nunca chegaram ao disco, não.")
            }
            return lang.t("The WAL ends and the server opens. Everything that was confirmed is there, even what the file didn't have at the moment of the crash.",
                          "O WAL acaba e o servidor abre. Tudo o que foi confirmado está lá, até o que o arquivo não tinha na hora da queda.")
        }
    }
}
