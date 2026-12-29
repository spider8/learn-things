import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum OverflowFigures: String, FigureGroup {
    case overflowChain = "overflow-chain"
    case vacuumBeforeAfter = "vacuum-before-after"

    var body: some View {
        switch self {
        case .overflowChain: OverflowChainFigure()
        case .vacuumBeforeAfter: VacuumFigure()
        }
    }
}

// MARK: A linha que sai da folha

/// Onde ficam os bytes de um registro de uma tabela, em páginas de 4.096 bytes.
nonisolated struct OverflowSplit: Sendable {
    /// O maior registro que fica inteiro na célula, e o menor começo de um que não fica.
    static let limit = 4_061, least = 489
    /// Os bytes de dados de uma página da corrente: os 4 primeiros são o número da próxima.
    static let perPage = 4_092
    /// A folha da tabela; o arquivo do teste só tem esta linha, e a corrente vem logo depois.
    static let leaf = 2

    let payload: Int

    /// A conta da regra: o começo que deixa cheias as páginas da corrente.
    var wanted: Int { Self.least + (payload - Self.least) % Self.perPage }

    /// Os bytes que ficam na célula.
    var local: Int {
        guard payload > Self.limit else { return payload }
        return wanted <= Self.limit ? wanted : Self.least
    }

    /// Os bytes de cada página da corrente, na ordem.
    var chain: [Int] {
        stride(from: 0, to: payload - local, by: Self.perPage).map { min(Self.perPage, payload - local - $0) }
    }

    var pagesRead: Int { 1 + chain.count }
}

private struct ChainAnchors: PreferenceKey {
    enum Spot: Hashable { case pointer(Int), page(Int) }
    static let defaultValue: [Spot: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Spot: Anchor<CGRect>], nextValue: () -> [Spot: Anchor<CGRect>]) { value.merge(nextValue()) { $1 } }
}

