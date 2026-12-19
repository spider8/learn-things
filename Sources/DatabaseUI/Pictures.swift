import DatabaseCore
import LearnCore
import LearnUI
import SwiftUI

/// Os 4.096 bytes de uma página numa barra: o cabeçalho do arquivo (só na página 1), o cabeçalho
/// da página, os ponteiros, o espaço livre e as células, na proporção de bytes.
struct PageLayoutBar: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let layout: PageLayout
    var height: CGFloat = 26
    var showsLegend = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let unit = proxy.size.width / CGFloat(PageLayout.size)
                HStack(spacing: 0) {
                    ForEach(layout.areas(lang)) { area in
                        Rectangle()
                            .fill(area.free ? Color.clear : area.color.opacity(0.85))
                            .overlay {
                                if area.free {
                                    Rectangle().strokeBorder(Theme.tertiary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                }
                            }
                            .frame(width: max(CGFloat(area.bytes) * unit, area.bytes > 0 ? 2 : 0))
                            .help("\(area.name): \(area.bytes) bytes")
                    }
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.hairline))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(layout.areas(lang).filter { $0.bytes > 0 }.map { "\($0.name) \($0.bytes) bytes" }.joined(separator: ", "))
            if showsLegend {
                FlowLegend(items: layout.areas(lang).filter { $0.bytes > 0 })
            }
        }
    }
}

/// As áreas de uma página, em bytes: o que a figura de um passo de teste e o inspector mostram.
struct PageLayout: Hashable {
    static let size = 4096
    var start: Int
    var header: Int
    var pointers: Int
    var free: Int
    var cells: Int

    /// A foto que os testes do checkpoint `page` tiram: `{ start, header, pointers, free, cells }`.
    init?(_ json: JSONValue) {
        guard let start = json["start"]?.int, let header = json["header"]?.int, let pointers = json["pointers"]?.int,
              let free = json["free"]?.int, let cells = json["cells"]?.int else { return nil }
        self.init(start: start, header: header, pointers: pointers, free: free, cells: cells)
    }

    init(start: Int, header: Int, pointers: Int, free: Int, cells: Int) {
        self.start = start
        self.header = header
        self.pointers = pointers
        self.free = free
        self.cells = cells
    }

    init(_ page: PageDetail) {
        self.init(start: page.start, header: page.headerSize, pointers: 2 * page.cellCount,
                  free: max(page.contentStart - page.pointersEnd, 0), cells: PageLayout.size - page.contentStart)
    }

    struct Area: Identifiable, Hashable {
        let id: String
        let name: String
        let bytes: Int
        let color: Color
        var free = false
    }

    func areas(_ lang: AppLanguage) -> [Area] {
        [
            Area(id: "file", name: lang.t("file header", "cabeçalho do arquivo"), bytes: start, color: PagePalette.fileHeader),
            Area(id: "header", name: lang.t("page header", "cabeçalho da página"), bytes: header, color: PagePalette.header),
            Area(id: "pointers", name: lang.t("cell pointers", "ponteiros"), bytes: pointers, color: PagePalette.pointers),
            Area(id: "free", name: lang.t("free space", "espaço livre"), bytes: free, color: Theme.tertiary, free: true),
            Area(id: "cells", name: lang.t("cells", "células"), bytes: cells, color: PagePalette.cells),
        ]
    }
}

private struct FlowLegend: View {
    @Environment(\.textScale) private var scale
    let items: [PageLayout.Area]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { entries }
            VStack(alignment: .leading, spacing: 4) { entries }
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospacedDigit())
        .foregroundStyle(Theme.secondary)
    }

    @ViewBuilder private var entries: some View {
        ForEach(items) { area in
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(area.free ? Color.clear : area.color)
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(area.free ? Theme.tertiary : .clear, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                    .frame(width: 10, height: 10)
                Text("\(area.name) \(area.bytes)")
                    .fixedSize()
            }
        }
    }
}

