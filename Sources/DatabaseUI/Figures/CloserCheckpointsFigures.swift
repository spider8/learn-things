import DatabaseCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum CloserCheckpointsFigures: String, FigureGroup {
    case header = "shm-first-bytes"
    case block = "shm-block"

    var body: some View {
        switch self {
        case .header: ShmHeaderMap()
        case .block: ShmBlockFigure()
        }
    }
}

/// Onde cada coisa mora no bloco 0 do `-shm`, conferido contra o motor em `CloserCheckpointsFigureTests`.
enum ShmLayout {
    enum Role: Hashable {
        case format, unused, change, frames, pages, logSum, salts, headerSum
        case backfill, mark(Int), lock, attempted
    }

    struct Field: Identifiable {
        let start: Int
        let count: Int
        let role: Role
        var id: Int { start }
        var bytes: Range<Int> { start..<start + count }
    }

    static let copy = 48
    static let list = 136
    static let hash = 16384
    static let block = 32768
    static let frames = (hash - list) / 4
    static let slots = (block - hash) / 2

    static let header = [
        Field(start: 0, count: 4, role: .format),
        Field(start: 4, count: 4, role: .unused),
        Field(start: 8, count: 4, role: .change),
        Field(start: 12, count: 1, role: .format),
        Field(start: 13, count: 1, role: .format),
        Field(start: 14, count: 2, role: .format),
        Field(start: 16, count: 4, role: .frames),
        Field(start: 20, count: 4, role: .pages),
        Field(start: 24, count: 8, role: .logSum),
        Field(start: 32, count: 8, role: .salts),
        Field(start: 40, count: 8, role: .headerSum),
    ]

    static let info = [Field(start: 96, count: 4, role: .backfill)]
        + (0..<5).map { Field(start: 100 + 4 * $0, count: 4, role: .mark($0)) }
        + (0..<8).map { Field(start: SharedFiles.shmLocks + $0, count: 1, role: .lock) }
        + [Field(start: 128, count: 4, role: .attempted), Field(start: 132, count: 4, role: .unused)]
}

private func span(_ bytes: Range<Int>) -> String {
    bytes.count == 1 ? "\(bytes.lowerBound)" : "\(bytes.lowerBound)–\(bytes.upperBound - 1)"
}

/// Os 136 primeiros bytes do bloco 0, cada campo com a largura dos bytes dele.
private struct ShmHeaderMap: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 14) {
            section(0..<ShmLayout.copy, lang.t("Header, copy 1", "Cabeçalho, cópia 1")) {
                ByteRows(fields: ShmLayout.header)
            }
            section(ShmLayout.copy..<2 * ShmLayout.copy, lang.t("Header, copy 2", "Cabeçalho, cópia 2")) {
                FigureNote(lang.t("The same bytes as copy 1", "Os mesmos bytes da cópia 1"), color: Theme.text)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity)
                    .background(PagePalette.header.opacity(0.16), in: shape)
                    .overlay(shape.strokeBorder(PagePalette.header.opacity(0.5)))
                    .padding(.leading, ByteRows.offset * scale.figureScale)
            }
            section(2 * ShmLayout.copy..<ShmLayout.list, lang.t("Checkpoint, readers and locks", "Checkpoint, leitores e travas")) {
                ByteRows(fields: ShmLayout.info)
            }
            legend
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous) }

    private func section(_ bytes: Range<Int>, _ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                FigureTitle(span(bytes), color: Theme.secondary, mono: true).fixedSize()
                FigureTitle(title)
            }
            content()
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            entry(.backfill, "96–99", lang.t("backfill: how many frames the checkpoint copied", "backfill: quantos quadros o checkpoint copiou"))
            entry(.mark(0), "100–119", lang.t("read marks 0 to 4: one frame number each", "marcas de leitura 0 a 4: um número de quadro em cada uma"))
            entry(.lock, "120–127", lang.t("lock bytes: never read or written, only locked", "bytes de trava: nunca lidos nem gravados, só travados"))
            entry(.attempted, "128–131", lang.t("how far the last checkpoint tried to copy; byte 128 is also the lock of whoever has the database open",
                                                "até onde o último checkpoint tentou copiar; o byte 128 é também a trava de quem tem o banco aberto"))
        }
    }

    private func entry(_ role: ShmLayout.Role, _ bytes: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            ZStack(alignment: .leading) {
                FigureTitle("128–131", mono: true).hidden()
                FigureTitle(bytes, color: role.tint, mono: true)
            }
            .fixedSize()
            FigureNote(text, color: Theme.text)
        }
        .accessibilityElement(children: .combine)
    }
}

