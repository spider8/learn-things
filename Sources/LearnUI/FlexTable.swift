import AppKit
import SwiftUI

/// Uma célula: a view e a largura da maior palavra dela, abaixo da qual o texto quebraria no
/// meio da palavra.
public struct FlexCell {
    let minWidth: CGFloat
    let content: AnyView

    public init(minWidth: CGFloat, @ViewBuilder content: () -> some View) {
        self.minWidth = minWidth
        self.content = AnyView(content())
    }
}

/// Tabela que se ajusta à largura como a de um navegador: cada coluna fica entre a maior palavra
/// e a linha inteira, e o que sobra vai para as colunas que mais precisam. O texto quebra em
/// linhas antes de a tabela rolar; ela só rola de lado quando nem as maiores palavras cabem.
public struct FlexTable: View {
    private let header: [FlexCell]
    private let rows: [[FlexCell]]
    private let trailing: Set<Int>
    private let maxColumn: CGFloat
    private let insets: EdgeInsets
    private let rowFill: (Int) -> Color
    private let columns: Int
    private let minimums: [CGFloat]
    @State private var available: CGFloat = 0

    /// - trailing: colunas alinhadas à direita (números).
    /// - maxColumn: a largura natural de uma coluna para aqui; além disso, o texto quebra.
    /// - insets: o respiro de cada célula.
    /// - rowFill: o fundo de cada linha (zebra, destaque).
    public init(
        header: [FlexCell], rows: [[FlexCell]], trailing: Set<Int> = [], maxColumn: CGFloat = 460,
        insets: EdgeInsets = EdgeInsets(top: 7, leading: 10, bottom: 7, trailing: 10),
        rowFill: @escaping (Int) -> Color = { _ in .clear }
    ) {
        self.header = header
        self.rows = rows
        self.trailing = trailing
        self.maxColumn = maxColumn
        self.insets = insets
        self.rowFill = rowFill
        let count = max(header.count, rows.map(\.count).max() ?? 0)
        columns = count
        minimums = (0..<count).map { column in
            let widest = ([header] + rows).compactMap { column < $0.count ? $0[column].minWidth : nil }.max() ?? 0
            return widest + insets.leading + insets.trailing
        }
    }