private struct OverflowChainFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @State private var size = 10_000

    private static let sizes = [300, 4_061, 4_062, 10_000, 16_000]
    private static let cell = PagePalette.color(.tableLeaf)
    private static let spilled = TokenPalette.type
    private static let pointer = PagePalette.pointers
    private static let longest = 3

    private var payload: Int { photographed.map { Self.sizes[$0 % Self.sizes.count] } ?? size }

    var body: some View {
        let split = OverflowSplit(payload: payload)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Record size", "Tamanho do registro"), selection: $size, options: Self.sizes.map { ($0, lang.number($0)) })
                HStack(spacing: 10) {
                    FigureNote(lang.t("record", "registro"))
                    Slider(value: Binding { Double(size) } set: { size = Int($0) }, in: 100...16_000)
                        .controlSize(.small)
                        .labelsHidden()
                        .frame(minWidth: 90, maxWidth: 260)
                        .accessibilityLabel(lang.t("Record size", "Tamanho do registro"))
                        .accessibilityValue(bytes(payload))
                    Text(bytes(payload))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                        .frame(minWidth: 86 * scale.figureScale, alignment: .trailing)
                }
            }
            pages(split)
            HStack(alignment: .top, spacing: 20) {
                FigureCount(value: lang.number(split.local), name: lang.t("bytes in the cell", "bytes na célula"), tint: Self.cell)
                FigureCount(value: lang.number(split.payload - split.local), name: lang.t("bytes in the chain", "bytes na corrente"), tint: Self.spilled)
                FigureCount(value: "\(split.pagesRead)", name: lang.t("pages to read the row", "páginas para ler a linha"))
            }
            FigureNote(note(split), reserving: Self.sizes.map { note(OverflowSplit(payload: $0)) } + [note(OverflowSplit(payload: 8_400))], lines: .center)
                .frame(maxWidth: 560)
        }
        .frame(maxWidth: 560)
    }

    // MARK: As páginas

    private var height: CGFloat { 28 * scale.figureScale }
    private var nameWidth: CGFloat { 58 * scale.figureScale }
    private var pointerWidth: CGFloat { 46 * scale.figureScale }
    /// A margem por onde passam as ligações.
    private var rail: CGFloat { 22 * scale.figureScale }

    private func pages(_ split: OverflowSplit) -> some View {
        VStack(spacing: 9) {
            row(0, filled: split.local, next: split.chain.isEmpty ? nil : OverflowSplit.leaf + 1)
            ForEach(0..<Self.longest, id: \.self) { i in
                if i < split.chain.count {
                    row(i + 1, filled: split.chain[i], next: i + 1 < split.chain.count ? OverflowSplit.leaf + i + 2 : 0)
                } else {
                    RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                        .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .padding(.leading, rail)
                        .padding(.trailing, nameWidth + 8)
                        .frame(height: height)
                        .accessibilityHidden(true)
                }
            }
        }
        .animation(still ? nil : .smooth(duration: 0.3), value: split.chain.count)
        .overlayPreferenceValue(ChainAnchors.self) { anchors in
            GeometryReader { box in
                ForEach(split.chain.indices, id: \.self) { i in
                    if let from = anchors[.pointer(i)], let to = anchors[.page(i + 1)] { link(from: box[from], to: box[to], leaf: i == 0) }
                }
            }
        }
    }

    /// Uma página inteira, em escala. O ponteiro ocupa 4 bytes, e aqui aparece maior: na célula ele vem
    /// depois do que ficou do registro, e numa página da corrente é a primeira coisa.
    private func row(_ position: Int, filled: Int, next: Int?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = position == 0 ? Self.cell : Self.spilled
        let number = OverflowSplit.leaf + position
        let name = position == 0 ? lang.t("leaf \(number)", "folha \(number)") : lang.t("page \(number)", "página \(number)")
        return HStack(spacing: 8) {
            GeometryReader { box in
                let width = (box.size.width - (next == nil ? 0 : pointerWidth)) * CGFloat(filled) / 4_096
                HStack(spacing: 0) {
                    if position > 0, let next { pointer(next, at: position) }
                    tint.opacity(0.34)
                        .frame(width: max(width, 3))
                        .overlay(alignment: .leading) {
                            Text(lang.number(filled))
                                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Theme.text)
                                .fixedSize()
                                .padding(.leading, 9)
                        }
                    if position == 0, let next { pointer(next, at: 0) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.fill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(tint.opacity(0.5)))
            .transformAnchorPreference(key: ChainAnchors.self, value: .bounds) { $0[.page(position)] = $1 }
            Text(name)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(tint)
                .fixedSize()
                .frame(width: nameWidth, alignment: .leading)
        }
        .padding(.leading, rail)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(bytes(filled) + (next.map { $0 == 0 ? lang.t(", the last of the chain", ", a última da corrente") : lang.t(", goes on at page \($0)", ", continua na página \($0)") } ?? ""))
    }

    private func pointer(_ next: Int, at position: Int) -> some View {
        Text(next == 0 ? lang.t("0, end", "0, fim") : "\(next)")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(Self.pointer)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 3)
            .frame(width: pointerWidth)
            .frame(maxHeight: .infinity)
            .background(Self.pointer.opacity(0.22))
            .anchorPreference(key: ChainAnchors.self, value: .bounds) { [.pointer(position): $0] }
    }

    /// Do ponteiro, pela margem, ao começo da página para onde ele aponta.
    private func link(from: CGRect, to: CGRect, leaf: Bool) -> some View {
        let edge = to.minX - rail * 0.7
        let end = CGPoint(x: to.minX - 2, y: to.midY - (leaf ? 0 : 5))
        return Path { path in
            if leaf {
                let turn = from.maxY + (to.minY - from.maxY) / 2
                path.move(to: CGPoint(x: from.midX, y: from.maxY))
                path.addLine(to: CGPoint(x: from.midX, y: turn))
                path.addLine(to: CGPoint(x: edge, y: turn))
            } else {
                path.move(to: CGPoint(x: from.minX - 1, y: from.midY + 5))
                path.addLine(to: CGPoint(x: edge, y: from.midY + 5))
            }
            path.addLine(to: CGPoint(x: edge, y: end.y))
            path.addLine(to: end)
            path.move(to: CGPoint(x: end.x - 5, y: end.y - 4))
            path.addLine(to: end)
            path.addLine(to: CGPoint(x: end.x - 5, y: end.y + 4))
        }
        .stroke(Self.pointer, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        .accessibilityHidden(true)
    }

    // MARK: Os textos

    private func bytes(_ count: Int) -> String { lang.many(count, "byte", "bytes", "byte", "bytes") }

    private func note(_ split: OverflowSplit) -> String {
        let (size, wanted, limit) = (lang.number(split.payload), lang.number(split.wanted), lang.number(OverflowSplit.limit))
        guard split.payload > OverflowSplit.limit else {
            return lang.t("Up to \(limit) bytes the record stays whole in the cell, and there is no chain.",
                          "Até \(limit) bytes o registro fica inteiro na célula, e não há corrente.")
        }
        let sum = "489 + (\(size) − 489) mod \(lang.number(OverflowSplit.perPage)) = **\(wanted)**"
        if split.wanted > OverflowSplit.limit {
            return lang.t("\(sum), more than \(limit): only 489 stay, and the last page has room left.",
                          "\(sum), mais que \(limit): ficam só 489, e sobra espaço na última página.")
        }
        return lang.t("\(sum). That many bytes stay, and every page of the chain is full.",
                      "\(sum). Ficam esses bytes, e toda página da corrente sai cheia.")
    }
}

