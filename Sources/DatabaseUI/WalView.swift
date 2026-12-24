import DatabaseCore
import LearnCore
import LearnUI
import SwiftUI

/// O -wal quadro a quadro: o cabeçalho, até onde vai o último commit, até onde o checkpoint já
/// copiou, as marcas dos leitores, e cada quadro com a página que guarda.
struct WalView: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let wal = lab.wal
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(header(wal))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                Text(marks(wal))
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if wal.frames.isEmpty {
                Text(lang.t("The log is empty: every committed page is in the database file. Write something and watch the frames arrive.",
                            "O log está vazio: toda página confirmada está no arquivo do banco. Grave alguma coisa e veja os quadros chegarem."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                LazyVStack(alignment: .leading, spacing: 3) {
                    ForEach(wal.frames) { frame in
                        FrameRow(frame: frame, readers: wal.readers ?? [], writer: wal.writer)
                    }
                }
            }
            FrameLegend()
        }
    }

    private func header(_ wal: WalOverview) -> String {
        let bytes = lang.count(wal.size, "byte", "bytes", "byte", "bytes")
        guard let seq = wal.checkpointSeq, let s1 = wal.salt1, let s2 = wal.salt2 else { return bytes }
        let order = wal.bigEndian ? lang.t("big-endian sums", "somas big-endian") : lang.t("little-endian sums", "somas little-endian")
        return bytes + lang.t(" · checkpoint \(seq) · salts \(Self.hex(s1)) \(Self.hex(s2)) · \(order)",
                              " · checkpoint \(seq) · sais \(Self.hex(s1)) \(Self.hex(s2)) · \(order)")
    }

    private func marks(_ wal: WalOverview) -> String {
        var parts = [
            lang.t("committed up to frame \(wal.committed ?? 0)", "confirmado até o quadro \(wal.committed ?? 0)"),
            lang.t("copied back up to frame \(wal.backfilled ?? 0)", "copiado de volta até o quadro \(wal.backfilled ?? 0)"),
        ]
        let readers = wal.readers ?? []
        if !readers.isEmpty {
            let list = readers.map(String.init).joined(separator: ", ")
            parts.append(readers.count == 1 ? lang.t("a reader at frame \(list)", "um leitor no quadro \(list)")
                         : lang.t("readers at frames \(list)", "leitores nos quadros \(list)"))
        }
        if let writer = wal.writer {
            parts.append(lang.t("a writer from frame \(writer)", "um escritor a partir do quadro \(writer)"))
        }
        return parts.joined(separator: " · ")
    }

    static func hex(_ n: Int) -> String { String(format: "%08x", UInt32(truncatingIfNeeded: n)) }
}

private struct FrameRow: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let frame: WalFrame
    let readers: [Int]
    let writer: Int?

    var body: some View {
        HStack(spacing: 10) {
            Text("\(frame.k)")
                .foregroundStyle(Theme.tertiary)
                .frame(minWidth: 34, alignment: .trailing)
            Button(lang.t("page \(frame.page)", "página \(frame.page)")) { lab.selectedPage = frame.page }
                .buttonStyle(.link)
                .fixedSize()
                .help(lang.t("See page \(frame.page) as the log has it", "Ver a página \(frame.page) como o log a tem"))
            if frame.isCommit {
                Text("commit · " + lang.count(frame.commit, "page", "pages", "página", "páginas"))
                    .foregroundStyle(TokenPalette.type)
                    .fixedSize()
            }
            Spacer(minLength: 6)
            // As somas são o que sai primeiro quando falta largura.
            Text("\(WalView.hex(frame.sum1)) \(WalView.hex(frame.sum2))")
                .foregroundStyle(Theme.tertiary)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(-1)
            Text(state)
                .foregroundStyle(color)
                .fixedSize()
                .frame(minWidth: 92, alignment: .leading)
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(readers.contains(frame.k) ? Theme.warn.opacity(0.12) : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var state: String {
        if !frame.current { return lang.t("not valid", "não vale") }
        if frame.copied { return lang.t("copied", "copiado") }
        if frame.latest { return lang.t("newest", "mais nova") }
        return lang.t("older", "mais velha")
    }

    private var color: Color {
        if !frame.current { return Theme.warn }
        if frame.copied { return Theme.tertiary }
        return frame.latest ? Theme.pass : Theme.secondary
    }
}

private struct FrameLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        Text(lang.t(
            "Each frame is 24 bytes of header and a whole page. The commit frame carries the size of the database after the transaction. A frame is valid if its salts match the log header and a commit comes after it; the newest version of a page wins, and a checkpoint copies it back into the database file. A highlighted row is where a reader's snapshot ends.",
            "Cada quadro tem 24 bytes de cabeçalho e uma página inteira. O quadro do commit leva o tamanho do banco depois da transação. Um quadro vale se os sais batem com o cabeçalho do log e um commit vem depois dele; a versão mais nova de uma página ganha, e o checkpoint a copia de volta para o arquivo do banco. Uma linha destacada é onde termina o snapshot de um leitor."
        ))
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
        .foregroundStyle(Theme.tertiary)
        .fixedSize(horizontal: false, vertical: true)
    }
}