private extension ShmLayout.Role {
    var tint: Color {
        switch self {
        case .format, .unused: Theme.secondary
        case .change, .frames, .pages, .logSum, .salts, .headerSum: PagePalette.header
        case .backfill, .attempted: Theme.pass
        case .mark: TokenPalette.keyword
        case .lock: TokenPalette.op
        }
    }

    /// O nome escrito na célula; o que não tem nome mostra os números dos bytes.
    func name(_ lang: AppLanguage) -> String? {
        switch self {
        case .format, .unused, .lock: nil
        case .change: lang.t("changes", "mudanças")
        case .frames: lang.t("frames", "quadros")
        case .pages: lang.t("pages", "páginas")
        case .logSum: lang.t("log checksum", "soma do log")
        case .salts: lang.t("salts", "sais")
        case .headerSum: lang.t("checksum of 0–39", "soma de 0–39")
        case .backfill: "backfill"
        case .attempted: lang.t("tried", "tentado")
        case .mark(let i): lang.t("mark \(i)", "marca \(i)")
        }
    }
}

/// Campos em linhas de 16 bytes, ou de 8 quando a largura é pouca, com o byte em que cada linha começa.
private struct ByteRows: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 0
    let fields: [ShmLayout.Field]

    /// A coluna do número da linha.
    static let offset: CGFloat = 28

    var body: some View {
        let offset = Self.offset * scale.figureScale
        let columns = (width - offset) / 16 >= 30 * scale.figureScale ? 16 : 8
        let unit = max((width - offset + 3) / CGFloat(columns), 3)
        let rows = Dictionary(grouping: fields) { $0.start / columns }.sorted { $0.key < $1.key }
        VStack(alignment: .leading, spacing: 3) {
            Color.clear.frame(height: 0).onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            ForEach(rows, id: \.key) { row, fields in
                HStack(spacing: 3) {
                    label("\(row * columns)", color: Theme.secondary)
                        .frame(width: offset - 3, alignment: .leading)
                        .accessibilityHidden(true)
                    ForEach(fields) { cell($0).frame(width: unit * CGFloat($0.count) - 3) }
                }
            }
        }
    }

    private func cell(_ field: ShmLayout.Field) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let unused = field.role == .unused
        let name = field.role.name(lang)
        return ViewThatFits(in: .horizontal) {
            label(name ?? span(field.bytes), color: name == nil ? field.role.tint : Theme.text)
            // Um byte de trava no painel é mais estreito que o número dele.
            if field.role == .lock {
                Image(systemName: "lock.fill")
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(field.role.tint)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 27 * scale.figureScale)
        .background(field.role.tint.opacity(unused ? 0 : 0.16), in: shape)
        .overlay(shape.strokeBorder(field.role.tint.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: unused ? [3, 3] : [])))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("bytes \(span(field.bytes))" + (name.map { ", \($0)" } ?? ""))
    }

    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.25, weight: .medium).monospacedDigit())
            .foregroundStyle(color)
            .fixedSize()
    }
}

/// O bloco 0 em escala, e os 136 primeiros bytes dele ampliados.
private struct ShmBlockFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FigureTitle(lang.t("Block 0, to scale", "O bloco 0, em escala")).padding(.bottom, 6)
            HStack(spacing: 2) {
                Rectangle().fill(PagePalette.header).frame(width: Self.sliver).accessibilityHidden(true)
                part(ShmLayout.list..<ShmLayout.hash, lang.t("page of each frame", "página de cada quadro"),
                     lang.t("\(ShmLayout.frames) numbers of 4 bytes", "\(ShmLayout.frames) números de 4 bytes"), TokenPalette.identifier)
                part(ShmLayout.hash..<ShmLayout.block, lang.t("hash table", "tabela de hash"),
                     lang.t("\(ShmLayout.slots) slots of 2 bytes", "\(ShmLayout.slots) vagas de 2 bytes"), TokenPalette.type)
            }
            .fixedSize(horizontal: false, vertical: true)
            Zoom(from: Self.sliver).fill(PagePalette.header.opacity(0.22)).frame(height: 26).accessibilityHidden(true)
            FigureTitle(lang.t("The first \(ShmLayout.list) bytes, enlarged", "Os primeiros \(ShmLayout.list) bytes, ampliados"))
                .padding(.vertical, 8)
            ShmHeaderMap()
        }
    }

    private static let sliver: CGFloat = 3

    private func part(_ bytes: Range<Int>, _ title: String, _ detail: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(span(bytes))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                .foregroundStyle(tint)
                .fixedSize()
            FigureTitle(title)
            FigureNote(detail)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(0.14))
        .overlay(Rectangle().strokeBorder(tint.opacity(0.5)))
        .accessibilityElement(children: .combine)
    }
}

/// Do pedaço fino do começo até a largura toda.
private struct Zoom: Shape {
    let from: CGFloat

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.minX + from, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