// MARK: O arquivo antes e depois do VACUUM

/// As páginas de uma tabela de 20.000 linhas depois que 19 em cada 20 são removidas.
nonisolated struct FileMap: Sendable {
    /// As páginas do arquivo, as da tabela, e quantas dessas são internas.
    let file: Int
    let table: Set<Int>
    let interior: Set<Int>
    let rows: Int
    /// Quanto as folhas estão cheias, em média, de 0 a 1.
    let full: Double

    var free: Int { file - 1 - table.count }
    var leaves: Int { table.count - interior.count }

    /// Feita pelo banco de bolso, que divide a folha pela metade.
    static let filled = FileMap(file: 957, table: Set(2...957), interior: [2, 516, 517, 775], rows: 20_000, full: 0.51)
    /// A remoção do banco de bolso: a folha só sai da árvore quando fica vazia.
    static let pocket = FileMap(file: 957, table: Set(2...957), interior: [2, 516, 517, 775], rows: 1_000, full: 0.03)
    /// A mesma remoção no `sqlite3`, sobre o mesmo arquivo.
    static let sqlite = FileMap(file: 957, table: [
        2, 3, 4, 50, 82, 115, 147, 180, 212, 244, 277, 309, 342, 374, 406, 439, 471, 503, 538, 570, 603, 635, 667, 700, 732, 764, 799, 831, 864, 896, 928,
    ], interior: [2], rows: 1_000, full: 0.81)
    static let vacuumed = FileMap(file: 27, table: Set(2...27), interior: [2], rows: 1_000, full: 0.97)

    static let steps = [filled, pocket, sqlite, vacuumed]
}