/// Uma árvore em níveis: a raiz em cima, as folhas embaixo, cada nó com a página e as chaves.
/// Serve à árvore do laboratório e à figura dos testes da parte 2.
struct TreeLevels: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let levels: [[TreeBox]]
    var selected: Int?
    var highlighted: Set<Int> = []
    var select: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(levels.enumerated()), id: \.offset) { depth, level in
                VStack(alignment: .leading, spacing: 5) {
                    Text(depth == 0 ? lang.t("root", "raiz") : (depth == levels.count - 1 ? lang.t("leaves", "folhas") : lang.t("level \(depth)", "nível \(depth)")))
                        .font(Theme.label(10, scale: scale))
                        .tracking(Theme.columnTracking)
                        .foregroundStyle(Theme.tertiary)
                    FlowLayout(spacing: 6) {
                        ForEach(level) { box in
                            node(box)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func node(_ box: TreeBox) -> some View {
        let isSelected = selected == box.page
        let lit = highlighted.contains(box.page)
        let content = HStack(spacing: 6) {
            Text("\(box.page)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .bold).monospacedDigit())
                .foregroundStyle(PagePalette.color(box.kind))
            Text(box.label)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35).monospaced())
                .foregroundStyle(Theme.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(lit ? Theme.warn.opacity(0.18) : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                .strokeBorder(isSelected ? Theme.link : (lit ? Theme.warn : PagePalette.color(box.kind).opacity(0.45)), lineWidth: isSelected ? 2 : 1)
        )
        if let select {
            Button { select(box.page) } label: { content }
                .buttonStyle(.plain)
                .help(lang.t("Page \(box.page), \(box.kind.name(lang))", "Página \(box.page), \(box.kind.name(lang))"))
                .accessibilityLabel(lang.t("Page \(box.page), \(box.kind.name(lang)), keys \(box.label)", "Página \(box.page), \(box.kind.name(lang)), chaves \(box.label)"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }
}

/// Um nó da árvore como a figura o desenha.
struct TreeBox: Identifiable, Hashable {
    let page: Int
    let kind: PageKind
    let label: String

    var id: Int { page }

    init(page: Int, kind: PageKind, keys: [String], elided: Bool) {
        self.page = page
        self.kind = kind
        if elided, keys.count == 6 {
            label = keys.prefix(3).joined(separator: " ") + " … " + keys.suffix(3).joined(separator: " ")
        } else {
            label = keys.isEmpty ? "∅" : keys.joined(separator: " ")
        }
    }

    init(_ node: TreeNode) {
        self.init(page: node.page, kind: node.pageKind, keys: node.keys, elided: node.elided)
    }

    /// Os níveis da foto dos testes da parte 2: `{ levels: [[{ page, leaf, keys }]] }`.
    static func levels(_ json: JSONValue) -> [[TreeBox]]? {
        guard let levels = json["levels"]?.array else { return nil }
        let out = levels.map { level in
            (level.array ?? []).compactMap { node -> TreeBox? in
                guard let page = node["page"]?.int else { return nil }
                let leaf = node["leaf"]?.bool ?? false
                let keys = (node["keys"]?.array ?? []).compactMap(\.string)
                let index = node["index"]?.bool ?? false
                let kind: PageKind = index ? (leaf ? .indexLeaf : .indexInterior) : (leaf ? .tableLeaf : .tableInterior)
                return TreeBox(page: page, kind: kind, keys: keys, elided: false)
            }
        }
        return out.isEmpty ? nil : out
    }
}

/// Uma fileira que quebra linha quando acaba a largura.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let widest = rows.map { $0.width }.max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    /// As linhas da figura. Uma peça mais larga que a linha inteira ganha a largura da linha, e o
    /// texto dela corta em vez de passar da borda.
    private func arrange(_ subviews: Subviews, width: CGFloat) -> [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] = []
        var items: [(Int, CGSize)] = [], x: CGFloat = 0, height: CGFloat = 0
        for (index, view) in subviews.enumerated() {
            var size = view.sizeThatFits(.unspecified)
            if size.width > width { size = view.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
            if !items.isEmpty, x + size.width > width {
                rows.append((items, x - spacing, height))
                items = []
                x = 0
                height = 0
            }
            items.append((index, size))
            x += size.width + spacing
            height = max(height, size.height)
        }
        if !items.isEmpty { rows.append((items, x - spacing, height)) }
        return rows
    }
}
