import AppKit
import SwiftUI

/// A cell: the view and the width of its longest word, below which the text would break mid-word.
public struct FlexCell {
    let minWidth: CGFloat
    let content: AnyView

    public init(minWidth: CGFloat, @ViewBuilder content: () -> some View) {
        self.minWidth = minWidth
        self.content = AnyView(content())
    }
}

/// A table that adjusts to the width like a browser's: each column stays between its longest word
/// and the full line, and the extra goes to the columns that need it most. Text wraps before the
/// table scrolls; it only scrolls sideways when not even the longest words fit.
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

    /// - trailing: right-aligned columns (numbers).
    /// - maxColumn: a column's natural width stops here; beyond it, the text wraps.
    /// - insets: the padding of each cell.
    /// - rowFill: the background of each row (zebra, highlight).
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
                // Without this, a table that doesn't fit widens the column that measures it, and
                // never gets to scroll.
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

/// The column widths, kept apart from the view for the tests.
public enum FlexColumns {
    /// - minimums: each column's longest word. - naturals: each column on a single line.
    public static func widths(minimums: [CGFloat], naturals: [CGFloat], available: CGFloat) -> [CGFloat] {
        let naturals = zip(minimums, naturals).map(max)
        let wanted = naturals.reduce(0, +), needed = minimums.reduce(0, +)
        if available <= needed { return minimums }
        if available >= wanted {
            guard wanted > 0 else { return naturals }
            return naturals.map { $0 * available / wanted }
        }
        // A column that would already fit whole in its share stays whole: "PK" doesn't wrap to give
        // a sentence more room. The rest is split by how much each one is short.
        var widths = minimums
        var open = Set(minimums.indices)
        var left = available
        while !open.isEmpty {
            let share = left / CGFloat(open.count)
            let whole = open.filter { naturals[$0] <= share }
            // Guaranteeing a whole column can't take the longest word away from the others.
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

    /// The width of the text's longest word in the font, for `FlexCell.minWidth`.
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