    public var body: some View {
        let needed = minimums.reduce(0, +)
        VStack(spacing: 0) {
            Color.clear.frame(height: 0)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
            if available > 0, needed > available + 1 {
                ScrollView(.horizontal) { table.frame(width: needed) }
                    .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                    .horizontalScrollCue()
            } else {
                // Sem isto a tabela que não cabe alarga a coluna que a mede, e nunca chega a rolar.
                table.frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }

    private var table: some View {
        let hasHeader = !header.isEmpty
        let all = (hasHeader ? [header] : []) + rows
        return FlexTableLayout(columns: columns, minimums: minimums, maxColumn: maxColumn) {
            ForEach(all.indices, id: \.self) { r in
                let isHeader = hasHeader && r == 0
                Rectangle()
                    .fill(isHeader ? .clear : rowFill(hasHeader ? r - 1 : r))
                    .overlay(alignment: .top) {
                        if r > 0 { Theme.hairline.frame(height: 1).opacity(r == 1 && hasHeader ? 1 : 0.6) }
                    }
                    .layoutValue(key: FlexRole.self, value: .row(r))
                    .accessibilityHidden(true)
                ForEach(0..<columns, id: \.self) { c in
                    Group {
                        if c < all[r].count { all[r][c].content } else { Color.clear.frame(width: 0, height: 0) }
                    }
                    .padding(insets)
                    .layoutValue(key: FlexRole.self, value: .cell(row: r, column: c, trailing: trailing.contains(c)))
                    .accessibilityAddTraits(isHeader ? .isHeader : [])
                }
            }
        }
    }
}

private struct FlexRole: LayoutValueKey {
    enum Role: Equatable { case row(Int), cell(row: Int, column: Int, trailing: Bool) }
    static let defaultValue = Role.row(0)
}

/// As larguras das colunas, separadas da view para os testes.
public enum FlexColumns {
    /// - minimums: a maior palavra de cada coluna. - naturals: cada coluna numa linha só.
    public static func widths(minimums: [CGFloat], naturals: [CGFloat], available: CGFloat) -> [CGFloat] {
        let naturals = zip(minimums, naturals).map(max)
        let wanted = naturals.reduce(0, +), needed = minimums.reduce(0, +)
        if available <= needed { return minimums }
        if available >= wanted {
            guard wanted > 0 else { return naturals }
            return naturals.map { $0 * available / wanted }
        }
        // Coluna que já caberia inteira na sua parte fica inteira: "PK" não quebra para dar mais
        // espaço a uma frase. O resto é dividido pelo tanto que falta a cada uma.
        var widths = minimums
        var open = Set(minimums.indices)
        var left = available
        while !open.isEmpty {
            let share = left / CGFloat(open.count)
            let whole = open.filter { naturals[$0] <= share }
            // Garantir a coluna inteira não pode tirar das outras a maior palavra delas.
            let rest = open.subtracting(whole).reduce(0) { $0 + minimums[$1] }
            let cost = whole.reduce(0) { $0 + naturals[$1] }
            guard !whole.isEmpty, left - cost >= rest else { break }
            for column in whole { widths[column] = naturals[column] }
            left -= cost
            open.subtract(whole)
        }
        let spare = left - open.reduce(0) { $0 + minimums[$1] }
        let hunger = open.reduce(0) { $0 + naturals[$1] - minimums[$1] }
        for column in open where hunger > 0 {
            widths[column] = minimums[column] + spare * (naturals[column] - minimums[column]) / hunger
        }
        return widths
    }

    /// A largura da maior palavra do texto na fonte, para `FlexCell.minWidth`.
    public static func longestWord(_ text: String, font: NSFont) -> CGFloat {
        text.split(whereSeparator: \.isWhitespace)
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max().map { $0.rounded(.up) + 1 } ?? 0
    }
}

private struct FlexTableLayout: Layout {
    let columns: Int
    let minimums: [CGFloat]
    let maxColumn: CGFloat

    struct Cache {
        var naturals: [CGFloat]
        var width: CGFloat?
        var widths: [CGFloat] = []
        var heights: [CGFloat] = []
    }

    func makeCache(subviews: Subviews) -> Cache {
        var naturals = minimums
        for view in subviews {
            guard case .cell(_, let column, _) = view[FlexRole.self] else { continue }
            naturals[column] = max(naturals[column], min(view.sizeThatFits(.unspecified).width.rounded(.up), maxColumn))
        }
        return Cache(naturals: naturals)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        measure(width: proposal.width ?? cache.naturals.reduce(0, +), subviews: subviews, cache: &cache)
        return CGSize(width: cache.widths.reduce(0, +), height: cache.heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        measure(width: bounds.width, subviews: subviews, cache: &cache)
        let xs = cache.widths.reduce(into: [bounds.minX]) { $0.append($0.last! + $1) }
        let ys = cache.heights.reduce(into: [bounds.minY]) { $0.append($0.last! + $1) }
        for view in subviews {
            switch view[FlexRole.self] {
            case .row(let r):
                view.place(at: CGPoint(x: bounds.minX, y: ys[r]), proposal: .init(width: bounds.width, height: cache.heights[r]))
            case .cell(let r, let c, let trailing):
                let x = trailing ? xs[c + 1] : xs[c]
                view.place(at: CGPoint(x: x, y: ys[r]), anchor: trailing ? .topTrailing : .topLeading,
                           proposal: .init(width: cache.widths[c], height: nil))
            }
        }
    }

    private func measure(width: CGFloat, subviews: Subviews, cache: inout Cache) {
        guard cache.width != width else { return }
        cache.width = width
        cache.widths = FlexColumns.widths(minimums: minimums, naturals: cache.naturals, available: width)
        var heights: [CGFloat] = []
        for view in subviews {
            guard case .cell(let row, let column, _) = view[FlexRole.self] else { continue }
            while heights.count <= row { heights.append(0) }
            heights[row] = max(heights[row], view.sizeThatFits(.init(width: cache.widths[column], height: nil)).height)
        }
        cache.heights = heights
    }
}