private struct VacuumFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private static let columns = 40
    private static let leaf = PagePalette.color(.tableLeaf)
    private static let interior = PagePalette.color(.tableInterior)

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2600)) { step in
            let map = FileMap.steps[step]
            VStack(spacing: 12) {
                FigureTitle(titles[step], mono: true)
                drawing(map)
                legend
                HStack(alignment: .top, spacing: 18) {
                    FigureCount(value: lang.number(map.file), name: lang.t("pages in the file", "páginas no arquivo"))
                    FigureCount(value: lang.number(map.table.count), name: lang.t("in the table, all read by a scan", "na tabela, todas lidas por uma varredura"), tint: Self.leaf)
                    FigureCount(value: lang.number(map.free), name: lang.t("in the free list", "na lista de livres"), tint: Theme.secondary)
                }
            }
        }
        .frame(maxWidth: 560)
    }

    private func drawing(_ map: FileMap) -> some View {
        let rows = (FileMap.filled.file + Self.columns - 1) / Self.columns
        return Canvas { context, size in
            let side = size.width / CGFloat(Self.columns)
            for page in 1...map.file {
                let box = CGRect(x: CGFloat((page - 1) % Self.columns) * side, y: CGFloat((page - 1) / Self.columns) * side, width: side, height: side)
                    .insetBy(dx: side * 0.1, dy: side * 0.1)
                let shape = Path(roundedRect: box, cornerRadius: side * 0.16)
                if map.interior.contains(page) {
                    context.fill(shape, with: .color(Self.interior))
                } else if map.table.contains(page) {
                    // A folha enche de baixo para cima, como um copo.
                    context.fill(shape, with: .color(Self.leaf.opacity(0.16)))
                    let level = box.height * map.full
                    context.fill(Path(CGRect(x: box.minX, y: box.maxY - max(level, 1), width: box.width, height: max(level, 1))), with: .color(Self.leaf.opacity(0.9)))
                } else if page == 1 {
                    context.fill(shape, with: .color(PagePalette.header))
                } else {
                    context.stroke(shape, with: .color(Theme.tertiary.opacity(0.55)), lineWidth: 0.75)
                }
            }
        }
        .aspectRatio(CGFloat(Self.columns) / CGFloat(rows), contentMode: .fit)
        .frame(maxWidth: 480)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Map of the pages of the file", "Mapa das páginas do arquivo"))
        .accessibilityValue(lang.t("\(lang.many(map.file, "page", "pages", "página", "páginas")), \(map.table.count) in the table, \(map.free) free", "\(lang.many(map.file, "page", "pages", "página", "páginas")), \(map.table.count) na tabela, \(map.free) \(map.free == 1 ? "livre" : "livres")"))
    }

    private var legend: some View {
        FlowLayout(spacing: 14) {
            key(lang.t("page 1, the schema", "página 1, o esquema")) { RoundedRectangle(cornerRadius: 2).fill(PagePalette.header) }
            key(lang.t("leaf, filled up to its rows", "folha, cheia até onde há linhas")) {
                ZStack(alignment: .bottom) {
                    Self.leaf.opacity(0.16)
                    Self.leaf.opacity(0.9).frame(height: 6 * scale.figureScale)
                }
                .clipShape(.rect(cornerRadius: 2))
            }
            key(lang.t("interior", "interna")) { RoundedRectangle(cornerRadius: 2).fill(Self.interior) }
            key(lang.t("free", "livre")) { RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.tertiary) }
        }
    }

    private func key(_ text: String, @ViewBuilder swatch: () -> some View) -> some View {
        HStack(spacing: 6) {
            swatch().frame(width: 12 * scale.figureScale, height: 12 * scale.figureScale)
            FigureNote(text).fixedSize()
        }
    }

    private var titles: [String] {
        [lang.t("20,000 rows", "20.000 linhas"), lang.t("DELETE, pocket database", "DELETE, banco de bolso"), "DELETE, sqlite3", "VACUUM, sqlite3"]
    }

    private var notes: [String] { [
        lang.t("20,000 rows in 952 leaves, each about half full: the pocket database splits a leaf in the middle, and rows that arrive in order never come back to fill it.",
               "20.000 linhas em 952 folhas, cada uma perto da metade: o banco de bolso divide a folha ao meio, e linhas que chegam em ordem não voltam para encher a que ficou."),
        lang.t("19 of every 20 rows are gone. No leaf became empty, so none left the tree: 1,000 rows still take the same 952 leaves, and a scan reads them all.",
               "Saíram 19 de cada 20 linhas. Nenhuma folha ficou vazia, então nenhuma deixou a árvore: 1.000 linhas ocupam as mesmas 952 folhas, e uma varredura lê todas."),
        lang.t("The same `DELETE` run by `sqlite3` on the first file. It joins neighbors that get too empty: 30 leaves are left, and 925 pages go to the free list. The file keeps its size.",
               "O mesmo `DELETE` rodado pelo `sqlite3` no arquivo de antes. Ele junta as vizinhas que ficam vazias demais: restam 30 folhas, e 925 páginas vão para a lista de livres. O arquivo não encolhe."),
        lang.t("`VACUUM` writes the table again from the start, one full leaf after another: 27 pages, 110 KB where there were 3.9 MB.",
               "O `VACUUM` grava a tabela de novo desde o começo, uma folha cheia depois da outra: 27 páginas, 110 KB onde havia 3,9 MB."),
    ] }
}
